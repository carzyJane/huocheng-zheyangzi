import assert from "node:assert/strict";
import test from "node:test";
import { createNewGame, ensureNpcRelation, type GameState } from "../../domain/index.js";
import {
  resolveTheatre, resolveWindowVariant, theatreMarkerVisible, markTheatreViewed,
  type GymObservationEntry,
} from "../theatre.js";
import { doPlaceAction } from "../places.js";

function newGame(): GameState {
  const s = createNewGame({
    name: "You", identityId: "office_worker", wish: "GET_STRONGER",
    commitment: "KEEP_REGULAR", seed: 7, subtype: "technical_role",
  });
  s.liveState = { ...s.liveState, health: 80, energy: 80, stress: 20 };
  return s;
}
const gym: GymObservationEntry[] = [
  { id: "cat_between_sets", text: "theatre.gym.cat_between_sets", npcIds: [] },
  { id: "kun_suspicious_drink", text: "theatre.gym.kun_suspicious_drink", npcIds: ["kun_kun"] },
];

test("theatre: character variant follows original thresholds", () => {
  const s = newGame();
  assert.equal(resolveTheatre(s).characterVariant, "energetic");
  s.liveState = { ...s.liveState, health: 56, energy: 48, stress: 76 };
  assert.equal(resolveTheatre(s).characterVariant, "tired");
  s.liveState = { ...s.liveState, energy: 10 };
  assert.equal(resolveTheatre(s).characterVariant, "exhausted");
  s.liveState = { ...s.liveState, health: 80, energy: 80, stress: 20 };
  s.activeAnomalies = { knee: { part: "knee", level: 1 } as never };
  assert.equal(resolveTheatre(s).characterVariant, "unwell");
  s.activeAnomalies = { waist: { part: "waist", level: 2 } as never };
  const sick = resolveTheatre(s);
  assert.equal(sick.characterVariant, "sick");
  assert.equal(sick.characterArt, "character-waist-pain");
});

test("theatre: window by calendar month (original mapping)", () => {
  assert.equal(resolveWindowVariant(1), "night");
  assert.equal(resolveWindowVariant(3), "rainy");
  assert.equal(resolveWindowVariant(10), "overcast");
  assert.equal(resolveWindowVariant(5), "sunny");
});

test("theatre: gym observation needs introduced NPCs, deterministic", () => {
  const s = newGame();
  const a = resolveTheatre(s, gym);
  assert.equal(a.gymObservationId, "cat_between_sets");
  const rel = ensureNpcRelation(s, "kun_kun");
  rel.introCompleted = true;
  const b = resolveTheatre(s, gym);
  assert.equal(b.gymObservationId, resolveTheatre(s, gym).gymObservationId);
  assert.ok(b.observationKeys.equipment.startsWith("theatre.gym."));
});

test("theatre: markers hide after viewing this month, cat unmarked", () => {
  const s = newGame();
  assert.equal(theatreMarkerVisible(s, "equipment"), true);
  assert.equal(theatreMarkerVisible(s, "cat"), false);
  markTheatreViewed(s, "equipment");
  assert.equal(theatreMarkerVisible(s, "equipment"), false);
  assert.equal(theatreMarkerVisible(s, "window"), true);
  s.time.absoluteMonth += 1;
  assert.equal(theatreMarkerVisible(s, "equipment"), true);
});

test("theatre: cat petting is stress-5 energy+5 once a month", () => {
  const s = newGame();
  s.liveState = { ...s.liveState, stress: 50, energy: 50 };
  const r = doPlaceAction(s, "cat");
  assert.equal(r.ok, true);
  assert.equal(r.deltas.stress, -5);
  assert.equal(r.deltas.energy, 5);
  assert.equal(doPlaceAction(s, "cat").ok, false);
});
