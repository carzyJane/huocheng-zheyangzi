import { test } from "node:test";
import assert from "node:assert/strict";
import { createNewGame } from "../../domain/index.js";
import { doPlaceAction, placeActionsLeft, PLACE_ACTION_LIMIT } from "../places.js";

function fresh() {
  return createNewGame({
    name: "Test", identityId: "office_worker", wish: "GET_STRONGER",
    commitment: "KEEP_REGULAR", seed: 42,
  });
}

test("places: two actions per month, then blocked; resets next month", () => {
  const s = fresh();
  assert.equal(placeActionsLeft(s), PLACE_ACTION_LIMIT);
  assert.equal(doPlaceAction(s, "gym_train").ok, true);
  assert.equal(doPlaceAction(s, "rest_home").ok, true);
  assert.equal(placeActionsLeft(s), 0);
  const third = doPlaceAction(s, "city_walk");
  assert.equal(third.ok, false);
  assert.equal(third.reason, "noActions");
  s.time.absoluteMonth += 1;
  assert.equal(placeActionsLeft(s), PLACE_ACTION_LIMIT);
});

test("places: effects are real and bounded", () => {
  const s = fresh();
  const e0 = s.liveState.energy, str0 = s.playerStats.strength;
  const r = doPlaceAction(s, "gym_train");
  assert.equal(r.ok, true);
  assert.ok(s.liveState.energy < e0);
  assert.ok(s.playerStats.strength > str0);
  const bal = s.economy.balance;
  doPlaceAction(s, "overtime");
  assert.equal(s.economy.balance, bal + 30);
});

test("places: vending once a month, store permanent, cat once", () => {
  const s = fresh();
  s.economy.balance = 200;
  assert.equal(doPlaceAction(s, "protein_bar").ok, true);
  assert.equal(doPlaceAction(s, "banana").reason, "already");
  assert.equal(doPlaceAction(s, "foam_roller").ok, true);
  assert.equal(doPlaceAction(s, "foam_roller").reason, "owned");
  assert.equal(doPlaceAction(s, "cat").ok, true);
  assert.equal(doPlaceAction(s, "cat").reason, "already");
  // free hotspots do not consume actions
  assert.equal(placeActionsLeft(s), PLACE_ACTION_LIMIT);
});

test("places: hospital treats worst anomaly; npc visit builds trust", () => {
  const s = fresh();
  s.economy.balance = 200;
  s.activeAnomalies.waist = { part: "waist", level: 2, remainingMonths: 3, createdMonth: 1 };
  assert.equal(doPlaceAction(s, "hospital").ok, true);
  assert.equal(s.activeAnomalies.waist.level, 1);
  s.npcRelations.jing_tai = {
    trust: 10, affinities: { romance: 0, friend: 0 }, stage: "FAMILIAR_FACE",
    storyStage: 0, flags: {}, counters: {}, pendingEvents: [], completedEvents: [],
    sharedExperiences: [], interactionCount: 0, introCompleted: true,
    introducedMonth: 1, discovered: true, heardAbout: true, monthsSinceLastSeen: 1,
  } as never;
  const rel = s.npcRelations.jing_tai;
  const t0 = rel.trust;
  assert.equal(doPlaceAction(s, "npc_visit:jing_tai").ok, true);
  assert.equal(rel.trust, t0 + 3);
});

test("places: insufficient money blocks paid places without consuming action", () => {
  const s = fresh();
  s.economy.balance = 5;
  const r = doPlaceAction(s, "massage");
  assert.equal(r.ok, false);
  assert.equal(r.reason, "noMoney");
  assert.equal(placeActionsLeft(s), PLACE_ACTION_LIMIT);
});
