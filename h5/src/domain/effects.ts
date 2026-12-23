import {
  addCareerModifier,
  addCareerTag,
  addLifeMajorTag,
  adjustMonthlyIncome,
  changeCareer,
  changeLifeStatus,
  enterUnemployment,
  queueLifeFollowup,
  startChildPlan,
} from "./major.js";
import { Rng } from "./rng.js";
import {
  AWARENESS_ORDER,
  applyAbnormalPart,
  applyStateDelta,
  clamp,
  ensureNpcRelation,
  ensureState,
  normalizeAwareness,
} from "./state.js";
import type {
  AwarenessStage,
  EffectType,
  GameState,
  MonthLedger,
  RawEffect,
} from "./types.js";

/**
 * Jam subset of scripts/core/EffectExecutor.lua (+ the
 * NpcRelationshipService setters it delegates to).
 *
 * Supported: the 8 core types named in the inventory (STATE_DELTA,
 * ADD_RELATION, ADD_NPC_FLAG, ADD_FACT, ADD_TENDENCY, SET_NPC_STATE,
 * SET_RELATIONSHIP_RESULT, ADD_MONEY) plus the cheap NPC/body setters the
 * jam content actually uses (ABNORMAL_PART, SET_NPC_TRUST,
 * ADD_NPC_AFFINITY, ADD_NPC_COUNTER, QUEUE_NPC_EVENT,
 * ADD_SHARED_EXPERIENCE, SET_NPC_STORY_STAGE, SET_NPC_AWARENESS,
 * SET_NPC_LOCATIONS, SET_NPC_STATE_BY_RELATIONSHIP). Everything else
 * (training-location unlocks, buffs, career/life-major tags, JingTai/Zhou
 * records, unemployment, ...) belongs to cut systems.
 *
 * Unlike Lua, unknown/invalid effects are NOT silently swallowed:
 * applyEffect returns { handled: false, reason } so content validation
 * and the engine can surface them.
 */

export const SUPPORTED_EFFECT_TYPES = [
  "STATE_DELTA",
  "ABNORMAL_PART",
  "ADD_FACT",
  "ADD_TENDENCY",
  "ADD_RELATION",
  "SET_NPC_TRUST",
  "ADD_NPC_AFFINITY",
  "ADD_NPC_COUNTER",
  "ADD_NPC_FLAG",
  "SET_NPC_STATE",
  "SET_NPC_STATE_BY_RELATIONSHIP",
  "SET_NPC_STORY_STAGE",
  "SET_NPC_AWARENESS",
  "SET_NPC_LOCATIONS",
  "SET_RELATIONSHIP_RESULT",
  "QUEUE_NPC_EVENT",
  "ADD_SHARED_EXPERIENCE",
  "ADD_MONEY",
  // Full-port phase 1: NPC-pool system effects, recorded into
  // state.systemRecords / relation fields (typed subsystems land later).
  "SET_NPC_AVAILABILITY",
  "UNLOCK_TRAINING_LOCATION",
  "DEFER_TRAINING_LOCATION_UNLOCK",
  "ADD_INJURY_RISK_REDUCTION_CHARGE",
  "ADD_INJURY_RISK_INCREASE_CHARGE",
  "SHORTEN_ANOMALY_RECOVERY",
  "ADD_JING_TAI_RECORD",
  "UNLOCK_BODY_AGENT_READER",
  "SET_BODY_AGENT_EXPRESSION",
  "ZHOU_RECORD_SPEND",
  "ZHOU_CLOSE_ROMANCE",
  "UNLOCK_ARUO_VENDING",
  // CareerMajor / LifeStatusMajor service effects (phase 2).
  "ADD_CAREER_TAG",
  "ADD_LIFE_MAJOR_TAG",
  "CHANGE_LIFE_STATUS",
  "QUEUE_LIFE_FOLLOWUP",
  "START_CHILD_PLAN",
  "ADD_CAREER_MODIFIER",
  "ADJUST_MONTHLY_INCOME",
  "CHANGE_CAREER",
  "ENTER_UNEMPLOYMENT",
  "ROLL_UNEMPLOYMENT",
] as const satisfies readonly EffectType[];

