import {
  AWARENESS_ORDER,
  Rng,
  advanceMonth,
  anomalyStageMonths,
  applyAbnormalPart,
  applyEffects,
  applyGlobalRules,
  addCareerModifier,
  addCareerTag,
  applyStateDelta,
  clamp,
  completeMajorSettledMonth,
  createAnnualPlan,
  createLedger,
  ensureNpcRelation,
  ensureState,
  highestAnomalyLevel,
  markEventTriggered,
  monthlyIncomeFor,
  normalizeAwareness,
  recalculateHealthCap,
  recordChange,
  roundLua,
  type AwarenessStage,
  type Choice,
  type GameEvent,
  type GameState,
  type MonthLedger,
  type RawEffect,
} from "../domain/index.js";
import { asArray } from "./content.js";
import { isJamNpc, primaryNpcId } from "./conditions.js";
import {
  npcEventResolved,
  queueDueNpcEvents,
  resolveCareerMajor,
  resolveLifeMajor,
  schedulerMarkResolved,
  schedulerSelect,
  selectCareerMajorCandidate,
  selectLifeMajorCandidate,
  selectMonthlyNpcEvent,
  selectSystemNpcEvent,
  type SchedulerCandidate,
} from "./scheduler.js";
import {
  LEGACY_DEMO_MONTH_CAP,
  JAM_NPC_IDS,
  engineMeta,
  type AnnualReport,
  type CareerEvent,
  type ContentPack,
  type Ending,
  type EventSource,
  type ExtremeRisks,
  type MonthContext,
  type MonthResult,
  type PreparedMonth,
  type ResultTextLine,
} from "./types.js";

/**
 * Month engine: MonthEngine.lua PrepareMonth/ResolveMonth skeleton with
 * its formulas. Full-port phase 2: no month cap (runs end at GameOver /
 * archive, as in the original), jam pacing rolled back, and response
 * selection is the original competition — forced/combo first, otherwise
 * career-major + life-major + system NPC + monthly NPC (intro/story/
 * cross/deep/final/common pools) + body candidates enter
 * MajorEventScheduler.Select (see scheduler.ts). Later-phase subsystems
 * (debt, dental, car accident, father illness, gym part-time, student
 * career, training locations, body echo) are still absent.
 *
 * Formula sources are noted per function. All randomness goes through the
 * domain seeded Rng, persisted in state.rngState.
 */

const WORK_STRESS_RANGES: Record<string, Record<string, [number, number]>> = {
  student: { default: [1, 4], graduate_student: [4, 8], high_school_student: [3, 7] },
  office_worker: { default: [3, 6], technical_role: [4, 8], administrative_role: [3, 6] },
  public_institution: { default: [4, 7], medical_care: [6, 10], education_role: [4, 7] },
  platform_worker: { default: [4, 8], delivery_rider: [5, 9] },
  family_caregiver: { default: [5, 9] },
  freelancer: { default: [1, 6] },
};
const LIFE_ENERGY_COST_RANGES: Record<string, Record<string, [number, number]>> = {
  student: { default: [5, 8], graduate_student: [8, 12], high_school_student: [7, 10] },
  office_worker: { default: [8, 12], technical_role: [9, 13], administrative_role: [7, 10] },
  public_institution: { default: [9, 13], medical_care: [11, 15], education_role: [8, 12] },
  platform_worker: { default: [12, 16], delivery_rider: [12, 16] },
  family_caregiver: { default: [9, 13] },
  freelancer: { default: [6, 11] },
};

const DANGER_COMBO_IDS = new Set([
  "health_zero_warning",
  "energy_zero_warning",
  "stress_overload_warning",
  "serious_injury_warning",
  "body_shutdown",
]);

const AWARENESS_FOR_STAGE: Record<string, AwarenessStage> = {
  FAMILIAR_FACE: "INTRODUCED",
  STRANGER: "INTRODUCED",
  SYSTEM_ANOMALY: "INTRODUCED",
  ACQUAINTED: "FAMILIAR",
  FAMILIAR: "FAMILIAR",
  SEEN_PERSON: "FAMILIAR",
  UNSTABLE_ACQUAINTANCE: "FAMILIAR",
  TRUSTED: "TRUSTED",
  FRIEND: "TRUSTED",
  MUTUAL_CONTEXT: "TRUSTED",
  CLOSE: "CLOSE",
  BEST_FRIEND: "CLOSE",
  LOVER: "CLOSE",
  SURVIVAL_PARTNER: "CLOSE",
  ACCOMPLICE: "CLOSE",
  OUTSIDE_RELATIONSHIP_SYSTEM: "CLOSE",
};

function rangeFor(
  table: Record<string, Record<string, [number, number]>>,
  state: GameState,
): [number, number] {
  const bySubtype = table[state.identity.category] ?? table.student!;
  return bySubtype[state.identity.subtype ?? "default"] ?? bySubtype.default!;
}

/** NpcRelationshipService.SetAwareness: awareness only ever rises. */
export function setAwareness(
  state: GameState,
  npcId: string,
  stage: AwarenessStage,
): void {
  if (!isJamNpc(npcId) || !(stage in AWARENESS_ORDER)) return;
  const relation = ensureNpcRelation(state, npcId);
  if (AWARENESS_ORDER[stage] > AWARENESS_ORDER[relation.awarenessStage]) {
    relation.awarenessStage = stage;
  }
  normalizeAwareness(relation);
  if (relation.introCompleted) {
    relation.introducedMonth = relation.introducedMonth ?? state.time.absoluteMonth;
  }
}

/** NpcRelationshipService.CompleteIntroduction. */
export function completeIntroduction(state: GameState, npcId: string): void {
  if (!isJamNpc(npcId)) return;
  const relation = ensureNpcRelation(state, npcId);
  relation.introCompleted = true;
  relation.introducedMonth = relation.introducedMonth ?? state.time.absoluteMonth;
  if (AWARENESS_ORDER[relation.awarenessStage] < AWARENESS_ORDER.INTRODUCED) {
    relation.awarenessStage = "INTRODUCED";
  }
  normalizeAwareness(relation);
}

/**
 * NpcRelationshipService.RefreshRelationshipStage + RequirementMet:
 * last stage whose trust/interaction/story/event/result gates all pass.
 */
export function refreshNpcStage(
  state: GameState,
  content: ContentPack,
  npcId: string,
): string {
  const relation = ensureNpcRelation(state, npcId);
  const stages = content.npcs[npcId]?.relationshipStages ?? [];
  let selected = stages[0];
  for (const stage of stages) {
    const met =
      relation.trust >= (stage.minTrust ?? -100) &&
      relation.interactionCount >= (stage.minInteractions ?? 0) &&
      relation.storyStage >= (stage.minStoryStage ?? 0) &&
      asArray<string>(stage.requiredEvents).every((id) =>
        relation.completedEvents.includes(id),
      ) &&
      (stage.requiredRelationshipResult === undefined ||
        relation.relationshipResult === stage.requiredRelationshipResult);
    if (met) selected = stage;
  }
  if (selected) relation.stage = selected.id;
  if (relation.introCompleted) {
    setAwareness(state, npcId, AWARENESS_FOR_STAGE[relation.stage] ?? "INTRODUCED");
  } else {
    normalizeAwareness(relation);
  }
  return relation.stage;
}

/** UnifiedState.AdvanceAnomalyStage (jam: no recovery-phase state). */
function advanceAnomalyStage(
  state: GameState,
  ledger: MonthLedger | null,
  sourceId: string,
  partId: string,
): void {
  const anomaly = state.activeAnomalies[partId];
  if (!anomaly) return;
  const before = anomaly.level;
  if (before <= 1) {
    delete state.activeAnomalies[partId];
    ledger?.bodyConditionChanges.push({
      partId,
      part: anomaly.part,
      kind: "RECOVERY_PHASE_STARTED",
      beforeLevel: before,
      sourceId,
    });
  } else {
    anomaly.level = before - 1;
    anomaly.remainingMonths = anomalyStageMonths(anomaly.level);
    anomaly.createdMonth = state.time.absoluteMonth;
    recordChange(ledger, sourceId, `activeAnomalies.${partId}`, before, -1, anomaly.level);
    ledger?.bodyConditionChanges.push({
      partId,
      part: anomaly.part,
      kind: "LEVEL_RECOVERED",
      beforeLevel: before,
      level: anomaly.level,
      recoveryMonths: anomaly.remainingMonths,
      sourceId,
    });
  }
  recalculateHealthCap(state, ledger, sourceId);
}

