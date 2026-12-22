import assert from "node:assert/strict";
import { describe, test } from "node:test";
import {
  advanceMonth,
  applyGlobalRules,
  applyStateDelta,
  calculateHealthCap,
  createLedger,
  createNewGame,
  currentAgeYears,
  ensureNpcRelation,
  ensureState,
  highestAnomalyLevel,
  markEventTriggered,
} from "../index.js";
import type { GameState } from "../index.js";

function fresh(): GameState {
  return createNewGame({
    name: "You",
    identityId: "office_worker",
    subtype: "tech",
    wish: "PROVE_CONSISTENCY",
    commitment: "YEAR_PRIORITY",
    seed: 20261222,
  });
}

describe("createNewGame invariants", () => {
  test("identity, wish, annual plan, time", () => {
    const state = fresh();
    assert.equal(state.identity.category, "office_worker");
    assert.equal(state.identity.subtype, "tech");
    assert.equal(state.initialWish, "PROVE_CONSISTENCY");
    assert.deepEqual(state.time, { absoluteMonth: 1, year: 1, month: 1 });
    assert.equal(state.phase, "MONTH_ACTIVE");
    assert.equal(state.annualPlans.length, 1);
    assert.deepEqual(state.annualPlans[0]?.hiddenWeeklyTargetRange, { min: 4, max: 5 });
    assert.equal(state.annualPlans[0]?.startedAtMonth, 1);
  });

  test("Lua starting numbers", () => {
    const state = fresh();
    assert.deepEqual(
      [state.liveState.health, state.liveState.energy, state.liveState.stress, state.liveState.maxHealth],
      [72, 65, 35, 100],
    );
    assert.deepEqual(state.playerStats, {
      weight: 62.4,
      bodyFat: 24.7,
      muscleMass: 23.8,
      strength: 10,
      endurance: 30,
    });
    assert.equal(state.economy.balance, 80);
    assert.equal(state.tendencies.bodyRespect, 5);
    assert.deepEqual(state.npcRelations, {});
    assert.deepEqual(state.activeAnomalies, {});
    assert.equal(state.rngState.seed, 20261222);
    assert.equal(state.rngState.counter, 0);
  });

  test("state is JSON-serializable (save round-trip)", () => {
    const state = fresh();
    ensureNpcRelation(state, "lin_wen").trust = 10;
    const roundTripped = JSON.parse(JSON.stringify(state)) as GameState;
    assert.deepEqual(roundTripped, state);
  });

  test("unknown commitment falls back to KEEP_REGULAR range; explicit range wins", () => {
    const fallback = createNewGame({
      name: "You", identityId: "freelancer", wish: "JUST_TRY", commitment: "???", seed: 1,
    });
    assert.deepEqual(fallback.annualPlans[0]?.hiddenWeeklyTargetRange, { min: 2, max: 2 });
    const explicit = createNewGame({
      name: "You", identityId: "freelancer", wish: "JUST_TRY", commitment: "???", seed: 1,
      weeklyTargetRange: { min: 1, max: 3 },
    });
    assert.deepEqual(explicit.annualPlans[0]?.hiddenWeeklyTargetRange, { min: 1, max: 3 });
  });
});

describe("ensureState", () => {
  test("fills defaults on a partial save and clamps health to cap", () => {
    const partial = {
      playerName: "Old",
      liveState: { health: 99, energy: 10, stress: 90 },
      activeAnomalies: {
        knee: { part: "Knee", level: 3, remainingMonths: 2, createdMonth: 1 },
      },
    } as unknown as GameState;
    const state = ensureState(partial);
    assert.equal(state.liveState.maxHealth, 70);
    assert.equal(state.liveState.health, 70);
    assert.equal(state.playerStats.weight, 62.4);
    assert.equal(state.economy.balance, 80);
    assert.ok(state.rngState);
    assert.equal(state.time.absoluteMonth, 1);
  });

  test("ensureNpcRelation creates defaults and normalizes awareness", () => {
    const state = fresh();
    const relation = ensureNpcRelation(state, "bi_yi");
    assert.equal(relation.trust, 0);
    assert.equal(relation.stage, "FAMILIAR_FACE");
    assert.deepEqual(relation.affinities, { romance: 0, friend: 0 });
    assert.equal(relation.awarenessStage, "UNKNOWN");
    relation.trust = 500;
    ensureNpcRelation(state, "bi_yi");
    assert.equal(relation.trust, 100);
  });
});

