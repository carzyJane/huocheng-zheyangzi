import { createRngState } from "./rng.js";
import type {
  AnnualPlan,
  AwarenessStage,
  GameState,
  MonthLedger,
  NpcRelation,
  Tendencies,
} from "./types.js";

/**
 * Slim port of scripts/core/GameState.lua (CreateNew/AdvanceMonth) and
 * scripts/core/UnifiedState.lua (Ensure/ApplyDelta/ApplyAbnormalPart/
 * ApplyGlobalRules/health cap). Cut systems get no state at all.
 */

export function clamp(value: number, minimum: number, maximum: number): number {
  return Math.max(minimum, Math.min(maximum, value));
}

/** Lua Round: math.floor(value * factor + 0.5) / factor (half up, also for negatives). */
export function roundLua(value: number, digits = 0): number {
  const factor = 10 ** digits;
  return Math.floor(value * factor + 0.5) / factor;
}

/** Definitions.AnnualCommitments hiddenWeeklyTargetRange, as named objects. */
export const COMMITMENT_WEEKLY_RANGES: Record<string, { min: number; max: number }> = {
  APPEAR_IN_LIFE: { min: 1, max: 1 },
  KEEP_REGULAR: { min: 2, max: 2 },
  RESERVE_SPACE: { min: 3, max: 3 },
  YEAR_PRIORITY: { min: 4, max: 5 },
};

/** EconomyData.InitialBalance. */
export const INITIAL_BALANCE = 80;

export const DEFAULT_TENDENCIES: Tendencies = {
  appearanceFocus: 0,
  performanceDrive: 0,
  foodControl: 0,
  weightGainAcceptance: 0,
  movementRisk: 0,
  bodyRespect: 5,
  socialDisplay: 0,
  theoryReliance: 0,
  publicRealityGap: 0,
  jiahaoization: 0,
};

export interface CreateNewGameOptions {
  name: string;
  identityId: string;
  /** Wish id, e.g. "GET_STRONGER". */
  wish: string;
  /** Commitment id, e.g. "KEEP_REGULAR". */
  commitment: string;
  seed: number;
  subtype?: string;
  gender?: string;
  startAge?: number;
  lifeTags?: string[];
  lifeBackground?: GameState["lifeBackground"];
  /** Overrides COMMITMENT_WEEKLY_RANGES[commitment] when content provides it. */
  weeklyTargetRange?: { min: number; max: number };
  initialBalance?: number;
}

export function createAnnualPlan(
  year: number,
  commitment: string,
  range: { min: number; max: number },
  startedAtMonth: number,
): AnnualPlan {
  return {
    year,
    commitment,
    hiddenWeeklyTargetRange: { min: range.min, max: range.max },
    startedAtMonth,
  };
}

export function createNewGame(options: CreateNewGameOptions): GameState {
  const range =
    options.weeklyTargetRange ??
    COMMITMENT_WEEKLY_RANGES[options.commitment] ??
    COMMITMENT_WEEKLY_RANGES.KEEP_REGULAR!;
  const state: GameState = {
    version: 1,
    playerName: options.name,
    gender: options.gender ?? "female",
    ...(options.startAge !== undefined ? { startAge: options.startAge } : {}),
    phase: "MONTH_ACTIVE",
    time: { absoluteMonth: 1, year: 1, month: 1 },
    identity: {
      category: options.identityId,
      ...(options.subtype !== undefined ? { subtype: options.subtype } : {}),
    },
    lifeTags: [...(options.lifeTags ?? [])],
    lifeBackground: { ...(options.lifeBackground ?? {}) },
    initialWish: options.wish,
    annualPlans: [createAnnualPlan(1, options.commitment, range, 1)],
    // GameState.CreateNew defaults (bodyProfile absent in jam setup).
    liveState: { health: 72, permanentMaxHealth: 100, maxHealth: 100, energy: 65, stress: 35 },
    playerStats: { weight: 62.4, bodyFat: 24.7, muscleMass: 23.8, strength: 10, endurance: 30 },
    activeAnomalies: {},
    tendencies: { ...DEFAULT_TENDENCIES },
    economy: { balance: options.initialBalance ?? INITIAL_BALANCE, totalEarned: 0, totalSpent: 0 },
    npcRelations: {},
    triggeredEvents: {},
    rngState: createRngState(options.seed),
  };
  return state;
}

