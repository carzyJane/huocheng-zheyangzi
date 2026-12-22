import assert from "node:assert/strict";
import { describe, test } from "node:test";
import {
  SUPPORTED_CONDITION_TYPES,
  checkAllConditions,
  checkCondition,
  createLedger,
  createNewGame,
  ensureNpcRelation,
  isSupportedConditionType,
} from "../index.js";

function freshState() {
  const state = createNewGame({
    name: "You",
    identityId: "office_worker",
    subtype: "tech",
    wish: "GET_STRONGER",
    commitment: "KEEP_REGULAR",
    seed: 42,
    lifeTags: ["pet:has_pet"],
    lifeBackground: { housing: "rented", hasPartner: false },
  });
  state.time = { absoluteMonth: 13, year: 2, month: 1 };
  state.tendencies.bodyRespect = 12;
  ensureNpcRelation(state, "lin_wen").stage = "TRUSTED";
  return state;
}

describe("conditions (ConditionEvaluator port)", () => {
  test("exports all 10 Lua condition types", () => {
    assert.equal(SUPPORTED_CONDITION_TYPES.length, 10);
    assert.ok(isSupportedConditionType("NPC_STAGE"));
    assert.ok(!isSupportedConditionType("MIN_TRUST"));
  });

  test("IDENTITY_SUBTYPE / IDENTITY_CATEGORY", () => {
    const state = freshState();
    assert.equal(checkCondition({ type: "IDENTITY_SUBTYPE", value: "tech" }, state), true);
    assert.equal(checkCondition({ type: "IDENTITY_SUBTYPE", value: "admin" }, state), false);
    assert.equal(checkCondition({ type: "IDENTITY_CATEGORY", value: "office_worker" }, state), true);
    assert.equal(checkCondition({ type: "IDENTITY_CATEGORY", value: "freelancer" }, state), false);
  });

  test("LIFE_TAG", () => {
    const state = freshState();
    assert.equal(checkCondition({ type: "LIFE_TAG", value: "pet:has_pet" }, state), true);
    assert.equal(checkCondition({ type: "LIFE_TAG", value: "pet:none" }, state), false);
  });

  test("LIFE_BACKGROUND incl. false value and missing key", () => {
    const state = freshState();
    assert.equal(checkCondition({ type: "LIFE_BACKGROUND", key: "housing", value: "rented" }, state), true);
    assert.equal(checkCondition({ type: "LIFE_BACKGROUND", key: "hasPartner", value: false }, state), true);
    assert.equal(checkCondition({ type: "LIFE_BACKGROUND", key: "missing", value: "x" }, state), false);
  });

  test("MONTH_AT_LEAST / MONTH_EQUALS / YEAR_EQUALS", () => {
    const state = freshState();
    assert.equal(checkCondition({ type: "MONTH_AT_LEAST", value: 13 }, state), true);
    assert.equal(checkCondition({ type: "MONTH_AT_LEAST", value: 14 }, state), false);
    assert.equal(checkCondition({ type: "MONTH_EQUALS", value: 1 }, state), true);
    assert.equal(checkCondition({ type: "MONTH_EQUALS", value: 2 }, state), false);
    assert.equal(checkCondition({ type: "YEAR_EQUALS", value: 2 }, state), true);
    assert.equal(checkCondition({ type: "YEAR_EQUALS", value: 1 }, state), false);
  });

  test("FACT reads the month ledger only", () => {
    const state = freshState();
    const ledger = createLedger(state);
    assert.equal(checkCondition({ type: "FACT", value: "RESTED" }, state, ledger), false);
    assert.equal(checkCondition({ type: "FACT", value: "RESTED" }, state, null), false);
    ledger.facts.RESTED = 1;
    assert.equal(checkCondition({ type: "FACT", value: "RESTED" }, state, ledger), true);
    ledger.facts.RESTED = 0;
    assert.equal(checkCondition({ type: "FACT", value: "RESTED" }, state, ledger), false);
  });

  test("NPC_STAGE incl. unknown npc", () => {
    const state = freshState();
    assert.equal(checkCondition({ type: "NPC_STAGE", npcId: "lin_wen", value: "TRUSTED" }, state), true);
    assert.equal(checkCondition({ type: "NPC_STAGE", npcId: "lin_wen", value: "LOVER" }, state), false);
    assert.equal(checkCondition({ type: "NPC_STAGE", npcId: "nobody", value: "TRUSTED" }, state), false);
  });

  test("TENDENCY_AT_LEAST incl. missing key defaults to 0", () => {
    const state = freshState();
    assert.equal(checkCondition({ type: "TENDENCY_AT_LEAST", key: "bodyRespect", value: 12 }, state), true);
    assert.equal(checkCondition({ type: "TENDENCY_AT_LEAST", key: "bodyRespect", value: 13 }, state), false);
    assert.equal(checkCondition({ type: "TENDENCY_AT_LEAST", key: "nope", value: 0 }, state), true);
    assert.equal(checkCondition({ type: "TENDENCY_AT_LEAST", key: "nope", value: 1 }, state), false);
  });

  test("unknown condition type returns true (Lua fallthrough)", () => {
    const state = freshState();
    assert.equal(checkCondition({ type: "SOMETHING_CUT", value: 1 }, state), true);
  });

  test("checkAllConditions: empty/null pass, one failure fails", () => {
    const state = freshState();
    assert.equal(checkAllConditions([], state), true);
    assert.equal(checkAllConditions(null, state), true);
    assert.equal(
      checkAllConditions(
        [
          { type: "IDENTITY_CATEGORY", value: "office_worker" },
          { type: "MONTH_AT_LEAST", value: 99 },
        ],
        state,
      ),
      false,
    );
  });
});
