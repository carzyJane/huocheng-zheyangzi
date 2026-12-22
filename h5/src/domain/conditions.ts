import type { ConditionType, GameState, MonthLedger, RawCondition } from "./types.js";

/**
 * Full port of scripts/core/ConditionEvaluator.lua.
 * Lua actually defines 10 condition types (the inventory said 9).
 *
 * Semantics preserved, including the awkward parts:
 * - Unknown condition types return TRUE (Lua falls through to `return true`).
 *   Content validation should check types against SUPPORTED_CONDITION_TYPES
 *   instead of relying on this; isSupportedConditionType is exported for it.
 * - LIFE_BACKGROUND / NPC_STAGE return a falsy value (nil) when the
 *   container is missing; here that is `false`.
 * - FACT reads the month ledger only; no ledger means false.
 */

export const SUPPORTED_CONDITION_TYPES = [
  "IDENTITY_SUBTYPE",
  "IDENTITY_CATEGORY",
  "LIFE_TAG",
  "LIFE_BACKGROUND",
  "MONTH_AT_LEAST",
  "MONTH_EQUALS",
  "YEAR_EQUALS",
  "FACT",
  "NPC_STAGE",
  "TENDENCY_AT_LEAST",
] as const satisfies readonly ConditionType[];

export function isSupportedConditionType(type: string): type is ConditionType {
  return (SUPPORTED_CONDITION_TYPES as readonly string[]).includes(type);
}

function hasFact(ledger: MonthLedger | null | undefined, fact: string): boolean {
  return !!ledger && (ledger.facts?.[fact] ?? 0) > 0;
}

export function checkCondition(
  condition: RawCondition,
  state: GameState,
  ledger?: MonthLedger | null,
): boolean {
  switch (condition.type) {
    case "IDENTITY_SUBTYPE":
      return state.identity?.subtype === condition.value;
    case "IDENTITY_CATEGORY":
      return state.identity?.category === condition.value;
    case "LIFE_TAG":
      return (state.lifeTags ?? []).includes(condition.value as string);
    case "LIFE_BACKGROUND":
      return (
        !!state.lifeBackground &&
        state.lifeBackground[condition.key as string] === condition.value
      );
    case "MONTH_AT_LEAST":
      return state.time.absoluteMonth >= (condition.value as number);
    case "MONTH_EQUALS":
      return state.time.month === condition.value;
    case "YEAR_EQUALS":
      return state.time.year === condition.value;
    case "FACT":
      return hasFact(ledger, condition.value as string);
    case "NPC_STAGE": {
      const relation = state.npcRelations?.[condition.npcId as string];
      return !!relation && relation.stage === condition.value;
    }
    case "TENDENCY_AT_LEAST":
      return (state.tendencies?.[condition.key as string] ?? 0) >= (condition.value as number);
    default:
      // Lua fallthrough. Deliberately kept; validate content separately.
      return true;
  }
}

export function checkAllConditions(
  conditions: readonly RawCondition[] | null | undefined,
  state: GameState,
  ledger?: MonthLedger | null,
): boolean {
  for (const condition of conditions ?? []) {
    if (!checkCondition(condition, state, ledger)) return false;
  }
  return true;
}