/**
 * UnifiedState.BeginMonth + RecoveryPlan (cold/illness/recovery-phase cut).
 * Anomaly countdown freezes while stress >= 80; the month an anomaly
 * appears it does not progress. Worsening happens via effects/global
 * rules, not here — BeginMonth only recovers.
 */
function beginMonth(state: GameState, ledger: MonthLedger): void {
  const live = state.liveState;
  const score = Math.floor(
    clamp(live.health * 0.45 + live.energy * 0.4 + (100 - live.stress) * 0.15, 0, 100) + 0.5,
  );
  const plan =
    score < 20
      ? { energy: 10, stress: 4, health: 0 }
      : score < 40
        ? { energy: 13, stress: 6, health: 0 }
        : score < 60
          ? { energy: 16, stress: 8, health: 0 }
          : score < 80
            ? { energy: 20, stress: 10, health: 1 }
            : { energy: 24, stress: 12, health: 2 };
  const recoveredEnergy = Math.min(plan.energy, Math.ceil((100 - live.energy) * 0.5));
  const relievedStress = Math.min(plan.stress, Math.ceil(live.stress * 0.35));
  applyStateDelta(state, ledger, "month_start_recovery", "liveState.energy", recoveredEnergy);
  applyStateDelta(state, ledger, "month_start_recovery", "liveState.stress", -relievedStress);
  const hasAnomaly = Object.keys(state.activeAnomalies).length > 0;
  if (!hasAnomaly && plan.health > 0) {
    let gain = plan.health;
    if (live.health >= 95) gain = 0;
    else if (live.health >= 85) gain *= 0.25;
    else if (live.health >= 70) gain *= 0.5;
    else if (live.health >= 50) gain *= 0.8;
    applyStateDelta(state, ledger, "month_start_recovery", "liveState.health", roundLua(gain, 1));
  }
  const now = state.time.absoluteMonth;
  for (const [partId, anomaly] of Object.entries(state.activeAnomalies)) {
    const mayProgress = now > anomaly.createdMonth;
    if (mayProgress && live.stress < 80) anomaly.remainingMonths -= 1;
    if (anomaly.remainingMonths <= 0) {
      advanceAnomalyStage(state, ledger, "natural_recovery", partId);
    }
  }
}

/** MonthEngine.GenerateContext. */
function generateContext(state: GameState, rng: Rng): MonthContext {
  const live = state.liveState;
  const stressCarry = Math.floor((live.stress - 35) / 12);
  return {
    workload: clamp(rng.int(45, 82) + stressCarry, 0, 100),
    scheduleStability: clamp(rng.int(28, 68) - stressCarry, 0, 100),
    timeOwnership: clamp(rng.int(25, 62) - stressCarry, 0, 100),
    interruptionLevel: clamp(rng.int(35, 78) + stressCarry, 0, 100),
    mentalLoad: rng.int(45, 82),
    physicalDemand: rng.int(15, 42),
    sleepQuality: live.energy,
    recoveryCondition: live.health,
    gymAccessibility: rng.int(55, 90),
    socialPull: rng.int(25, 68),
  };
}

/** MonthEngine.CalculatePlannedSessions / CalculateTrainingPreview. */
function plannedSessions(state: GameState, rng: Rng): number {
  const plan = [...state.annualPlans].reverse().find((p) => p.year === state.time.year);
  const range = plan?.hiddenWeeklyTargetRange ?? { min: 2, max: 2 };
  return rng.int(range.min * 4, range.max * 5);
}

function trainingPreview(
  context: MonthContext,
  planned: number,
): { minimum: number; maximum: number } {
  const opportunity =
    context.scheduleStability * 0.25 +
    context.timeOwnership * 0.25 +
    context.gymAccessibility * 0.25 +
    (100 - context.interruptionLevel) * 0.25;
  const lifeAllowance = clamp(opportunity / 75, 0.2, 1.1);
  const center = clamp(Math.floor(planned * lifeAllowance + 0.5), 0, planned + 2);
  return {
    minimum: Math.max(0, center - 1),
    maximum: Math.min(planned + 2, center + 2),
  };
}

/** MonthEngine.ApplyMonthlyWorkStress (+ MonthlyWorkStressRange tables). */
function applyWorkStress(
  state: GameState,
  ledger: MonthLedger,
  rng: Rng,
): Pick<PreparedMonth, "workStress" | "lifeEnergyCost"> {
  const [min, max] = rangeFor(WORK_STRESS_RANGES, state);
  const delta = rng.int(min, max);
  const [eMin, eMax] = rangeFor(LIFE_ENERGY_COST_RANGES, state);
  applyStateDelta(state, ledger, "monthly_work_pressure", "liveState.stress", delta);
  let energyCost = rng.int(eMin, eMax);
  if (state.liveState.stress >= 80) energyCost += 5;
  else if (state.liveState.stress >= 60) energyCost += 2;
  applyStateDelta(state, ledger, "monthly_life_energy", "liveState.energy", -energyCost);
  return {
    workStress: { delta, minimum: min, maximum: max },
    lifeEnergyCost: { value: energyCost, minimum: eMin, maximum: eMax },
  };
}

/**
 * MonthEngine.BodyEventChance: 10/18/26 by anomaly count, plus combo
 * chance bonus, minus injury-risk-reduction charge, clamped 0..30.
 * (Enhancement/occupational bonuses belonged to cut systems.)
 */
export function bodyEventChance(state: GameState): number {
  const meta = engineMeta(state);
  const count = Object.keys(state.activeAnomalies).length;
  let chance = count === 0 ? 10 : count === 1 ? 18 : 26;
  if ((meta.bodyEventChanceBonusMonths ?? 0) > 0) {
    chance += meta.bodyEventChanceBonus ?? 0;
  }
  if ((meta.injuryRiskReductionCharges ?? 0) > 0) chance -= 5;
  if ((meta.injuryRiskIncreaseCharges ?? 0) > 0) chance += 5;
  return clamp(chance, 0, 30);
}

/** BodyComboEventEngine MATCHERS (serious injury adapted to jam lv3). */
function comboMatches(state: GameState, eventId: string, risks: ExtremeRisks): boolean {
  const live = state.liveState;
  switch (eventId) {
    case "health_zero_warning":
      return risks.health || live.health <= 0;
    case "energy_zero_warning":
      return risks.energy || live.energy <= 0;
    case "stress_overload_warning":
      return risks.stress || live.stress >= 100;
    case "serious_injury_warning":
      // Lua matched anomaly level 4 (cut serious-injury system). Jam:
      // level 3 plus poor vitals; a healthy lv3 waist gets the forced
      // waist-block event instead.
      return risks.seriousInjury;
    case "body_shutdown":
      return live.health <= 30 && live.energy <= 20 && live.stress >= 80;
    case "continue_this_month":
      return live.health <= 55 && live.energy <= 30 && live.stress >= 60;
    case "false_health":
      return live.health >= 60 && live.energy <= 25 && live.stress >= 70;
    case "energy_without_health":
      return live.health <= 40 && live.energy >= 45 && live.stress < 60;
    case "high_pressure_alertness":
      return live.health >= 55 && live.energy >= 55 && live.stress >= 75;
    case "golden_window":
      return (
        live.health >= 80 &&
        live.energy >= 70 &&
        live.stress <= 30 &&
        Object.keys(state.activeAnomalies).length === 0
      );
    default:
      return false;
  }
}

function selectCombo(
  state: GameState,
  content: ContentPack,
  risks: ExtremeRisks,
): GameEvent | undefined {
  const now = state.time.absoluteMonth;
  const matched = content.comboEvents
    .filter((event) => comboMatches(state, event.id, risks))
    .sort((a, b) => (b.priority ?? 0) - (a.priority ?? 0));
  for (const event of matched) {
    if (DANGER_COMBO_IDS.has(event.id)) return event;
    // Lua: non-danger combos need >= 2 months outside the match zone.
    // Approximated from the last trigger month (no zone tracking state).
    const last = state.triggeredEvents[event.id]?.lastMonth;
    if (last === undefined || now - last >= 3) return event;
  }
  return undefined;
}