export function isSupportedEffectType(type: string): type is EffectType {
  return (SUPPORTED_EFFECT_TYPES as readonly string[]).includes(type);
}

export interface EffectResult {
  type: string;
  /** False = unknown type or invalid payload; nothing was applied. */
  handled: boolean;
  /** False = handled but intentionally a no-op (Lua semantics, e.g. duplicate). */
  applied: boolean;
  reason?: string;
}

export interface ApplyEffectsOptions {
  /**
   * Lua's trust/story/result setters call RefreshRelationshipStage, which
   * needs NpcData stage tables (content). The engine injects it here;
   * without it, relation.stage is left as-is.
   */
  refreshStage?: (state: GameState, npcId: string) => void;
}

function ok(type: string, applied = true, reason?: string): EffectResult {
  return { type, handled: true, applied, reason };
}

function unhandled(type: string, reason: string): EffectResult {
  return { type, handled: false, applied: false, reason };
}

function num(value: unknown, fallback: number): number {
  return typeof value === "number" && Number.isFinite(value) ? value : fallback;
}

export function applyEffect(
  state: GameState,
  ledger: MonthLedger | null | undefined,
  effect: RawEffect,
  sourceId?: string,
  options?: ApplyEffectsOptions,
): EffectResult {
  ensureState(state);
  const type = effect.type;
  switch (type) {
    case "STATE_DELTA": {
      const applied = applyStateDelta(
        state,
        ledger,
        sourceId,
        String(effect.target ?? ""),
        num(effect.delta, 0),
      );
      return applied ? ok(type) : unhandled(type, `invalid target: ${String(effect.target)}`);
    }
    case "ABNORMAL_PART": {
      const applied = applyAbnormalPart(state, ledger, sourceId, {
        partId: effect.partId as string | undefined,
        part: effect.part as string | undefined,
        label: effect.label as string | undefined,
        level: typeof effect.level === "number" ? effect.level : undefined,
        duration: typeof effect.duration === "number" ? effect.duration : undefined,
        remainingMonths:
          typeof effect.remainingMonths === "number" ? effect.remainingMonths : undefined,
        sourceEventId: effect.sourceEventId as string | undefined,
      });
      return ok(type, applied, applied ? undefined : "no-op: level <= 0 with no existing anomaly");
    }
    case "ADD_FACT": {
      // Lua indexes ledger.facts unconditionally (crashes without a ledger).
      if (!ledger) return unhandled(type, "missing ledger");
      const fact = String(effect.value ?? "");
      ledger.facts[fact] = (ledger.facts[fact] ?? 0) + num(effect.amount, 1);
      return ok(type);
    }
    case "ADD_TENDENCY": {
      const key = String(effect.key ?? "");
      const current = state.tendencies[key] ?? 0;
      state.tendencies[key] = clamp(current + num(effect.value, 0), -100, 100);
      return ok(type);
    }
    case "ADD_RELATION": {
      // Lua only honours key == "trust" or absent; other keys silently no-op.
      if (effect.key !== undefined && effect.key !== null && effect.key !== "trust") {
        return unhandled(type, `unsupported relation key: ${String(effect.key)}`);
      }
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      relation.trust = clamp(relation.trust + num(effect.value, 0), -100, 100);
      options?.refreshStage?.(state, String(effect.npcId ?? ""));
      return ok(type);
    }
    case "SET_NPC_TRUST": {
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      relation.trust = clamp(num(effect.value, relation.trust), -100, 100);
      options?.refreshStage?.(state, String(effect.npcId ?? ""));
      return ok(type);
    }
    case "ADD_NPC_AFFINITY": {
      const key = effect.key;
      if (key !== "romance" && key !== "friend") {
        return unhandled(type, `invalid affinity key: ${String(key)}`);
      }
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      if (key === "romance" && relation.relationshipResult === "FORMER_LOVER") {
        return ok(type, false, "romance affinity frozen for FORMER_LOVER");
      }
      relation.affinities[key] = clamp(relation.affinities[key] + num(effect.value, 0), 0, 100);
      return ok(type);
    }
    case "ADD_NPC_COUNTER": {
      if (!effect.key) return unhandled(type, "missing counter key");
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      const key = String(effect.key);
      // Lua: delta or 1 — 0 is truthy in Lua, so an explicit 0 stays 0.
      relation.counters[key] = Math.max(0, (relation.counters[key] ?? 0) + num(effect.value, 1));
      return ok(type);
    }
    case "ADD_NPC_FLAG": {
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      // Lua: value ~= false (absent means true).
      relation.flags[String(effect.key ?? "")] = effect.value !== false;
      return ok(type);
    }
    case "SET_NPC_STATE": {
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      relation.currentState = effect.value as string;
      return ok(type);
    }
    case "SET_NPC_STATE_BY_RELATIONSHIP": {
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      const values = (effect.values ?? {}) as Record<string, string>;
      const value =
        (relation.relationshipResult ? values[relation.relationshipResult] : undefined) ??
        (effect.defaultValue as string | undefined);
      if (value === undefined || value === null || (value as unknown) === false) {
        return ok(type, false, "no value for relationship result and no default");
      }
      relation.currentState = value;
      return ok(type);
    }
    case "SET_NPC_STORY_STAGE": {
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      relation.storyStage = Math.max(relation.storyStage ?? 0, num(effect.value, 0));
      options?.refreshStage?.(state, String(effect.npcId ?? ""));
      return ok(type);
    }
    case "SET_NPC_AWARENESS": {
      const stage = effect.value as AwarenessStage;
      if (!(stage in AWARENESS_ORDER)) {
        return unhandled(type, `invalid awareness stage: ${String(effect.value)}`);
      }
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      // Lua SetAwareness only ever raises awareness.
      if (AWARENESS_ORDER[stage] > AWARENESS_ORDER[relation.awarenessStage]) {
        relation.awarenessStage = stage;
      }
      normalizeAwareness(relation);
      if (relation.introCompleted) {
        relation.introducedMonth = relation.introducedMonth ?? state.time.absoluteMonth;
      }
      return ok(type);
    }
    case "SET_NPC_LOCATIONS": {
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      relation.currentLocationIds = Array.isArray(effect.value)
        ? [...(effect.value as string[])]
        : undefined;
      return ok(type);
    }
    case "SET_RELATIONSHIP_RESULT": {
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      // Lua ResolveRelationshipResult: first result wins, later ones no-op.
      if (relation.relationshipResult) {
        return ok(type, false, `relationship result already set: ${relation.relationshipResult}`);
      }
      relation.relationshipResult = effect.value as string;
      options?.refreshStage?.(state, String(effect.npcId ?? ""));
      return ok(type);
    }
    case "QUEUE_NPC_EVENT": {
      if (!effect.npcId || !effect.eventId) {
        return unhandled(type, "missing npcId or eventId");
      }
      const relation = ensureNpcRelation(state, String(effect.npcId));
      const eventId = String(effect.eventId);
      if (relation.completedEvents.includes(eventId)) {
        return ok(type, false, "event already completed");
      }
      if (!relation.pendingEvents.includes(eventId)) relation.pendingEvents.push(eventId);
      return ok(type);
    }
    case "ADD_SHARED_EXPERIENCE": {
      const relation = ensureNpcRelation(state, String(effect.npcId ?? ""));
      const raw = effect.value;
      if (raw === undefined || raw === null) return unhandled(type, "missing experience value");
      const experience =
        typeof raw === "string"
          ? { id: `experience_${relation.sharedExperiences.length + 1}`, text: raw }
          : (raw as { id?: string; type?: string; text?: string; month?: number });
      const id = experience.id ?? `experience_${relation.sharedExperiences.length + 1}`;
      if (relation.sharedExperiences.some((existing) => existing.id === id)) {
        return ok(type, false, `duplicate experience id: ${id}`);
      }
      relation.sharedExperiences.push({
        id,
        type: experience.type ?? "COMMON",
        text: experience.text ?? experience.id ?? "shared experience",
        // Lua defaults month to calendar month (time.month), not absolute.
        month: experience.month ?? state.time.month,
        year: state.time.year,
      });
      return ok(type);
    }
    case "ADD_MONEY": {
      const delta = num(effect.value, 0);
      state.economy.balance = Math.max(0, (state.economy.balance ?? 0) + delta);
      if (delta >= 0) state.economy.totalEarned = (state.economy.totalEarned ?? 0) + delta;
      else state.economy.totalSpent = (state.economy.totalSpent ?? 0) - delta;
      // Lua requires a ledger here; jam records only when one is present.
      ledger?.moneyChanges.push({
        sourceId: sourceId ?? "career_major",
        delta,
        balance: state.economy.balance,
      });
      return ok(type);
    }
    case "SET_NPC_AVAILABILITY": {
      const rel = ensureNpcRelation(state, String(effect.npcId ?? ""));
      rel.temporarilyUnavailable = effect.temporarilyUnavailable === true;
      if (typeof effect.unavailableMonths === "number") {
        rel.unavailableUntilMonth = state.time.absoluteMonth + effect.unavailableMonths;
      }
      return ok(type);
    }
    case "UNLOCK_TRAINING_LOCATION":
    case "DEFER_TRAINING_LOCATION_UNLOCK":
    case "ADD_INJURY_RISK_REDUCTION_CHARGE":
    case "ADD_INJURY_RISK_INCREASE_CHARGE":
    case "ADD_JING_TAI_RECORD":
    case "UNLOCK_BODY_AGENT_READER":
    case "SET_BODY_AGENT_EXPRESSION":
    case "ZHOU_RECORD_SPEND":
    case "ZHOU_CLOSE_ROMANCE":
    case "UNLOCK_ARUO_VENDING": {
      const rec = (state.systemRecords ??= {});
      const list = (key: string) =>
        (rec[key] as unknown[] | undefined) ?? (rec[key] = []);
      if (type === "UNLOCK_TRAINING_LOCATION") list("unlockedTrainingLocations").push(effect.value);
      else if (type === "DEFER_TRAINING_LOCATION_UNLOCK")
        list("deferredTrainingUnlocks").push({ location: effect.value, months: effect.months, atMonth: state.time.absoluteMonth });
      else if (type === "ADD_INJURY_RISK_REDUCTION_CHARGE")
        rec.injuryRiskReductionCharges = num(rec.injuryRiskReductionCharges, 0) + num(effect.value, 1);
      else if (type === "ADD_INJURY_RISK_INCREASE_CHARGE")
        rec.injuryRiskIncreaseCharges = num(rec.injuryRiskIncreaseCharges, 0) + num(effect.value, 1);
      else if (type === "ADD_JING_TAI_RECORD") list("jingTaiRecords").push(effect.value);
      else if (type === "UNLOCK_BODY_AGENT_READER") rec.bodyAgentReaderUnlocked = true;
      else if (type === "SET_BODY_AGENT_EXPRESSION") rec.bodyAgentExpression = effect.value;
      else if (type === "ZHOU_RECORD_SPEND")
        list("zhouSpendRecords").push({ value: effect.value, hasAnnualPackage: effect.hasAnnualPackage === true, atMonth: state.time.absoluteMonth });
      else if (type === "ZHOU_CLOSE_ROMANCE") rec.zhouRomanceClosed = effect.mode ?? true;
      else if (type === "UNLOCK_ARUO_VENDING") {
        rec.aruoVendingUnlocked = true;
        const enhancement = (state.enhancementSystem ??= {});
        enhancement.hiddenVendingUnlocked = true;
        enhancement.mysteryDrugUses = enhancement.mysteryDrugUses ?? 0;
        enhancement.unlockedMonth =
          enhancement.unlockedMonth ?? state.time.absoluteMonth;
      }
      return ok(type);
    }
    case "ADD_CAREER_TAG":
      return addCareerTag(state, effect.value)
        ? ok(type)
        : unhandled(type, "missing tag value");
    case "ADD_LIFE_MAJOR_TAG":
      return addLifeMajorTag(state, effect.value)
        ? ok(type)
        : unhandled(type, "missing tag value");
    case "CHANGE_LIFE_STATUS": {
      const applied = changeLifeStatus(state, effect.dimension, effect.value, {
        breakupReason: effect.breakupReason as string | undefined,
        shouldExitAfterBreakup: effect.shouldExitAfterBreakup === true,
        exitReason: effect.exitReason as string | undefined,
        departureLabel: effect.departureLabel as string | undefined,
      });
      // Lua returns false when already in that status / age-gated: handled.
      return ok(type, applied, applied ? undefined : "status unchanged or age-gated");
    }
    case "QUEUE_LIFE_FOLLOWUP":
      return queueLifeFollowup(state, effect.value)
        ? ok(type)
        : unhandled(type, "missing followup id");
    case "START_CHILD_PLAN": {
      const applied = startChildPlan(state, effect.route, effect.months);
      return ok(type, applied, applied ? undefined : "child plan gate not met");
    }
    case "ADD_CAREER_MODIFIER":
      return addCareerModifier(state, effect.value)
        ? ok(type)
        : unhandled(type, "missing modifier id");
    case "ADJUST_MONTHLY_INCOME":
      adjustMonthlyIncome(state, num(effect.value, 0));
      return ok(type);
    case "CHANGE_CAREER": {
      const applied = changeCareer(state, effect.value);
      return applied
        ? ok(type)
        : unhandled(type, `unknown career target: ${String(effect.value)}`);
    }
    case "ENTER_UNEMPLOYMENT": {
      const applied = enterUnemployment(state);
      return ok(type, applied, applied ? undefined : "already unemployed");
    }
    case "ROLL_UNEMPLOYMENT": {
      const rng = Rng.fromState(state.rngState);
      const chance = num(effect.chancePercent, 50);
      const entered = rng.int(1, 100) <= chance && enterUnemployment(state);
      state.rngState = rng.serialize();
      ledger?.selectedResultText.push(
        entered ? "event.rollUnemployment.entered" : "event.rollUnemployment.kept",
      );
      return ok(type, entered);
    }
    case "SHORTEN_ANOMALY_RECOVERY": {
      for (const anomaly of Object.values(state.activeAnomalies)) {
        anomaly.remainingMonths = Math.max(0, anomaly.remainingMonths - 1);
      }
      return ok(type);
    }
    default:
      return unhandled(type, "unsupported effect type (later-phase system or unknown)");
  }
}