export function createLedger(state: GameState): MonthLedger {
  return {
    year: state.time.year,
    month: state.time.month,
    absoluteMonth: state.time.absoluteMonth,
    facts: {},
    statChanges: [],
    moneyChanges: [],
    bodyConditionChanges: [],
    selectedResultText: [],
    healthCapChanges: [],
  };
}

export function defaultNpcRelation(): NpcRelation {
  // NpcRelationshipService.DefaultState, slimmed. currentState has no
  // default text here: Lua copied npc.defaultStateText from NpcData, which
  // is content, so the engine/UI supplies it.
  return {
    trust: 0,
    affinities: { romance: 0, friend: 0 },
    stage: "FAMILIAR_FACE",
    storyStage: 0,
    flags: {},
    counters: {},
    pendingEvents: [],
    completedEvents: [],
    sharedExperiences: [],
    interactionCount: 0,
    introCompleted: false,
    discovered: false,
    heardAbout: false,
    awarenessStage: "UNKNOWN",
    monthsSinceLastSeen: 0,
    isActive: true,
    temporarilyUnavailable: false,
  };
}

export const AWARENESS_ORDER: Record<AwarenessStage, number> = {
  UNKNOWN: 0,
  HEARD_ABOUT: 1,
  SEEN: 2,
  INTRODUCED: 3,
  FAMILIAR: 4,
  TRUSTED: 5,
  CLOSE: 6,
};

/** NpcRelationshipService.NormalizeAwareness. */
export function normalizeAwareness(relation: NpcRelation): void {
  let awareness: AwarenessStage = relation.awarenessStage;
  if (!(awareness in AWARENESS_ORDER)) {
    const hasProgress =
      relation.trust !== 0 ||
      relation.interactionCount > 0 ||
      relation.relationshipResult !== undefined ||
      (relation.completedEvents?.length ?? 0) > 0 ||
      (relation.sharedExperiences?.length ?? 0) > 0;
    if (relation.introCompleted || hasProgress) {
      awareness = "INTRODUCED";
    } else if (relation.discovered) {
      awareness = "SEEN";
    } else if (relation.heardAbout) {
      awareness = "HEARD_ABOUT";
    } else {
      awareness = "UNKNOWN";
    }
  }
  relation.awarenessStage = awareness;
  relation.introCompleted =
    relation.introCompleted === true || AWARENESS_ORDER[awareness] >= AWARENESS_ORDER.INTRODUCED;
  relation.discovered = relation.introCompleted;
  relation.heardAbout = AWARENESS_ORDER[awareness] >= AWARENESS_ORDER.HEARD_ABOUT;
}

/**
 * Get-or-create an NPC relation, filling defaults and clamping like
 * NpcRelationshipService.EnsureState. Unlike Lua this never returns nil:
 * Lua returned nil for npcIds missing from NpcData, but the domain layer
 * has no NPC registry — unknown ids are a content-validation concern.
 */
export function ensureNpcRelation(state: GameState, npcId: string): NpcRelation {
  state.npcRelations = state.npcRelations ?? {};
  let relation = state.npcRelations[npcId];
  if (!relation) {
    relation = defaultNpcRelation();
    state.npcRelations[npcId] = relation;
  }
  const defaults = defaultNpcRelation();
  for (const key of Object.keys(defaults) as Array<keyof NpcRelation>) {
    if (relation[key] === undefined) {
      (relation as unknown as Record<string, unknown>)[key] = defaults[key];
    }
  }
  relation.affinities = relation.affinities ?? { romance: 0, friend: 0 };
  relation.affinities.romance = clamp(relation.affinities.romance ?? 0, 0, 100);
  relation.affinities.friend = clamp(relation.affinities.friend ?? 0, 0, 100);
  relation.trust = clamp(relation.trust ?? 0, -100, 100);
  relation.flags = relation.flags ?? {};
  relation.counters = relation.counters ?? {};
  relation.pendingEvents = relation.pendingEvents ?? [];
  relation.completedEvents = relation.completedEvents ?? [];
  relation.sharedExperiences = relation.sharedExperiences ?? [];
  normalizeAwareness(relation);
  return relation;
}

/** Highest active anomaly level, 0 when none. Jam range 0-3. */
export function highestAnomalyLevel(state: GameState): number {
  let highest = 0;
  for (const anomaly of Object.values(state.activeAnomalies ?? {})) {
    highest = Math.max(highest, clamp(anomaly.level ?? 1, 0, 3));
  }
  return highest;
}