/** MonthEngine.SelectBodyEvent (small-accident/compensation pools cut). */
function selectBodyEvent(
  state: GameState,
  content: ContentPack,
  rng: Rng,
): { event: GameEvent; compensationPartId?: string } | undefined {
  const now = state.time.absoluteMonth;
  const live = state.liveState;
  const onCooldown = (event: GameEvent): boolean => {
    const last = state.triggeredEvents[event.id]?.lastMonth;
    if (last !== undefined && now - last <= (event.cooldownMonths ?? 3)) return true;
    const partId = event.partId as string | undefined;
    if (partId) {
      for (const other of [...content.bodyEvents, ...content.bodyFollowupEvents]) {
        if (other.partId !== partId || other.id === event.id) continue;
        const otherLast = state.triggeredEvents[other.id]?.lastMonth;
        const partCooldown =
          typeof event.partCooldownMonths === "number" ? event.partCooldownMonths : 2;
        if (otherLast !== undefined && now - otherLast <= partCooldown) {
          return true;
        }
      }
    }
    return false;
  };
  const candidates: Array<{ event: GameEvent; weight: number }> = [];
  for (const event of content.bodyEvents) {
    const contexts = asArray<string>(event.contexts);
    if (contexts.length > 0 && !contexts.includes(state.identity.category)) continue;
    if (onCooldown(event)) continue;
    const baseWeight = event.baseWeight ?? 10;
    let weight = baseWeight;
    const boost = event.boost as
      | { energyBelow?: number; healthBelow?: number; stressAtLeast?: number }
      | undefined;
    if (
      boost &&
      ((boost.energyBelow !== undefined && live.energy < boost.energyBelow) ||
        (boost.healthBelow !== undefined && live.health < boost.healthBelow) ||
        (boost.stressAtLeast !== undefined && live.stress >= boost.stressAtLeast))
    ) {
      weight += 8;
    }
    weight = clamp(Math.floor(weight + 0.5), 1, baseWeight * 3);
    candidates.push({ event, weight });
  }
  const anomalies = Object.entries(state.activeAnomalies);
  if (anomalies.length > 0) {
    const highest = Math.max(...anomalies.map(([, a]) => a.level));
    const hasLevelOne = anomalies.some(
      ([, a]) => a.level === 1 && a.remainingMonths >= 1,
    );
    for (const event of content.bodyFollowupEvents) {
      const eligible =
        (event.id === "existing_anomaly_warning" && highest >= 2) ||
        (event.id === "anomaly_compensation_warning" && anomalies.length < 4) ||
        (event.id === "anomaly_false_recovery" && hasLevelOne);
      if (eligible && !onCooldown(event)) {
        candidates.push({ event, weight: event.baseWeight ?? 10 });
      }
    }
  }
  if (candidates.length === 0) return undefined;
  const event = rng.weighted(candidates, (c) => c.weight).event;
  let compensationPartId: string | undefined;
  if (event.id === "anomaly_compensation_warning") {
    const available = ["shoulder", "knee", "wrist", "waist"].filter(
      (part) => !state.activeAnomalies[part],
    );
    if (available.length === 0) return undefined;
    compensationPartId = rng.pick(available);
  }
  return { event, compensationPartId };
}

/** CareerEventData.PoolFor + CareerEventEngine.Select (50/50 polarity). */
function selectCareerEvent(
  state: GameState,
  content: ContentPack,
  rng: Rng,
): CareerEvent | undefined {
  const { category, subtype } = state.identity;
  // CareerEventData.ROLE_GROUPS: common pool + specialization pool
  // (freelancer is standalone; caregiver defaults to caregiver_child;
  // undergraduate/phd groups are empty in the original, common only).
  const ROLE_GROUPS: Record<string, { common?: string; standalone?: string; default?: string }> = {
    student: { common: "student_common", default: "graduate_student" },
    office_worker: { common: "office_common", default: "technical_role" },
    public_institution: { common: "public_common", default: "medical_care" },
    platform_worker: { common: "platform_common", default: "delivery_rider" },
    family_caregiver: { common: "caregiver_common", default: "caregiver_child" },
    freelancer: { standalone: "freelancer" },
  };
  const mapping = ROLE_GROUPS[category] ?? ROLE_GROUPS.student!;
  let pool: CareerEvent[];
  if (mapping.standalone) {
    pool = content.careerGroups[mapping.standalone] ?? [];
  } else {
    const subtypeGroup =
      subtype && content.careerGroups[subtype] ? subtype : mapping.default!;
    pool = [
      ...(content.careerGroups[mapping.common!] ?? []),
      ...(content.careerGroups[subtypeGroup] ?? []),
    ];
  }
  if (pool.length === 0) return undefined;
  const polarity = rng.int(1, 100) <= 50 ? "positive" : "negative";
  let candidates = pool.filter(
    (event) => event.polarity === polarity && !state.triggeredEvents[event.id],
  );
  if (candidates.length === 0) {
    candidates = pool.filter((event) => event.polarity === polarity);
  }
  if (candidates.length === 0) return undefined;
  return rng.pick(candidates);
}

/**
 * Guaranteed response event when no pool produces one (chains exhausted,
 * body roll missed). The original always had location-visit content to
 * fall back on; until phase 3 this quiet month keeps long runs moving.
 */
const FALLBACK_EVENT: GameEvent = {
  id: "jam_quiet_month",
  title: "event.jam_quiet_month.title",
  body: "event.jam_quiet_month.body",
  category: "fallback",
  choices: [
    {
      id: "jam_quiet_rest",
      text: "event.jam_quiet_month.choice.jam_quiet_rest.label",
      resultText: ["event.jam_quiet_month.choice.jam_quiet_rest.feedback.1"],
      effects: [
        { type: "STATE_DELTA", target: "liveState.energy", delta: 6 },
        { type: "STATE_DELTA", target: "liveState.stress", delta: -4 },
      ],
    },
    {
      id: "jam_quiet_train",
      text: "event.jam_quiet_month.choice.jam_quiet_train.label",
      resultText: ["event.jam_quiet_month.choice.jam_quiet_train.feedback.1"],
      effects: [
        { type: "STATE_DELTA", target: "liveState.energy", delta: -4 },
        { type: "STATE_DELTA", target: "liveState.stress", delta: -2 },
      ],
    },
  ],
};

export class MonthEngine {
  private readonly resolved = new WeakSet<PreparedMonth>();

  constructor(private readonly content: ContentPack) {}

  /**
   * MonthEngine.PrepareMonth, slimmed. Mutates state (month-start
   * recovery, work stress, career mini-event, awareness reveals) exactly
   * as Lua does; the returned PreparedMonth must be passed to resolveMonth.
   */
  /**
   * Jam-save migration: the fixed month-12 major event, income delta,
   * career tags/modifiers lived in engineMeta; fold them into the
   * phase-2 service state once.
   */
  private migrateLegacyMeta(state: GameState): void {
    const meta = engineMeta(state);
    if (meta.monthlyIncomeDelta !== undefined && state.fixedMonthlyIncome === undefined) {
      const base =
        this.content.economy.monthlyIncome[state.identity.category] ?? 100;
      state.fixedMonthlyIncome = Math.max(0, base + meta.monthlyIncomeDelta);
      state.incomeMode = "career_major_fixed";
      meta.monthlyIncomeDelta = undefined;
    }
    if (meta.careerTags?.length) {
      for (const tag of meta.careerTags) addCareerTag(state, tag);
      meta.careerTags = undefined;
    }
    if (meta.careerModifiers?.length) {
      for (const modifier of meta.careerModifiers) {
        addCareerModifier(state, {
          id: modifier.id,
          remainingMonths: Math.max(
            0,
            modifier.untilMonth - state.time.absoluteMonth,
          ),
        });
      }
      meta.careerModifiers = undefined;
    }
    if (meta.majorEventId) {
      const event = this.content.careerMajorEvents.find(
        (e) => e.id === meta.majorEventId,
      );
      if (event) {
        resolveCareerMajor(state, event);
        if (state.careerMajorProgress && meta.majorEventFiredMonth !== undefined) {
          state.careerMajorProgress.lastResolvedMonth = meta.majorEventFiredMonth;
        }
      }
      meta.majorEventId = undefined;
      meta.majorEventFiredMonth = undefined;
    }
  }