export interface ApplyEffectsResult {
  results: EffectResult[];
  /** Effects that were not handled, in order. Empty means fully applied. */
  unhandled: RawEffect[];
}

/**
 * EffectExecutor.ApplyAll, jam subset. Preserves Lua's stress recovery
 * penalty: positive liveState.energy STATE_DELTA is scaled by 0.6 when
 * stress >= 80, 0.8 when stress >= 60 (rounded half-up), unless the effect
 * sets ignoreStressRecoveryPenalty. Note Lua applies this only in ApplyAll,
 * not in single Apply — same here, so prefer this entry point for choices.
 */
export function applyEffects(
  state: GameState,
  ledger: MonthLedger | null | undefined,
  effects: readonly RawEffect[] | null | undefined,
  sourceId?: string,
  options?: ApplyEffectsOptions,
): ApplyEffectsResult {
  ensureState(state);
  const results: EffectResult[] = [];
  const unhandledEffects: RawEffect[] = [];
  for (const effect of effects ?? []) {
    let adjusted = effect;
    if (
      effect.type === "STATE_DELTA" &&
      effect.target === "liveState.energy" &&
      typeof effect.delta === "number" &&
      effect.delta > 0 &&
      effect.ignoreStressRecoveryPenalty !== true
    ) {
      const stress = state.liveState.stress;
      const factor = stress >= 80 ? 0.6 : stress >= 60 ? 0.8 : 1;
      adjusted = {
        type: effect.type,
        target: effect.target,
        delta: Math.floor(effect.delta * factor + 0.5),
      };
    }
    const result = applyEffect(state, ledger, adjusted, sourceId, options);
    results.push(result);
    if (!result.handled) unhandledEffects.push(effect);
  }
  return { results, unhandled: unhandledEffects };
}
