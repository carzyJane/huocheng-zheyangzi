import assert from "node:assert/strict";
import { describe, test } from "node:test";
import {
  SUPPORTED_EFFECT_TYPES,
  applyEffect,
  applyEffects,
  createLedger,
  createNewGame,
  ensureNpcRelation,
  isSupportedEffectType,
} from "../index.js";
import type { GameState, MonthLedger } from "../index.js";

function fresh(): { state: GameState; ledger: MonthLedger } {
  const state = createNewGame({
    name: "You",
    identityId: "freelancer",
    wish: "FEEL_BETTER",
    commitment: "APPEAR_IN_LIFE",
    seed: 7,
  });
  return { state, ledger: createLedger(state) };
}

describe("effects (EffectExecutor, phase 2 service layer)", () => {
  test("supported list is exported for content validation", () => {
    assert.equal(SUPPORTED_EFFECT_TYPES.length, 40);
    assert.ok(isSupportedEffectType("STATE_DELTA"));
    assert.ok(isSupportedEffectType("UNLOCK_TRAINING_LOCATION")); // full-port phase 1
    assert.ok(isSupportedEffectType("ADD_CAREER_TAG")); // phase 2 major service
    assert.ok(isSupportedEffectType("CHANGE_LIFE_STATUS"));
    assert.ok(!isSupportedEffectType("ADD_ACTIVE_BUFF")); // later phase
  });

  test("STATE_DELTA applies and records a stat change", () => {
    const { state, ledger } = fresh();
    const result = applyEffect(state, ledger, { type: "STATE_DELTA", target: "liveState.stress", delta: 10 }, "evt1");
    assert.deepEqual([result.handled, result.applied], [true, true]);
    assert.equal(state.liveState.stress, 45);
    assert.equal(ledger.statChanges.length, 1);
    assert.equal(ledger.statChanges[0]?.target, "liveState.stress");
  });

  test("STATE_DELTA with invalid target is unhandled, not swallowed", () => {
    const { state, ledger } = fresh();
    const result = applyEffect(state, ledger, { type: "STATE_DELTA", target: "economy.balance", delta: 5 });
    assert.equal(result.handled, false);
    assert.match(result.reason ?? "", /invalid target/);
  });

  test("ABNORMAL_PART creates anomaly, caps health, only rises", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ABNORMAL_PART", partId: "knee", label: "Knee", level: 2, duration: 2 }, "evt");
    assert.equal(state.activeAnomalies.knee?.level, 2);
    assert.equal(state.liveState.maxHealth, 85);
    assert.equal(ledger.bodyConditionChanges[0]?.kind, "NEW_ANOMALY");
    // Lower requested level does not reduce the existing anomaly.
    applyEffect(state, ledger, { type: "ABNORMAL_PART", partId: "knee", level: 1 }, "evt");
    assert.equal(state.activeAnomalies.knee?.level, 2);
    // Jam clamp: Lua level 4 becomes 3.
    applyEffect(state, ledger, { type: "ABNORMAL_PART", partId: "waist", level: 4 }, "evt");
    assert.equal(state.activeAnomalies.waist?.level, 3);
  });

  test("ADD_FACT writes the ledger; missing ledger is unhandled", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ADD_FACT", value: "RESTED" });
    applyEffect(state, ledger, { type: "ADD_FACT", value: "RESTED", amount: 2 });
    assert.equal(ledger.facts.RESTED, 3);
    assert.equal(applyEffect(state, null, { type: "ADD_FACT", value: "X" }).handled, false);
  });

  test("ADD_TENDENCY clamps to -100..100", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ADD_TENDENCY", key: "bodyRespect", value: 200 });
    assert.equal(state.tendencies.bodyRespect, 100);
    applyEffect(state, ledger, { type: "ADD_TENDENCY", key: "newKey", value: -5 });
    assert.equal(state.tendencies.newKey, -5);
  });

  test("ADD_RELATION changes trust with clamp; non-trust key unhandled", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ADD_RELATION", npcId: "bi_yi", value: 30 });
    assert.equal(state.npcRelations.bi_yi?.trust, 30);
    applyEffect(state, ledger, { type: "ADD_RELATION", npcId: "bi_yi", value: 500, key: "trust" });
    assert.equal(state.npcRelations.bi_yi?.trust, 100);
    const bad = applyEffect(state, ledger, { type: "ADD_RELATION", npcId: "bi_yi", value: 1, key: "romance" });
    assert.equal(bad.handled, false);
  });

  test("SET_NPC_TRUST sets absolute value with clamp", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "SET_NPC_TRUST", npcId: "kun_kun", value: -250 });
    assert.equal(state.npcRelations.kun_kun?.trust, -100);
  });

  test("ADD_NPC_AFFINITY romance/friend, invalid key, former-lover freeze", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ADD_NPC_AFFINITY", npcId: "lin_wen", key: "friend", value: 40 });
    assert.equal(state.npcRelations.lin_wen?.affinities.friend, 40);
    assert.equal(
      applyEffect(state, ledger, { type: "ADD_NPC_AFFINITY", npcId: "lin_wen", key: "rival", value: 1 }).handled,
      false,
    );
    ensureNpcRelation(state, "lin_wen").relationshipResult = "FORMER_LOVER";
    const frozen = applyEffect(state, ledger, { type: "ADD_NPC_AFFINITY", npcId: "lin_wen", key: "romance", value: 10 });
    assert.deepEqual([frozen.handled, frozen.applied], [true, false]);
    assert.equal(state.npcRelations.lin_wen?.affinities.romance, 0);
  });

  test("ADD_NPC_COUNTER defaults +1, explicit 0 stays 0, floors at 0", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ADD_NPC_COUNTER", npcId: "jing_tai", key: "rescues" });
    applyEffect(state, ledger, { type: "ADD_NPC_COUNTER", npcId: "jing_tai", key: "rescues", value: 0 });
    assert.equal(state.npcRelations.jing_tai?.counters.rescues, 1);
    applyEffect(state, ledger, { type: "ADD_NPC_COUNTER", npcId: "jing_tai", key: "rescues", value: -5 });
    assert.equal(state.npcRelations.jing_tai?.counters.rescues, 0);
  });

  test("ADD_NPC_FLAG: absent value means true, explicit false clears", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ADD_NPC_FLAG", npcId: "bi_yi", key: "knows_secret" });
    assert.equal(state.npcRelations.bi_yi?.flags.knows_secret, true);
    applyEffect(state, ledger, { type: "ADD_NPC_FLAG", npcId: "bi_yi", key: "knows_secret", value: false });
    assert.equal(state.npcRelations.bi_yi?.flags.knows_secret, false);
  });

  test("SET_NPC_STATE / SET_NPC_STATE_BY_RELATIONSHIP", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "SET_NPC_STATE", npcId: "lin_wen", value: "Resting." });
    assert.equal(state.npcRelations.lin_wen?.currentState, "Resting.");
    const noValue = applyEffect(state, ledger, {
      type: "SET_NPC_STATE_BY_RELATIONSHIP",
      npcId: "lin_wen",
      values: { LOVER: "Close." },
    });
    assert.equal(noValue.applied, false);
    ensureNpcRelation(state, "lin_wen").relationshipResult = "LOVER";
    applyEffect(state, ledger, {
      type: "SET_NPC_STATE_BY_RELATIONSHIP",
      npcId: "lin_wen",
      values: { LOVER: "Close." },
      defaultValue: "Far.",
    });
    assert.equal(state.npcRelations.lin_wen?.currentState, "Close.");
  });

  test("SET_NPC_STORY_STAGE only rises", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "SET_NPC_STORY_STAGE", npcId: "kun_kun", value: 3 });
    applyEffect(state, ledger, { type: "SET_NPC_STORY_STAGE", npcId: "kun_kun", value: 1 });
    assert.equal(state.npcRelations.kun_kun?.storyStage, 3);
  });

  test("SET_NPC_AWARENESS only raises; invalid stage unhandled", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "SET_NPC_AWARENESS", npcId: "bi_yi", value: "INTRODUCED" });
    const relation = state.npcRelations.bi_yi!;
    assert.equal(relation.awarenessStage, "INTRODUCED");
    assert.equal(relation.introCompleted, true);
    assert.equal(relation.introducedMonth, 1);
    applyEffect(state, ledger, { type: "SET_NPC_AWARENESS", npcId: "bi_yi", value: "SEEN" });
    assert.equal(relation.awarenessStage, "INTRODUCED");
    assert.equal(applyEffect(state, ledger, { type: "SET_NPC_AWARENESS", npcId: "bi_yi", value: "BESTIES" }).handled, false);
  });

  test("SET_NPC_LOCATIONS stores a copy", () => {
    const { state, ledger } = fresh();
    const locations = ["gym", "park"];
    applyEffect(state, ledger, { type: "SET_NPC_LOCATIONS", npcId: "lin_wen", value: locations });
    locations.push("cafe");
    assert.deepEqual(state.npcRelations.lin_wen?.currentLocationIds, ["gym", "park"]);
  });

  test("SET_RELATIONSHIP_RESULT: first result wins", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "SET_RELATIONSHIP_RESULT", npcId: "bi_yi", value: "BEST_FRIEND" });
    const second = applyEffect(state, ledger, { type: "SET_RELATIONSHIP_RESULT", npcId: "bi_yi", value: "LOVER" });
    assert.deepEqual([second.handled, second.applied], [true, false]);
    assert.equal(state.npcRelations.bi_yi?.relationshipResult, "BEST_FRIEND");
  });

  test("QUEUE_NPC_EVENT dedups and skips completed", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "QUEUE_NPC_EVENT", npcId: "kun_kun", eventId: "kk_1" });
    applyEffect(state, ledger, { type: "QUEUE_NPC_EVENT", npcId: "kun_kun", eventId: "kk_1" });
    assert.deepEqual(state.npcRelations.kun_kun?.pendingEvents, ["kk_1"]);
    ensureNpcRelation(state, "kun_kun").completedEvents.push("kk_2");
    const skipped = applyEffect(state, ledger, { type: "QUEUE_NPC_EVENT", npcId: "kun_kun", eventId: "kk_2" });
    assert.equal(skipped.applied, false);
    assert.equal(applyEffect(state, ledger, { type: "QUEUE_NPC_EVENT", npcId: "kun_kun" }).handled, false);
  });

  test("ADD_SHARED_EXPERIENCE string/object forms and dedup by id", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ADD_SHARED_EXPERIENCE", npcId: "jing_tai", value: "First rescue" });
    applyEffect(state, ledger, {
      type: "ADD_SHARED_EXPERIENCE",
      npcId: "jing_tai",
      value: { id: "exp_a", type: "STORY", text: "A" },
    });
    const dup = applyEffect(state, ledger, {
      type: "ADD_SHARED_EXPERIENCE",
      npcId: "jing_tai",
      value: { id: "exp_a", text: "A again" },
    });
    assert.equal(dup.applied, false);
    assert.equal(state.npcRelations.jing_tai?.sharedExperiences.length, 2);
    assert.equal(state.npcRelations.jing_tai?.sharedExperiences[0]?.type, "COMMON");
  });

  test("ADD_MONEY: balance floors at 0, earned/spent tracked, ledger recorded", () => {
    const { state, ledger } = fresh();
    assert.equal(state.economy.balance, 80);
    applyEffect(state, ledger, { type: "ADD_MONEY", value: 120 }, "job");
    assert.deepEqual(
      [state.economy.balance, state.economy.totalEarned, state.economy.totalSpent],
      [200, 120, 0],
    );
    applyEffect(state, ledger, { type: "ADD_MONEY", value: -500 }, "fine");
    assert.deepEqual([state.economy.balance, state.economy.totalSpent], [0, 500]);
    assert.equal(ledger.moneyChanges.length, 2);
    assert.equal(ledger.moneyChanges[1]?.balance, 0);
  });

  test("unknown effect type is reported, state untouched", () => {
    const { state, ledger } = fresh();
    const result = applyEffect(state, ledger, { type: "ADD_ACTIVE_BUFF", value: { id: "x" } });
    assert.equal(result.handled, false);
    assert.match(result.reason ?? "", /unsupported/);
  });

  test("applyEffects: stress recovery penalty on positive energy delta", () => {
    const { state, ledger } = fresh();
    state.liveState.stress = 85;
    state.liveState.energy = 50;
    applyEffects(state, ledger, [{ type: "STATE_DELTA", target: "liveState.energy", delta: 10 }], "rest");
    assert.equal(state.liveState.energy, 56); // floor(10 * 0.6 + 0.5) = 6
    state.liveState.stress = 65;
    applyEffects(state, ledger, [{ type: "STATE_DELTA", target: "liveState.energy", delta: 10 }], "rest");
    assert.equal(state.liveState.energy, 64); // floor(10 * 0.8 + 0.5) = 8
    applyEffects(
      state,
      ledger,
      [{ type: "STATE_DELTA", target: "liveState.energy", delta: 10, ignoreStressRecoveryPenalty: true }],
      "rest",
    );
    assert.equal(state.liveState.energy, 74);
  });

  test("applyEffects collects unhandled effects in order", () => {
    const { state, ledger } = fresh();
    const { results, unhandled } = applyEffects(state, ledger, [
      { type: "ADD_FACT", value: "A" },
      { type: "ADD_ACTIVE_BUFF", value: { id: "x" } },
      { type: "ENTER_UNEMPLOYMENT" },
    ]);
    assert.equal(results.length, 3);
    assert.deepEqual(unhandled.map((e) => e.type), ["ADD_ACTIVE_BUFF"]);
    assert.equal(state.employmentStatus, "unemployed");
    assert.equal(ledger.facts.A, 1);
  });

  test("career/life major effects mutate service state", () => {
    const { state, ledger } = fresh();
    applyEffect(state, ledger, { type: "ADD_CAREER_TAG", value: "promoted" });
    applyEffect(state, ledger, { type: "ADD_LIFE_MAJOR_TAG", value: "moved" });
    assert.deepEqual(state.careerMajorProgress?.tags, ["promoted"]);
    assert.deepEqual(state.lifeMajorProgress?.tags, ["moved"]);
    applyEffect(state, ledger, {
      type: "ADD_CAREER_MODIFIER",
      value: { id: "sprint", remainingMonths: 3, incomeMultiplier: 0.5 },
    });
    assert.equal(state.careerMajorProgress?.modifiers[0]?.id, "sprint");
    applyEffect(state, ledger, { type: "ADJUST_MONTHLY_INCOME", value: 15 });
    assert.equal(state.incomeMode, "career_major_fixed");
    assert.ok((state.fixedMonthlyIncome ?? 0) > 0);
    const changed = applyEffect(state, ledger, { type: "CHANGE_CAREER", value: "freelancer" });
    assert.equal(changed.handled, true);
    assert.equal(state.identity.category, "freelancer");
    assert.equal(state.fixedMonthlyIncome, undefined);
    const bad = applyEffect(state, ledger, { type: "CHANGE_CAREER", value: "astronaut" });
    assert.equal(bad.handled, false);
    state.lifeBackground = { relationship: "married", residence: "with_partner", care: "none", pet: "none" };
    const plan = applyEffect(state, ledger, { type: "START_CHILD_PLAN", route: "birth", months: 12 });
    assert.equal(plan.applied, true);
    assert.equal(state.lifeMajorProgress?.familyPlanning?.status, "WAITING");
    applyEffect(state, ledger, { type: "QUEUE_LIFE_FOLLOWUP", value: "MAR-M05_followup" });
    assert.ok(state.lifeMajorProgress?.pendingFollowups["MAR-M05_followup"]);
    applyEffect(state, ledger, { type: "CHANGE_LIFE_STATUS", dimension: "pet", value: "has_pet" });
    assert.equal(state.lifeBackground.pet, "has_pet");
    applyEffect(state, ledger, { type: "CHANGE_LIFE_STATUS", dimension: "relationship", value: "single" });
    assert.equal(state.lifeBackground.relationship, "single");
    assert.equal(state.lifeBackground.residence, "alone");
  });

  test("refreshStage hook fires for trust/story/result setters", () => {
    const { state, ledger } = fresh();
    const calls: string[] = [];
    const options = { refreshStage: (_s: GameState, npcId: string) => calls.push(npcId) };
    applyEffect(state, ledger, { type: "ADD_RELATION", npcId: "a", value: 1 }, undefined, options);
    applyEffect(state, ledger, { type: "SET_NPC_STORY_STAGE", npcId: "b", value: 1 }, undefined, options);
    applyEffect(state, ledger, { type: "SET_RELATIONSHIP_RESULT", npcId: "c", value: "LOVER" }, undefined, options);
    assert.deepEqual(calls, ["a", "b", "c"]);
  });
});