/**
 * UnifiedState.CalculateHealthCap, jam subset: permanent cap and anomaly
 * cap only (disease/special penalties belonged to cut systems).
 * Lua caps by level: 1->95, 2->85, 3->70 (4->50 cut), minus 5 per extra
 * affected part up to 10, effective clamped to 40..100.
 */
export function calculateHealthCap(state: GameState): {
  permanent: number;
  anomaly: number;
  highestAnomalyLevel: number;
  affectedPartCount: number;
  effective: number;
} {
  const permanent = clamp(
    state.liveState?.permanentMaxHealth ?? state.liveState?.maxHealth ?? 100,
    40,
    100,
  );
  const caps: Record<number, number> = { 1: 95, 2: 85, 3: 70 };
  let highest = 0;
  let affected = 0;
  for (const anomaly of Object.values(state.activeAnomalies ?? {})) {
    highest = Math.max(highest, clamp(anomaly.level ?? 1, 1, 3));
    affected += 1;
  }
  let anomalyCap = highest > 0 ? caps[highest]! : 100;
  anomalyCap -= Math.min(10, Math.max(0, affected - 1) * 5);
  return {
    permanent,
    anomaly: anomalyCap,
    highestAnomalyLevel: highest,
    affectedPartCount: affected,
    effective: clamp(Math.min(permanent, anomalyCap), 40, 100),
  };
}

/** UnifiedState.RecalculateHealthCap: applies cap, clamps current health. */
export function recalculateHealthCap(
  state: GameState,
  ledger?: MonthLedger | null,
  sourceId = "health_cap_recalculation",
): ReturnType<typeof calculateHealthCap> {
  state.liveState = state.liveState ?? {
    health: 72,
    permanentMaxHealth: 100,
    maxHealth: 100,
    energy: 65,
    stress: 35,
  };
  const beforeCap = state.liveState.maxHealth ?? state.liveState.permanentMaxHealth ?? 100;
  const beforeHealth = state.liveState.health ?? 72;
  const cap = calculateHealthCap(state);
  state.liveState.permanentMaxHealth = cap.permanent;
  state.liveState.maxHealth = cap.effective;
  state.liveState.health = Math.min(beforeHealth, cap.effective);
  if (ledger && beforeCap !== cap.effective) {
    ledger.healthCapChanges.push({
      sourceId,
      before: beforeCap,
      after: cap.effective,
      highestAnomalyLevel: cap.highestAnomalyLevel,
      affectedPartCount: cap.affectedPartCount,
    });
    recordChange(ledger, sourceId, "liveState.maxHealth", beforeCap, cap.effective - beforeCap, cap.effective);
  }
  if (ledger && state.liveState.health !== beforeHealth) {
    recordChange(ledger, sourceId, "liveState.health", beforeHealth, state.liveState.health - beforeHealth, state.liveState.health);
  }
  return cap;
}

export function recordChange(
  ledger: MonthLedger | null | undefined,
  sourceId: string | undefined,
  target: string,
  before: number,
  delta: number,
  after: number,
): void {
  if (!ledger) return;
  ledger.statChanges.push({
    year: ledger.year,
    month: ledger.month,
    sourceEventId: sourceId,
    target,
    before,
    delta,
    after,
  });
}

/**
 * Fill defaults on a (possibly partial / older-save) state, in place.
 * Slim UnifiedState.Ensure: no legacy migrations, just jam fields.
 * Returns the same object for chaining.
 */