  prepareMonth(state: GameState): PreparedMonth {
    ensureState(state);
    if (state.phase === "GAME_OVER") {
      throw new Error("prepareMonth: run is over");
    }
    this.migrateLegacyMeta(state);
    const rng = Rng.fromState(state.rngState);
    const meta = engineMeta(state);
    const now = state.time.absoluteMonth;
    const warnings: string[] = [];

    // Extreme risks are captured before month-start recovery (Lua), so a
    // health-0 month cannot be silently recovered away.
    const live = state.liveState;
    const risks: ExtremeRisks = {
      health: live.health <= 0,
      energy: live.energy <= 0,
      stress: live.stress >= 100,
      seriousInjury:
        highestAnomalyLevel(state) >= 3 && (live.health <= 50 || live.energy <= 30),
    };
    const hasExtremeRisk = risks.health || risks.energy || risks.stress;

    // NpcLifecycleService.AdvanceMonth (once per month).
    if (meta.npcLifecycleMonth !== now) {
      for (const npcId of JAM_NPC_IDS) {
        const relation = state.npcRelations[npcId];
        if (relation && (relation.discovered || relation.heardAbout)) {
          relation.monthsSinceLastSeen =
            relation.lastSeenMonth === now ? 0 : relation.monthsSinceLastSeen + 1;
        }
        // Rescue unavailability expiry.
        if (
          relation?.temporarilyUnavailable &&
          relation.unavailableUntilMonth !== undefined &&
          now > relation.unavailableUntilMonth
        ) {
          relation.temporarilyUnavailable = false;
        }
      }
      meta.npcLifecycleMonth = now;
    }
    for (const npcId of JAM_NPC_IDS) {
      if (state.npcRelations[npcId]) refreshNpcStage(state, this.content, npcId);
    }

    const ledger = createLedger(state);
    if (now > 1 && !hasExtremeRisk) beginMonth(state, ledger);

    const context = generateContext(state, rng);
    const planned = plannedSessions(state, rng);
    const preview = trainingPreview(context, planned);

    // JingTaiService.IsTrainingBlocked: rescue recovery months.
    const rescueBlocked =
      meta.jingTaiRescueMonth !== undefined &&
      now > meta.jingTaiRescueMonth &&
      now <= (meta.trainingBlockedUntilMonth ?? meta.jingTaiRescueMonth);

    const stress =
      hasExtremeRisk || state.employmentStatus === "unemployed"
        ? {}
        : applyWorkStress(state, ledger, rng);
    context.sleepQuality = state.liveState.energy;
    context.recoveryCondition = state.liveState.health;

    // ---- Response event selection (MonthEngine.PrepareMonth) ----
    // Forced waist block / extreme-risk combo pre-empt everything;
    // otherwise career-major, life-major, system NPC, monthly NPC and
    // body candidates compete in MajorEventScheduler.Select.
    let event: GameEvent | undefined;
    let source: EventSource = "fallback";
    let compensationPartId: string | undefined;
    let bodyChance: number | undefined;
    let bodyRoll: number | undefined;

    const careerMajorCandidate = hasExtremeRisk
      ? undefined
      : selectCareerMajorCandidate(state, this.content, rng);
    const lifeMajorCandidate = hasExtremeRisk
      ? undefined
      : selectLifeMajorCandidate(state, this.content, rng);

    if (hasExtremeRisk) {
      event = selectCombo(state, this.content, risks);
      if (event) source = "body_combo";
    }
    if (!event && (state.activeAnomalies.waist?.level ?? 0) >= 3) {
      // MonthEngine.SelectForcedTrainingEvent (waist lv3 blocks training).
      event = this.content.waistBlockEvent;
      if (event) source = "forced";
    }
    if (!event && !hasExtremeRisk) {
      const combo = selectCombo(state, this.content, risks);
      if (combo) {
        event = combo;
        source = "body_combo";
      }
    }
    if (!event) {
      const candidates: SchedulerCandidate[] = [];
      if (careerMajorCandidate) {
        candidates.push({ event: careerMajorCandidate, source: "career_major" });
      }
      if (lifeMajorCandidate) {
        candidates.push({ event: lifeMajorCandidate, source: "life_major" });
      }
      const systemNpc = selectSystemNpcEvent(state, this.content);
      if (systemNpc) candidates.push({ event: systemNpc, source: "npc_system" });
      const monthlyNpc = selectMonthlyNpcEvent(state, this.content, rng);
      if (monthlyNpc) {
        candidates.push({
          event: monthlyNpc.event,
          source: "npc",
          schedulerAdjustment: monthlyNpc.adjustment,
        });
      }
      // SelectBodyEvent: chance roll first, then the weighted pool; the
      // body candidate competes but never enters the pending queue.
      bodyChance = bodyEventChance(state);
      bodyRoll = rng.int(1, 100);
      if ((meta.injuryRiskReductionCharges ?? 0) > 0) {
        meta.injuryRiskReductionCharges = (meta.injuryRiskReductionCharges ?? 1) - 1;
      }
      if ((meta.injuryRiskIncreaseCharges ?? 0) > 0) {
        meta.injuryRiskIncreaseCharges = (meta.injuryRiskIncreaseCharges ?? 1) - 1;
      }
      if (bodyRoll <= bodyChance) {
        const picked = selectBodyEvent(state, this.content, rng);
        if (picked) {
          candidates.push({
            event: { ...picked.event, schedulerManagedPending: false },
            source: "body",
            compensationPartId: picked.compensationPartId,
          });
        }
      }
      const selected = schedulerSelect(state, candidates);
      if (selected) {
        // Body candidates are copies (pending flag); resolve against the
        // canonical content event.
        event = this.content.eventsById.get(selected.event.id) ?? selected.event;
        source = selected.source;
        compensationPartId = selected.compensationPartId;
        if (source === "body") ledger.facts.BODY_EVENT = (ledger.facts.BODY_EVENT ?? 0) + 1;
      }
    } else {
      // Forced/combo month: due NPC events still enter the queue (Lua).
      queueDueNpcEvents(state, this.content);
    }
    if (!event) {
      event = FALLBACK_EVENT;
      source = "fallback";
    }

    // Career mini-event applies immediately into the ledger (Lua
    // ApplyCareerEvent), skipped on extreme-risk months, while
    // unemployed, and when the career-major event won the month.
    let careerEvent: CareerEvent | undefined;
    if (
      !hasExtremeRisk &&
      state.employmentStatus !== "unemployed" &&
      source !== "career_major"
    ) {
      careerEvent = selectCareerEvent(state, this.content, rng);
      if (careerEvent) {
        for (const fact of careerEvent.facts) {
          ledger.facts[fact] = (ledger.facts[fact] ?? 0) + 1;
        }
        this.applyEffectsGuarded(state, ledger, careerEvent.effects, careerEvent.id, warnings);
        markEventTriggered(state, careerEvent.id);
        this.checkEmergencyBattery(state, ledger);
      }
    }

    // Awareness reveals apply at prepare time (Lua PrepareMonth tail).
    const reveals = (event.awarenessReveals ?? {}) as Record<string, AwarenessStage>;
    for (const [npcId, stage] of Object.entries(reveals)) {
      setAwareness(state, npcId, stage);
    }
    for (const fact of asArray<string>(event.facts)) {
      ledger.facts[fact] = (ledger.facts[fact] ?? 0) + 1;
    }

    // BodyComboEventEngine.AdvanceChanceBonusMonth.
    if ((meta.bodyEventChanceBonusMonths ?? 0) > 0) {
      meta.bodyEventChanceBonusMonths = (meta.bodyEventChanceBonusMonths ?? 1) - 1;
      if ((meta.bodyEventChanceBonusMonths ?? 0) <= 0) meta.bodyEventChanceBonus = 0;
    }

    state.rngState = rng.serialize();
    state.phase = "MONTH_ACTIVE";
    return {
      absoluteMonth: now,
      year: state.time.year,
      month: state.time.month,
      ledger,
      context,
      plannedSessions: planned,
      trainingPreview: preview,
      extremeRisks: risks,
      event,
      eventSource: source,
      careerEvent,
      trainingBlocked: rescueBlocked,
      absenceReason: rescueBlocked ? "jing_tai_rescue_recovery" : undefined,
      ...stress,
      bodyEventChance: bodyChance,
      bodyEventRoll: bodyRoll,
      compensationPartId,
      warnings,
    };
  }