describe("applyStateDelta (UnifiedState.ApplyDelta)", () => {
  test("clamps liveState to 0..100 and health to maxHealth", () => {
    const state = fresh();
    const ledger = createLedger(state);
    applyStateDelta(state, ledger, "evt", "liveState.energy", 500);
    assert.equal(state.liveState.energy, 100);
    applyStateDelta(state, ledger, "evt", "liveState.energy", -500);
    assert.equal(state.liveState.energy, 0);
  });

  test("health gain damping by current health (non-medical, non-career)", () => {
    const state = fresh();
    const ledger = createLedger(state);
    state.liveState.health = 72; // >= 70 -> factor 0.5
    applyStateDelta(state, ledger, "body_event", "liveState.health", 10);
    assert.equal(state.liveState.health, 77);
    state.liveState.health = 96; // >= 95 -> factor 0
    applyStateDelta(state, ledger, "body_event", "liveState.health", 10);
    assert.equal(state.liveState.health, 96);
    // Career source bypasses damping.
    applyStateDelta(state, ledger, "OFF-N01", "liveState.health", 2);
    assert.equal(state.liveState.health, 98);
    // Hospital source bypasses damping.
    state.liveState.health = 90;
    applyStateDelta(state, ledger, "hospital_check", "liveState.health", 10);
    assert.equal(state.liveState.health, 100);
  });

  test("playerStats clamps and 1-decimal rounding", () => {
    const state = fresh();
    const ledger = createLedger(state);
    applyStateDelta(state, ledger, "train", "playerStats.weight", -100);
    assert.equal(state.playerStats.weight, 35);
    applyStateDelta(state, ledger, "train", "playerStats.bodyFat", 100);
    assert.equal(state.playerStats.bodyFat, 50);
    applyStateDelta(state, ledger, "train", "playerStats.muscleMass", 0.26);
    assert.equal(state.playerStats.muscleMass, 24.1);
    applyStateDelta(state, ledger, "train", "playerStats.strength", 5);
    assert.equal(state.playerStats.strength, 15);
  });

  test("unknown target returns false", () => {
    const state = fresh();
    assert.equal(applyStateDelta(state, null, "evt", "liveState.mood", 1), false);
    assert.equal(applyStateDelta(state, null, "evt", "nonsense", 1), false);
  });
});

describe("health cap and anomalies", () => {
  test("cap by highest level minus extra-part penalty", () => {
    const state = fresh();
    assert.equal(calculateHealthCap(state).effective, 100);
    state.activeAnomalies.knee = { part: "Knee", level: 1, remainingMonths: 1, createdMonth: 1 };
    assert.equal(calculateHealthCap(state).effective, 95);
    state.activeAnomalies.waist = { part: "Waist", level: 2, remainingMonths: 2, createdMonth: 1 };
    assert.equal(calculateHealthCap(state).effective, 80); // 85 - 5
    assert.equal(highestAnomalyLevel(state), 2);
  });
});

describe("applyGlobalRules (high_consumption chain)", () => {
  test("no tag means no changes", () => {
    const state = fresh();
    state.liveState.stress = 90;
    applyGlobalRules(state, createLedger(state), "evt", ["other"]);
    assert.equal(state.liveState.energy, 65);
  });

  test("stress drains energy; low energy hurts health and worsens anomalies", () => {
    const state = fresh();
    const ledger = createLedger(state);
    state.liveState.stress = 85;
    state.liveState.energy = 22;
    state.liveState.health = 55;
    state.activeAnomalies.knee = { part: "Knee", level: 1, remainingMonths: 1, createdMonth: 1 };
    applyGlobalRules(state, ledger, "evt", ["high_consumption"]);
    // stress >= 80: energy -5 -> 17; energy < 20: health -4 -> 51, anomaly 1->2;
    // health < 60: energy -3 -> 14.
    assert.equal(state.liveState.energy, 14);
    assert.equal(state.liveState.health, 51);
    assert.equal(state.activeAnomalies.knee?.level, 2);
    assert.equal(state.liveState.maxHealth, 85);
  });
});

describe("time and bookkeeping", () => {
  test("advanceMonth wraps the calendar year", () => {
    const state = fresh();
    state.time = { absoluteMonth: 12, year: 1, month: 12 };
    advanceMonth(state);
    assert.deepEqual(state.time, { absoluteMonth: 13, year: 2, month: 1 });
    assert.equal(state.phase, "MONTH_ACTIVE");
  });

  test("markEventTriggered tracks count and months", () => {
    const state = fresh();
    markEventTriggered(state, "evt_a", "rest");
    advanceMonth(state);
    markEventTriggered(state, "evt_a", "push");
    assert.deepEqual(state.triggeredEvents.evt_a, {
      count: 2,
      firstMonth: 1,
      lastMonth: 2,
      lastChoiceId: "push",
    });
  });

  test("currentAgeYears is optional (Lua removed age)", () => {
    const state = fresh();
    assert.equal(currentAgeYears(state), undefined);
    const aged = createNewGame({
      name: "You", identityId: "freelancer", wish: "JUST_TRY",
      commitment: "KEEP_REGULAR", seed: 1, startAge: 28,
    });
    aged.time.absoluteMonth = 25;
    assert.equal(currentAgeYears(aged), 30);
  });
});