export function ensureState(state: GameState): GameState {
  state.version = state.version ?? 1;
  state.playerName = state.playerName ?? "You";
  state.phase = state.phase ?? "MONTH_ACTIVE";
  state.time = state.time ?? { absoluteMonth: 1, year: 1, month: 1 };
  state.time.absoluteMonth = state.time.absoluteMonth ?? 1;
  state.time.year = state.time.year ?? 1;
  state.time.month = state.time.month ?? 1;
  state.identity = state.identity ?? { category: "office_worker" };
  state.lifeTags = state.lifeTags ?? [];
  state.lifeBackground = state.lifeBackground ?? {};
  state.annualPlans = state.annualPlans ?? [];
  state.liveState = state.liveState ?? {
    health: 72,
    permanentMaxHealth: 100,
    maxHealth: 100,
    energy: 65,
    stress: 35,
  };
  state.liveState.permanentMaxHealth = clamp(
    state.liveState.permanentMaxHealth ?? state.liveState.maxHealth ?? 100,
    40,
    100,
  );
  state.liveState.health = state.liveState.health ?? 72;
  state.liveState.energy = state.liveState.energy ?? 65;
  state.liveState.stress = state.liveState.stress ?? 35;
  state.playerStats = state.playerStats ?? {
    weight: 62.4,
    bodyFat: 24.7,
    muscleMass: 23.8,
    strength: 10,
    endurance: 30,
  };
  state.activeAnomalies = state.activeAnomalies ?? {};
  state.tendencies = { ...DEFAULT_TENDENCIES, ...(state.tendencies ?? {}) };
  state.economy = state.economy ?? { balance: INITIAL_BALANCE, totalEarned: 0, totalSpent: 0 };
  state.economy.balance = state.economy.balance ?? INITIAL_BALANCE;
  state.economy.totalEarned = state.economy.totalEarned ?? 0;
  state.economy.totalSpent = state.economy.totalSpent ?? 0;
  state.npcRelations = state.npcRelations ?? {};
  for (const npcId of Object.keys(state.npcRelations)) ensureNpcRelation(state, npcId);
  state.triggeredEvents = state.triggeredEvents ?? {};
  state.rngState = state.rngState ?? createRngState(1);
  recalculateHealthCap(state);
  return state;
}

/**
 * UnifiedState.ApplyDelta. Target is "liveState.<key>" or
 * "playerStats.<key>"; unknown/non-numeric targets return false (Lua).
 * Health gains are damped by current health unless the source is medical
 * (sourceId contains "hospital") or a career event (STU-/OFF-/PUB-/PLT-/
 * CAR-/FRE- prefix) — preserved from Lua.
 */
export function applyStateDelta(
  state: GameState,
  ledger: MonthLedger | null | undefined,
  sourceId: string | undefined,
  target: string,
  delta: number,
): boolean {
  ensureState(state);
  const dot = target.indexOf(".");
  if (dot < 0) return false;
  const root = target.slice(0, dot);
  const key = target.slice(dot + 1);
  const container: Record<string, number> | null =
    root === "liveState"
      ? (state.liveState as unknown as Record<string, number>)
      : root === "playerStats"
        ? (state.playerStats as unknown as Record<string, number>)
        : null;
  if (!container || typeof container[key] !== "number") return false;
  const before = container[key]!;
  let effectiveDelta = delta;
  if (target === "liveState.health" && effectiveDelta > 0) {
    const source = sourceId ?? "";
    const medical = source.includes("health_location:hospital") || source.includes("hospital_");
    const career = /^(STU|OFF|PUB|PLT|CAR|FRE)-/.test(source);
    if (!medical && !career) {
      let factor = 1;
      if (before >= 95) factor = 0;
      else if (before >= 85) factor = 0.25;
      else if (before >= 70) factor = 0.5;
      else if (before >= 50) factor = 0.8;
      effectiveDelta = roundLua(effectiveDelta * factor, 1);
    }
  }
  const maximum = target === "liveState.health" ? (state.liveState.maxHealth ?? 100) : 100;
  let after = clamp(before + effectiveDelta, 0, maximum);
  if (key === "weight") after = clamp(before + effectiveDelta, 35, 180);
  if (key === "bodyFat") after = clamp(before + effectiveDelta, 5, 50);
  if (key === "muscleMass") after = clamp(before + effectiveDelta, 10, 60);
  if (key === "weight" || key === "bodyFat" || key === "muscleMass") {
    after = roundLua(after, 1);
  }
  if (after === before) return true;
  container[key] = after;
  recordChange(ledger, sourceId, target, before, after - before, after);
  return true;
}

/** Anomaly stage duration in months by level (Lua ANOMALY_STAGE_MONTHS, 1-3). */
export function anomalyStageMonths(level: number): number {
  const table: Record<number, number> = { 1: 1, 2: 2, 3: 2 };
  return table[clamp(level || 1, 1, 3)] ?? 1;
}

/**
 * UnifiedState.ApplyAbnormalPart, jam subset: no ice-pack item, no
 * recovery-phase recurrence, no occupational conditions. Level only ever
 * rises to max(before, requested), clamped to 0-3 (Lua 0-4).
 */