  /**
   * MonthEngine.ResolveMonth: cost -> game-over/JingTai rescue -> choice
   * effects -> anomaly operation -> global rules -> NPC/major bookkeeping
   * -> training simulation -> settlement -> income/housing -> major
   * tenure settlement. No month cap: the run continues until GameOver.
   */
  resolveMonth(
    state: GameState,
    prepared: PreparedMonth,
    choiceId: string,
  ): MonthResult {
    ensureState(state);
    if (this.resolved.has(prepared)) {
      throw new Error("resolveMonth: month already resolved");
    }
    if (prepared.absoluteMonth !== state.time.absoluteMonth) {
      throw new Error("resolveMonth: prepared month does not match state month");
    }
    const event = prepared.event;
    const choice = event.choices.find((c) => c.id === choiceId);
    if (!choice) throw new Error(`resolveMonth: unknown choice ${choiceId}`);
    this.resolved.add(prepared);

    const rng = Rng.fromState(state.rngState);
    const meta = engineMeta(state);
    const ledger = prepared.ledger;
    const warnings = [...prepared.warnings];
    const now = state.time.absoluteMonth;
    // Relation-record lines are templates ("Jing Tai record {value}");
    // the signed value lives in the choice's ADD_RELATION effect.
    const relationValue = (npcId: string): string => {
      const eff = asArray<RawEffect>(choice.effects).find(
        (e) => e.type === "ADD_RELATION" && e.npcId === npcId);
      const v = typeof eff?.value === "number" ? eff.value : 0;
      return v > 0 ? `+${v}` : `${v}`;
    };
    let resultText: ResultTextLine[] = asArray<string>(choice.resultText)
      .map((k) => {
        const m = k.match(/^event\.relationRecord\.(.+)$/);
        return m ? { key: k, params: { value: relationValue(m[1]!) } } : k;
      });
    ledger.selectedResultText = resultText.map(
      (l) => (typeof l === "string" ? l : l.key));

    // Choice cost (hospital). Medical debt is cut: pay what the balance
    // covers, forgive the rest with a warning instead of soft-locking.
    const cost = typeof choice.cost === "number" ? choice.cost : 0;
    if (cost > 0) {
      const paid = Math.min(Math.max(0, state.economy.balance), cost);
      if (paid > 0) {
        state.economy.balance -= paid;
        state.economy.totalSpent += paid;
        ledger.moneyChanges.push({
          sourceId: `${event.id}:${choice.id}`,
          delta: -paid,
          balance: state.economy.balance,
        });
      }
      if (paid < cost) {
        warnings.push(
          `${choice.id}: cost ${cost} exceeds balance, paid ${paid} (medical debt cut)`,
        );
      }
    }

    // Game-over choice, with JingTai rescue interception (Lua order:
    // TryRescue runs before effects; rescue only covers
    // health_zero_continue_training, once, jing_tai introduced. The Lua
    // hao_departure gate is cut along with Hao Tiantian.)
    let rescued = false;
    const gameOverReason = choice.gameOverReason as string | undefined;
    if (gameOverReason !== undefined) {
      rescued = this.tryJingTaiRescue(state, ledger, gameOverReason, warnings);
      if (!rescued) {
        markEventTriggered(state, event.id, choice.id);
        schedulerMarkResolved(state, event, prepared.eventSource);
        this.recordResponseHistory(state, event, prepared.eventSource);
        state.phase = "GAME_OVER";
        state.gameOverReason = gameOverReason;
        state.rngState = rng.serialize();
        return {
          absoluteMonth: now,
          eventId: event.id,
          choiceId,
          resultText,
          ledger,
          training: {
            plannedSessions: prepared.plannedSessions,
            availableWindows: 0,
            actualVisits: 0,
            effectiveSessions: 0,
            cancelledSessions: prepared.plannedSessions,
            blocked: true,
            absenceReason: "game_over",
          },
          economy: { income: 0, housingCost: 0, careCost: 0, petCost: 0, balance: state.economy.balance },
          rescued: false,
          ending: this.buildEnding(state, "GAME_OVER", gameOverReason),
          warnings,
        };
      }
      resultText = [
        "event.jing_tai_rescue.feedback.1",
        "event.jing_tai_rescue.feedback.2",
        "event.jing_tai_rescue.feedback.3",
        "event.jing_tai_rescue.feedback.4",
      ];
      ledger.selectedResultText = [...resultText] as string[];
    }

    // Choice effects (guarded: cut NPCs / cut systems degrade to warnings).
    this.applyEffectsGuarded(
      state,
      ledger,
      asArray<RawEffect>(choice.effects),
      event.id,
      warnings,
    );
    this.applyAnomalyChoiceOperation(state, ledger, prepared, choice);
    applyGlobalRules(state, ledger, event.id, asArray<string>(choice.tags));

    // Training modifiers from the choice (Lua ResolveMonth tail).
    let trainingBlocked = prepared.trainingBlocked || rescued;
    let absenceReason = prepared.absenceReason;
    if (choice.trainingBlocked === true) {
      trainingBlocked = true;
      absenceReason = (choice.absenceReason as string | undefined) ?? absenceReason;
    }
    if ((state.activeAnomalies.waist?.level ?? 0) >= 3) {
      trainingBlocked = true;
      absenceReason = "waist_injury_lv3";
    }
    if (typeof choice.bodyEventChanceBonus === "number") {
      meta.bodyEventChanceBonus = Math.max(
        meta.bodyEventChanceBonus ?? 0,
        choice.bodyEventChanceBonus,
      );
      meta.bodyEventChanceBonusMonths = Math.max(
        meta.bodyEventChanceBonusMonths ?? 0,
        typeof choice.bodyEventChanceBonusMonths === "number"
          ? choice.bodyEventChanceBonusMonths
          : 1,
      );
    }

    // NPC bookkeeping (NpcEventService.ResolveEvent) for both the
    // monthly pool and system-triggered events.
    if (prepared.eventSource === "npc" || prepared.eventSource === "npc_system") {
      this.resolveNpcEvent(state, event, choice);
      meta.lastNpcEventNpcId = primaryNpcId(event);
    }
    if (prepared.eventSource === "career_major") resolveCareerMajor(state, event);
    if (prepared.eventSource === "life_major") resolveLifeMajor(state, event);
    schedulerMarkResolved(state, event, prepared.eventSource);
    this.recordResponseHistory(state, event, prepared.eventSource);
    markEventTriggered(state, event.id, choice.id);
    for (const npcId of JAM_NPC_IDS) {
      if (state.npcRelations[npcId]) refreshNpcStage(state, this.content, npcId);
    }

    // Training simulation + settlement (skipped stats on rescue month,
    // as in Lua SettleMonth's jingTaiRescue early return).
    const training = this.simulateTraining(state, prepared, choice, trainingBlocked, rng);
    training.absenceReason = absenceReason;
    if (!rescued) this.settleMonth(state, ledger, prepared, choice, training);
    this.checkEmergencyBattery(state, ledger);

    // EconomySystem.CreditMonthlyIncome + ChargeMonthlyHousing +
    // ChargeMonthlyFamilyObligation + ChargeMonthlyPetCost (debt cut).
    // Charges are capped at the current balance, as in Lua.
    const income = monthlyIncomeFor(state, this.content.economy.monthlyIncome);
    state.economy.balance += income;
    state.economy.totalEarned += income;
    ledger.moneyChanges.push({ sourceId: "monthly_income", delta: income, balance: state.economy.balance });
    const charge = (sourceId: string, expected: number): number => {
      if (expected <= 0) return 0;
      const paid = Math.min(Math.max(0, state.economy.balance), expected);
      state.economy.balance -= paid;
      state.economy.totalSpent += paid;
      if (paid > 0) {
        ledger.moneyChanges.push({ sourceId, delta: -paid, balance: state.economy.balance });
      }
      if (paid < expected) warnings.push(`${sourceId}: paid ${paid}/${expected}`);
      return paid;
    };
    const background = state.lifeBackground ?? {};
    const housing = this.content.economy.housing;
    const housingExpected =
      background.residence === "alone"
        ? housing.alone
        : background.residence === "shared"
          ? housing.shared
          : background.residence === "with_partner" && background.relationship === "dating"
            ? housing.partnerDatingRent
            : background.residence === "with_partner" && background.relationship === "married"
              ? housing.partnerMarriedMortgage
              : 0;
    const housingCost = charge("monthly_housing", housingExpected);
    // Family obligation: children/elder cost is random 10-30 (Lua
    // math.random(min, max)); the 20 in setup is only the estimate.
    const living = this.content.economy.livingCosts;
    let careCost = 0;
    if (background.care === "children") {
      careCost = charge(
        "monthly_child_cost",
        rng.int(living.childMinimum, living.childMaximum),
      );
    } else if (background.care === "elder") {
      careCost = charge(
        "monthly_elder_care_cost",
        rng.int(living.elderMinimum, living.elderMaximum),
      );
    } else if (background.divorceObligation === "alimony") {
      careCost = charge("monthly_alimony", living.alimony);
    }
    const petCost = charge(
      "monthly_pet_cost",
      background.pet === "has_pet" ? living.pet : 0,
    );
    this.checkEmergencyBattery(state, ledger);

    // Career/Life major tenure + modifier countdown + child plan
    // (CompleteSettledMonth), then annual-report training totals.
    const extraFeedback = completeMajorSettledMonth(state, ledger);
    for (const key of ledger.selectedResultText) {
      if (!resultText.some((l) => (typeof l === "string" ? l : l.key) === key)) {
        resultText.push(key);
      }
    }
    void extraFeedback;
    const yearKey = String(state.time.year);
    meta.yearStats = meta.yearStats ?? {};
    const yearStat = (meta.yearStats[yearKey] ??= {
      planned: 0,
      visits: 0,
      effective: 0,
      disappearedMonths: 0,
    });
    yearStat.planned += prepared.plannedSessions;
    yearStat.visits += training.actualVisits;
    yearStat.effective += training.effectiveSessions;
    if (training.actualVisits === 0) yearStat.disappearedMonths += 1;

    state.rngState = rng.serialize();
    state.phase = "MONTH_RESULT";
    return {
      absoluteMonth: now,
      eventId: event.id,
      choiceId,
      resultText,
      ledger,
      training,
      economy: { income, housingCost, careCost, petCost, balance: state.economy.balance },
      rescued,
      warnings,
    };
  }

  private recordResponseHistory(
    state: GameState,
    event: GameEvent,
    source: EventSource,
  ): void {
    const meta = engineMeta(state);
    meta.responseHistory = meta.responseHistory ?? [];
    meta.responseHistory.push({
      month: state.time.absoluteMonth,
      eventId: event.id,
      source:
        source === "career_major"
          ? "career"
          : source === "life_major"
            ? "life"
            : source === "npc_system"
              ? "npc"
              : source,
      npcIds: asArray<string>(event.npcIds),
      category: event.category,
    });
    if (meta.responseHistory.length > 24) {
      meta.responseHistory = meta.responseHistory.slice(-24);
    }
  }

  /** Advance to the next month; creates the next annual plan if needed. */
  nextMonth(state: GameState): void {
    ensureState(state);
    if (state.phase === "GAME_OVER") throw new Error("nextMonth: run is over");
    advanceMonth(state);
    if (!state.annualPlans.some((p) => p.year === state.time.year)) {
      const previous = state.annualPlans[state.annualPlans.length - 1];
      if (previous) {
        state.annualPlans.push(
          createAnnualPlan(
            state.time.year,
            previous.commitment,
            previous.hiddenWeeklyTargetRange,
            state.time.absoluteMonth,
          ),
        );
      }
    }
  }

  /**
   * Ending for UI when reloading a finished save; undefined mid-run.
   * COMPLETED_24 is legacy-only: a finished 24-month demo save (phase
   * GAME_OVER at the old cap with no game-over reason) still loads into
   * its ending; new runs never end that way.
   */
  evaluateEnding(state: GameState): Ending | undefined {
    ensureState(state);
    if (state.gameOverReason) {
      const reason =
        state.gameOverReason === "archived"
          ? "voluntary_end"
          : state.gameOverReason;
      return this.buildEnding(state, "GAME_OVER", reason);
    }
    if (
      state.phase === "GAME_OVER" &&
      state.time.absoluteMonth >= LEGACY_DEMO_MONTH_CAP
    ) {
      return this.buildEnding(state, "COMPLETED_24");
    }
    return undefined;
  }

  /** EndLifeModal 归档本局 (GameOverResult voluntary_end). */
  archiveEnding(state: GameState): Ending {
    ensureState(state);
    state.phase = "GAME_OVER";
    state.gameOverReason = "voluntary_end";
    return this.buildEnding(state, "GAME_OVER", "voluntary_end");
  }

  /** MonthEngine.GenerateAnnualReport for the year just finished. */
  annualReport(state: GameState): AnnualReport {
    ensureState(state);
    const meta = engineMeta(state);
    const year = state.time.year;
    const stat = meta.yearStats?.[String(year)] ?? {
      planned: 0,
      visits: 0,
      effective: 0,
      disappearedMonths: 0,
    };
    const plan = [...state.annualPlans].reverse().find((p) => p.year === year);
    const ratio = stat.planned > 0 ? stat.visits / stat.planned : 0;
    let importantNpcId: string | undefined;
    let importantTrust = -Infinity;
    let importantHasResult = false;
    for (const npcId of JAM_NPC_IDS) {
      const relation = state.npcRelations[npcId];
      if (!relation?.introCompleted) continue;
      if (
        relation.interactionCount === 0 &&
        relation.sharedExperiences.length === 0 &&
        !relation.relationshipResult
      ) {
        continue;
      }
      const hasResult = relation.relationshipResult !== undefined;
      if (
        importantNpcId === undefined ||
        (hasResult && !importantHasResult) ||
        relation.trust > importantTrust
      ) {
        importantNpcId = npcId;
        importantTrust = relation.trust;
        importantHasResult = hasResult;
      }
    }
    return {
      year,
      initialWish: state.initialWish,
      commitment: plan?.commitment ?? "KEEP_REGULAR",
      plannedSessions: stat.planned,
      gymVisits: stat.visits,
      effectiveSessions: stat.effective,
      ratio,
      disappearedMonths: stat.disappearedMonths,
      actualTextKey:
        ratio >= 0.9
          ? "annualActualSteady"
          : ratio >= 0.55
            ? "annualActualShifted"
            : "annualActualPaper",
      bodyTextKey: stat.effective > 0 ? "annualBodyTraced" : "annualBodyNoEvidence",
      lifeStateKey:
        ratio >= 0.7
          ? "annualLifeFixed"
          : ratio >= 0.4
            ? "annualLifeRescheduled"
            : "annualLifeWaiting",
      endingTitleKey:
        ratio >= 0.7
          ? "annualEndingFixedTitle"
          : stat.effective >= 12
            ? "annualEndingSqueezedTitle"
            : "annualEndingApplyingTitle",
      endingTextKey:
        ratio >= 0.7
          ? "annualEndingFixedBody"
          : stat.effective >= 12
            ? "annualEndingSqueezedBody"
            : "annualEndingApplyingBody",
      identificationKey:
        ratio >= 0.75 ? "annualIdentificationSeat" : "annualIdentificationPending",
      hasAnomaly: Object.keys(state.activeAnomalies).length > 0,
      importantNpcId,
      importantNpcStateText: importantNpcId
        ? state.npcRelations[importantNpcId]?.currentState
        : undefined,
    };
  }

  private buildEnding(state: GameState, kind: Ending["kind"], reason?: string): Ending {
    const meta = engineMeta(state);
    return {
      kind,
      reason,
      month: state.time.absoluteMonth,
      summary: {
        monthsPlayed: state.time.absoluteMonth,
        health: state.liveState.health,
        energy: state.liveState.energy,
        stress: state.liveState.stress,
        weight: state.playerStats.weight,
        bodyFat: state.playerStats.bodyFat,
        muscleMass: state.playerStats.muscleMass,
        strength: state.playerStats.strength,
        endurance: state.playerStats.endurance,
        balance: state.economy.balance,
        totalEarned: state.economy.totalEarned,
        totalSpent: state.economy.totalSpent,
        highestAnomalyLevel: highestAnomalyLevel(state),
        eventsTriggered: Object.keys(state.triggeredEvents).length,
        jingTaiRescued: meta.jingTaiRescueUsed === true,
        npcs: JAM_NPC_IDS.map((npcId) => {
          const relation = state.npcRelations[npcId];
          return {
            npcId,
            introduced: relation?.introCompleted ?? false,
            trust: relation?.trust ?? 0,
            stage: relation?.stage ?? "STRANGER",
            awarenessStage: relation?.awarenessStage ?? "UNKNOWN",
            relationshipResult: relation?.relationshipResult,
            interactionCount: relation?.interactionCount ?? 0,
            completedEventCount: relation?.completedEvents.length ?? 0,
          };
        }),
      },
    };
  }