export function applyAbnormalPart(
  state: GameState,
  ledger: MonthLedger | null | undefined,
  sourceId: string | undefined,
  effect: {
    partId?: string;
    part?: string;
    label?: string;
    level?: number;
    duration?: number;
    remainingMonths?: number;
    sourceEventId?: string;
  },
): boolean {
  ensureState(state);
  const key = effect.partId ?? effect.part ?? "unknown";
  const beforePart = state.activeAnomalies[key];
  const before = beforePart?.level ?? 0;
  const requestedLevel = effect.level ?? 1;
  const after = clamp(Math.max(before, requestedLevel), 0, 3);
  if (after <= 0 && before <= 0) return false;
  const stageMonths = anomalyStageMonths(after);
  const requestedMonths = effect.duration ?? effect.remainingMonths ?? stageMonths;
  state.activeAnomalies[key] = {
    part: effect.label ?? effect.part ?? key,
    level: after,
    sourceEventId: effect.sourceEventId ?? sourceId,
    remainingMonths: Math.max(requestedMonths, stageMonths),
    createdMonth: state.time.absoluteMonth,
  };
  if (after > before && ledger) {
    ledger.bodyConditionChanges.push({
      partId: key,
      part: effect.label ?? effect.part ?? key,
      kind: before > 0 ? "LEVEL_WORSENED" : "NEW_ANOMALY",
      beforeLevel: before,
      level: after,
      sourceId,
    });
  }
  recordChange(ledger, sourceId, `activeAnomalies.${key}`, before, after - before, after);
  recalculateHealthCap(state, ledger, sourceId);
  return true;
}

/**
 * UnifiedState.ApplyGlobalRules, jam subset: only the high_consumption
 * tag chain (stress drains energy; low energy hurts health and worsens
 * anomalies; low health drains energy). Anomaly worsening clamps to 3.
 */
export function applyGlobalRules(
  state: GameState,
  ledger: MonthLedger | null | undefined,
  sourceId: string,
  tags: readonly string[] | undefined,
): void {
  ensureState(state);
  const tagSet = new Set(tags ?? []);
  if (!tagSet.has("high_consumption")) return;
  const live = state.liveState;
  if (live.stress >= 80) {
    applyStateDelta(state, ledger, `${sourceId}:high_stress`, "liveState.energy", -5);
  } else if (live.stress >= 60) {
    applyStateDelta(state, ledger, `${sourceId}:high_stress`, "liveState.energy", -2);
  }
  if (live.energy < 20) {
    applyStateDelta(state, ledger, `${sourceId}:low_energy`, "liveState.health", -4);
    for (const [key, anomaly] of Object.entries(state.activeAnomalies)) {
      const before = anomaly.level ?? 1;
      anomaly.level = clamp(before + 1, 1, 3);
      if (anomaly.level !== before) {
        recordChange(ledger, `${sourceId}:low_energy`, `activeAnomalies.${key}`, before, anomaly.level - before, anomaly.level);
        ledger?.bodyConditionChanges.push({
          partId: key,
          part: anomaly.part ?? key,
          kind: "LEVEL_WORSENED",
          beforeLevel: before,
          level: anomaly.level,
          sourceId: `${sourceId}:low_energy`,
        });
      }
    }
  } else if (live.energy < 40) {
    applyStateDelta(state, ledger, `${sourceId}:low_energy`, "liveState.health", -2);
  }
  if (live.health < 60) {
    applyStateDelta(state, ledger, `${sourceId}:low_health`, "liveState.energy", -3);
  }
  recalculateHealthCap(state, ledger, sourceId);
}

/** GameState.AdvanceMonth (ledger lifetime is the engine's problem now). */
export function advanceMonth(state: GameState): GameState {
  ensureState(state);
  state.time.absoluteMonth += 1;
  state.time.month += 1;
  if (state.time.month > 12) {
    state.time.month = 1;
    state.time.year += 1;
  }
  state.phase = "MONTH_ACTIVE";
  return state;
}

/** Record that an event fired (dedup/cooldown/ending bookkeeping). */
export function markEventTriggered(state: GameState, eventId: string, choiceId?: string): void {
  ensureState(state);
  const month = state.time.absoluteMonth;
  const existing = state.triggeredEvents[eventId];
  if (existing) {
    existing.count += 1;
    existing.lastMonth = month;
    if (choiceId !== undefined) existing.lastChoiceId = choiceId;
  } else {
    state.triggeredEvents[eventId] = {
      count: 1,
      firstMonth: month,
      lastMonth: month,
      lastChoiceId: choiceId,
    };
  }
}

export function currentAgeYears(state: GameState): number | undefined {
  if (state.startAge === undefined) return undefined;
  return state.startAge + Math.floor((state.time.absoluteMonth - 1) / 12);
}