  /**
   * JingTaiService.TryRescue: health -> 12, energy -> 3, stress -> 90,
   * trust floor 45, interactions floor 6, unavailable 6 months, training
   * blocked this month + 2 recovery months. Once per run.
   */
  private tryJingTaiRescue(
    state: GameState,
    ledger: MonthLedger,
    gameOverReason: string,
    warnings: string[],
  ): boolean {
    if (gameOverReason !== "health_zero_continue_training") return false;
    const meta = engineMeta(state);
    if (meta.jingTaiRescueUsed) return false;
    const jingTai = state.npcRelations.jing_tai;
    if (!jingTai?.introCompleted) return false;
    const now = state.time.absoluteMonth;
    applyStateDelta(state, ledger, "jing_tai_rescue", "liveState.health", 12 - state.liveState.health);
    applyStateDelta(state, ledger, "jing_tai_rescue", "liveState.energy", 3 - state.liveState.energy);
    applyStateDelta(state, ledger, "jing_tai_rescue", "liveState.stress", 90 - state.liveState.stress);
    meta.jingTaiRescueUsed = true;
    meta.jingTaiRescueMonth = now;
    meta.trainingBlockedUntilMonth = now + 2;
    jingTai.trust = Math.max(45, jingTai.trust);
    jingTai.interactionCount = Math.max(6, jingTai.interactionCount);
    jingTai.temporarilyUnavailable = true;
    jingTai.unavailableUntilMonth = now + 6;
    jingTai.flags.rescued_player_once = true;
    jingTai.flags["jing_tai_record:second_login"] = true;
    if (!jingTai.sharedExperiences.some((e) => e.id === "jing_tai_first_rescue")) {
      jingTai.sharedExperiences.push({
        id: "jing_tai_first_rescue",
        type: "RELATIONSHIP",
        text: "event.jing_tai_rescue.shared_experience",
        month: state.time.month,
        year: state.time.year,
      });
    }
    refreshNpcStage(state, this.content, "jing_tai");
    warnings.push("jing_tai rescue intercepted game over (health_zero_continue_training)");
    return true;
  }

  /**
   * Effect application with jam degradation: effects targeting cut NPCs
   * and cut-system effect types become warned no-ops; jing_tai review
   * effects (ADD_JING_TAI_RECORD / UNLOCK_BODY_AGENT_READER /
   * SET_BODY_AGENT_EXPRESSION) and SET_NPC_AVAILABILITY are handled here
   * because the domain layer does not support them.
   */
  /**
   * emergency_body_battery: first time health < 15 in a run, recover to
   * 30 and clear the lowest-level body anomaly.
   */
  private checkEmergencyBattery(state: GameState, ledger: MonthLedger): void {
    const meta = engineMeta(state);
    if (meta.rareTalentId !== "emergency_body_battery" || meta.emergencyBatteryUsed) return;
    if (state.liveState.health >= 15) return;
    meta.emergencyBatteryUsed = true;
    applyStateDelta(
      state,
      ledger,
      "rare_talent:emergency_body_battery",
      "liveState.health",
      30 - state.liveState.health,
    );
    const lowest = Object.values(state.activeAnomalies)
      .filter((a) => a.level > 0)
      .sort((a, b) => a.level - b.level)[0];
    if (lowest) lowest.level = 0;
  }

  private applyEffectsGuarded(
    state: GameState,
    ledger: MonthLedger,
    effects: RawEffect[],
    sourceId: string,
    warnings: string[],
  ): void {
    const passthrough: RawEffect[] = [];
    for (const effect of effects) {
      const npcId = typeof effect.npcId === "string" ? effect.npcId : undefined;
      if (npcId !== undefined && !isJamNpc(npcId)) {
        warnings.push(`${sourceId}: effect ${effect.type} for cut NPC ${npcId} skipped`);
        continue;
      }
      switch (effect.type) {
        case "ADD_JING_TAI_RECORD": {
          const value = effect.value as { id?: string } | string | undefined;
          const recordId = typeof value === "string" ? value : value?.id;
          const jingTai = ensureNpcRelation(state, "jing_tai");
          if (recordId) jingTai.flags[`jing_tai_record:${recordId}`] = true;
          break;
        }
        case "UNLOCK_BODY_AGENT_READER": {
          const relation = ensureNpcRelation(state, npcId ?? "jing_tai");
          relation.flags.body_agent_reader = true;
          break;
        }
        case "SET_BODY_AGENT_EXPRESSION": {
          const jingTai = ensureNpcRelation(state, "jing_tai");
          jingTai.flags[`body_agent_expression:${String(effect.value ?? "")}`] = true;
          break;
        }
        case "SET_NPC_AVAILABILITY": {
          const relation = ensureNpcRelation(state, npcId ?? "");
          relation.temporarilyUnavailable = effect.temporarilyUnavailable === true;
          const months =
            typeof effect.unavailableMonths === "number" ? effect.unavailableMonths : 0;
          relation.unavailableUntilMonth =
            months > 0 ? state.time.absoluteMonth + months : undefined;
          break;
        }
        case "ADD_INJURY_RISK_REDUCTION_CHARGE": {
          const meta = engineMeta(state);
          meta.injuryRiskReductionCharges =
            (meta.injuryRiskReductionCharges ?? 0) +
            (typeof effect.value === "number" ? effect.value : 1);
          break;
        }
        case "ZHOU_RECORD_SPEND": {
          const meta = engineMeta(state);
          meta.zhouSpendTotal =
            (meta.zhouSpendTotal ?? 0) +
            (typeof effect.value === "number" ? effect.value : 0);
          const zhou = ensureNpcRelation(state, "zhou_kai_dan");
          zhou.flags.zhou_spend_recorded = true;
          break;
        }
        case "ZHOU_CLOSE_ROMANCE": {
          const zhou = ensureNpcRelation(state, "zhou_kai_dan");
          zhou.flags.romance_route_closed = true;
          break;
        }
        case "ADD_INJURY_RISK_INCREASE_CHARGE": {
          const meta = engineMeta(state);
          meta.injuryRiskIncreaseCharges =
            (meta.injuryRiskIncreaseCharges ?? 0) +
            (typeof effect.value === "number" ? effect.value : 1);
          break;
        }
        default: {
          // social_autopilot: first NPC interaction each month, trust +20%.
          const meta = engineMeta(state);
          if (
            effect.type === "ADD_RELATION" &&
            typeof effect.value === "number" &&
            effect.value > 0 &&
            meta.rareTalentId === "social_autopilot" &&
            meta.socialAutopilotMonth !== state.time.absoluteMonth
          ) {
            meta.socialAutopilotMonth = state.time.absoluteMonth;
            passthrough.push({ ...effect, value: Math.round(effect.value * 1.2 * 10) / 10 });
          } else {
            passthrough.push(effect);
          }
        }
      }
    }
    const { unhandled } = applyEffects(state, ledger, passthrough, sourceId, {
      refreshStage: (s, id) => refreshNpcStage(s, this.content, id),
    });
    for (const effect of unhandled) {
      warnings.push(`${sourceId}: unhandled effect ${effect.type} skipped`);
    }
  }

  /** MonthEngine.ApplyAnomalyChoiceOperation + UnifiedState.AdjustAnomaly. */
  private applyAnomalyChoiceOperation(
    state: GameState,
    ledger: MonthLedger,
    prepared: PreparedMonth,
    choice: Choice,
  ): void {
    const dynamic = choice.dynamicAnomaly as
      | { target?: string; level?: number; duration?: number }
      | undefined;
    if (dynamic) {
      const targetId =
        dynamic.target === undefined || dynamic.target === "other"
          ? prepared.compensationPartId
          : dynamic.target;
      if (targetId) {
        applyAbnormalPart(state, ledger, `choice:${choice.id}`, {
          partId: targetId,
          level: dynamic.level ?? 1,
          duration: dynamic.duration,
          sourceEventId: prepared.event.id,
        });
      }
    }
    const adjustment = choice.anomalyAdjustment as
      | {
          target?: string;
          levelDelta?: number;
          monthsDelta?: number;
          resetMonths?: number;
        }
      | undefined;
    if (!adjustment) return;
    const entries = Object.entries(state.activeAnomalies);
    if (entries.length === 0) return;
    let targetId: string | undefined;
    if (adjustment.target === "highest") {
      targetId = entries.sort((a, b) => b[1].level - a[1].level)[0]![0];
    } else if (adjustment.target === "level_one") {
      targetId = entries.find(([, a]) => a.level === 1)?.[0];
    } else if (adjustment.target === "self") {
      targetId = prepared.event.partId as string | undefined;
    } else {
      targetId = adjustment.target;
    }
    if (!targetId) return;
    const anomaly = state.activeAnomalies[targetId];
    if (!anomaly) return;
    const before = anomaly.level;
    const levelDelta = adjustment.levelDelta ?? 0;
    anomaly.level = clamp(before + levelDelta, 0, 3);
    if (levelDelta < 0 && anomaly.level > 0) {
      anomaly.remainingMonths = anomalyStageMonths(anomaly.level);
      anomaly.createdMonth = state.time.absoluteMonth;
    } else if (adjustment.resetMonths !== undefined) {
      anomaly.remainingMonths = adjustment.resetMonths;
      anomaly.createdMonth = state.time.absoluteMonth;
    } else {
      anomaly.remainingMonths += adjustment.monthsDelta ?? 0;
    }
    if (anomaly.level !== before) {
      recordChange(
        ledger,
        `choice:${choice.id}`,
        `activeAnomalies.${targetId}`,
        before,
        anomaly.level - before,
        anomaly.level,
      );
    }
    if (anomaly.level <= 0 || anomaly.remainingMonths <= 0) {
      anomaly.level = Math.max(1, anomaly.level);
      advanceAnomalyStage(state, ledger, `choice:${choice.id}`, targetId);
    }
    recalculateHealthCap(state, ledger, `choice:${choice.id}`);
  }

  /** NpcEventService.ResolveEvent bookkeeping for jam participants. */
  private resolveNpcEvent(state: GameState, event: GameEvent, choice: Choice): void {
    const now = state.time.absoluteMonth;
    const defer = choice.deferEventCompletion === true;
    const participants = asArray<string>(event.npcIds).filter(isJamNpc);
    const primaryId = primaryNpcId(event);
    const targets =
      participants.length > 0
        ? participants
        : primaryId && isJamNpc(primaryId)
          ? [primaryId]
          : [];
    for (const npcId of targets) {
      const relation = ensureNpcRelation(state, npcId);
      if (event.type === "INTRO") completeIntroduction(state, npcId);
      if (event.foreshadowOnly !== true) {
        relation.interactionCount += 1;
        relation.lastSeenMonth = now;
        relation.monthsSinceLastSeen = 0;
      }
      if (!defer && event.repeatable !== true) {
        if (!relation.completedEvents.includes(event.id)) {
          relation.completedEvents.push(event.id);
        }
        relation.pendingEvents = relation.pendingEvents.filter((id) => id !== event.id);
        if (typeof event.storyStage === "number") {
          relation.storyStage = Math.max(relation.storyStage, event.storyStage);
        }
      }
      const revealed = (event.revealedFlags ?? {}) as Record<string, boolean>;
      for (const [flag, value] of Object.entries(revealed)) {
        relation.flags[flag] = value;
      }
      if (
        event.formerLoverEvent === true &&
        relation.relationshipResult === "FORMER_LOVER"
      ) {
        relation.lastFormerLoverEventMonth = now;
      }
    }
    if (choice.deferEventCompletion !== true) npcEventResolved(state, event);
  }

  /**
   * MonthEngine.SimulateTraining, slimmed (no location windows, no NPC
   * reserved visit, no monthTrainingDecision UI override): inertia 0.60
   * and bodyFactor from context, choice trainingDecision overrides visits
   * (BodyComboEventEngine.ResolveVisits).
   */
  private simulateTraining(
    state: GameState,
    prepared: PreparedMonth,
    choice: Choice,
    trainingBlocked: boolean,
    rng: Rng,
  ): MonthResult["training"] {
    const preview = prepared.trainingPreview;
    let availableWindows = rng.int(preview.minimum, Math.max(preview.minimum, preview.maximum));
    const multiplier =
      typeof choice.trainingSessionMultiplier === "number"
        ? choice.trainingSessionMultiplier
        : undefined;
    if (trainingBlocked) {
      availableWindows = 0;
    } else if (multiplier !== undefined) {
      availableWindows = Math.floor(availableWindows * clamp(multiplier, 0, 1) + 0.5);
    }
    const delta =
      typeof choice.trainingSessionDelta === "number" ? choice.trainingSessionDelta : 0;
    // CareerMajorEventService.ApplyModifiers: trainingVisitDelta sum.
    const modifierDelta = (state.careerMajorProgress?.modifiers ?? [])
      .filter((m) => m.remainingMonths > 0)
      .reduce((sum, m) => sum + (m.trainingVisitDelta ?? 0), 0);
    availableWindows = Math.max(0, availableWindows + delta + modifierDelta);

    let inertia = 0.6;
    if (prepared.ledger.facts.KEPT_SMALL_WINDOW) inertia += 0.18;
    if (prepared.ledger.facts.POSTPONED_RESTART) inertia -= 0.55;
    const context = prepared.context;
    const bodyAvailability =
      context.recoveryCondition * 0.45 +
      context.sleepQuality * 0.3 +
      state.liveState.health * 0.25;
    let bodyFactor = clamp(bodyAvailability / 70, 0.35, 1.05);
    if (prepared.ledger.facts.CHOSE_REST) bodyFactor += 0.1;
    let actualVisits = clamp(
      Math.floor(availableWindows * inertia * bodyFactor + 0.5),
      0,
      availableWindows,
    );

    const decision = choice.trainingDecision as
      | { finalVisits?: number | string }
      | undefined;
    if (trainingBlocked) {
      actualVisits = 0;
    } else if (decision?.finalVisits !== undefined) {
      const planned = prepared.plannedSessions;
      const finalVisits = decision.finalVisits;
      actualVisits =
        typeof finalVisits === "number"
          ? Math.max(0, finalVisits)
          : finalVisits === "half"
            ? Math.max(1, Math.ceil(planned / 2))
            : finalVisits === "planned_plus_one"
              ? planned + 1
              : planned;
    }
    if (actualVisits === 0) prepared.ledger.facts.NO_GYM = 1;
    else if (actualVisits === 1) prepared.ledger.facts.TRAINED_ONCE = 1;
    else prepared.ledger.facts.TRAINED_REGULARLY = 1;
    return {
      plannedSessions: prepared.plannedSessions,
      availableWindows,
      actualVisits,
      effectiveSessions: actualVisits,
      cancelledSessions: Math.max(0, prepared.plannedSessions - actualVisits),
      blocked: trainingBlocked,
    };
  }

  /**
   * MonthEngine.SettleMonth, slimmed: training energy cost, health wear,
   * recovery-modifier-scaled body-stat growth. Equipment/shop modifiers
   * and state-history averages are cut (averages use current vitals).
   */
  private settleMonth(
    state: GameState,
    ledger: MonthLedger,
    prepared: PreparedMonth,
    choice: Choice,
    training: MonthResult["training"],
  ): void {
    const sessions = training.effectiveSessions;
    const trainingEnergyCost = Math.max(
      0,
      Math.min(22, Math.ceil(training.actualVisits * 0.9)),
    );
    applyStateDelta(state, ledger, "month_training", "liveState.energy", -trainingEnergyCost);

    const live = state.liveState;
    let healthWear = 0;
    if (live.energy < 30) healthWear += 2;
    if (live.stress >= 75) healthWear += 2;
    if (Object.keys(state.activeAnomalies).length > 0) healthWear += 1;
    if (ledger.facts.BROKEN_SLEEP) healthWear += 1;
    healthWear = Math.min(5, healthWear);
    if (healthWear > 0) {
      applyStateDelta(state, ledger, "month_body_wear", "liveState.health", -healthWear);
    }

    let recoveryModifier =
      typeof choice.trainingGrowthModifier === "number"
        ? choice.trainingGrowthModifier
        : 1;
    for (const modifier of state.careerMajorProgress?.modifiers ?? []) {
      if (modifier.remainingMonths > 0) {
        recoveryModifier *= modifier.trainingGainMultiplier ?? 1;
      }
    }
    if (live.energy < 40 || live.stress >= 70 || live.health < 50) {
      recoveryModifier *= 0.4;
    } else if (live.energy < 60 || live.stress >= 40) {
      recoveryModifier *= 0.7;
    }
    const muscleDelta = sessions * 0.06 * recoveryModifier;
    let fatDelta = sessions * -0.04 * recoveryModifier;
    let weightDelta = muscleDelta - sessions * 0.02;
    if (ledger.facts.IRREGULAR_MEALS) {
      fatDelta += 0.1;
      weightDelta += 0.05;
    }
    const enduranceDelta = Math.floor((sessions / 2) * recoveryModifier + 0.5);
    const strengthDelta = Math.floor(
      Math.max(0, sessions - 1) * recoveryModifier + 0.5,
    );
    applyStateDelta(state, ledger, "month_training", "playerStats.weight", weightDelta);
    applyStateDelta(state, ledger, "month_training", "playerStats.bodyFat", fatDelta);
    applyStateDelta(state, ledger, "month_training", "playerStats.muscleMass", muscleDelta);
    applyStateDelta(state, ledger, "month_training", "playerStats.strength", strengthDelta);
    applyStateDelta(state, ledger, "month_training", "playerStats.endurance", enduranceDelta);

    if (
      ledger.facts.CHOSE_REST &&
      live.health >= 60 &&
      live.energy >= 60 &&
      live.stress < 40 &&
      Object.keys(state.activeAnomalies).length === 0
    ) {
      applyStateDelta(state, ledger, "month_recovery", "liveState.health", 2);
    }
    void prepared;
  }
}
