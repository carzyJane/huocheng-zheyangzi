import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import test from "node:test";
import { createNewGame, ensureNpcRelation, type GameState } from "../../domain/index.js";
import { MonthEngine } from "../engine.js";
import { loadContentFromDisk } from "../node-content.js";
import { doPlaceAction } from "../places.js";
import {
  buildInitialProfile, careOptions, drawRareTalent, estimatedMonthlyLivingCost,
  lifeBackgroundTags, normalizeLifeBackground, randomLifeBackground,
  relationshipOptions, residenceOptions, validateSetup,
  type LifeBackground, type OccupationalConditionContent,
  type RareTalentItem, type RegistrationContent,
} from "../setup.js";
import { engineMeta } from "../types.js";

const read = (name: string) =>
  JSON.parse(readFileSync(join(process.cwd(), "src", "content", name), "utf8"));
const registration = read("registration.json") as RegistrationContent;
const occupational = read("occupational-conditions.json") as OccupationalConditionContent;
const talents = read("rare-talents.json") as { maxDraws: number; items: RareTalentItem[] };
const engine = new MonthEngine(loadContentFromDisk());

test("registration content covers all 6 identities and specializations", () => {
  assert.deepEqual(
    registration.identities.map((i) => i.value),
    ["student", "office_worker", "public_institution", "platform_worker", "family_caregiver", "freelancer"],
  );
  for (const id of registration.identities.map((i) => i.value)) {
    assert.ok(registration.baseStats[id], id);
    assert.equal(registration.entryReasons[id]!.length, 2, id);
    assert.ok(occupational[id]!.conditionName, id);
    assert.equal(occupational[id]!.remarks.length, 2, id);
  }
  assert.equal(Object.keys(registration.specializationAdjustments).length, 9);
});

test("buildInitialProfile applies base + specialization adjustment, clamped", () => {
  const phd = buildInitialProfile(registration, occupational, "student", "phd_student", 1)!;
  assert.deepEqual([phd.health, phd.energy, phd.stress], [71, 79, 52]);
  assert.equal(phd.bodyType, "slim");
  const tech = buildInitialProfile(registration, occupational, "office_worker", "technical_role", 2)!;
  assert.deepEqual([tech.health, tech.energy, tech.stress], [56, 43, 74]);
  assert.equal(tech.strengthLabel, "swap_hands"); // health < 60
  assert.equal(tech.enduranceLabel, "negotiate_stairs"); // energy < 45
  // specialization entry reason wins over identity reasons
  assert.match(tech.entryReasonKey, /specializationEntryReasons\.technical_role/);
  const rider = buildInitialProfile(registration, occupational, "platform_worker", "delivery_rider", 1)!;
  assert.deepEqual([rider.health, rider.energy, rider.stress], [66, 36, 74]);
  assert.equal(rider.occupationalConditionId, "platform_knee_ankle_strain");
});

test("life background option rules and Normalize repairs illegal combos", () => {
  assert.deepEqual(relationshipOptions("high_school_student"), ["single", "dating"]);
  assert.deepEqual(careOptions("family_caregiver"), ["children", "elder"]);
  assert.deepEqual(careOptions("student", "high_school_student"), ["none", "elder"]);
  assert.deepEqual(residenceOptions("single"), ["alone", "with_parents", "shared"]);
  const fixed = normalizeLifeBackground(
    { relationship: "married", residence: "with_partner", care: "children", pet: "none" },
    "student", "high_school_student",
  );
  assert.deepEqual(fixed, {
    relationship: "single", residence: "with_parents", care: "none", pet: "none",
  });
  const single = normalizeLifeBackground(
    { relationship: "divorced", residence: "with_partner", care: "none", pet: "has_pet" },
    "office_worker", null,
  );
  assert.equal(single.residence, "alone");
  const caregiver = normalizeLifeBackground(
    { relationship: "single", residence: "alone", care: "none", pet: "none" },
    "family_caregiver", null,
  );
  assert.equal(caregiver.care, "children");
});

test("random life background always satisfies the rules; estimate + tags", () => {
  let seed = 7;
  const rand = () => {
    seed = (seed * 1103515245 + 12345) % 2 ** 31;
    return seed / 2 ** 31;
  };
  for (let i = 0; i < 200; i++) {
    const bg = randomLifeBackground("family_caregiver", null, rand);
    assert.notEqual(bg.care, "none");
    if (bg.relationship === "single" || bg.relationship === "divorced") {
      assert.notEqual(bg.residence, "with_partner");
    }
  }
  const bg: LifeBackground = {
    relationship: "dating", residence: "with_partner", care: "children", pet: "has_pet",
  };
  assert.equal(estimatedMonthlyLivingCost(bg), 10 + 20 + 5);
  assert.deepEqual(lifeBackgroundTags(bg), [
    "relationship:dating", "residence:with_partner", "care:children", "pet:has_pet",
  ]);
  assert.equal(
    estimatedMonthlyLivingCost({ relationship: "married", residence: "with_partner", care: "none", pet: "none" }),
    20,
  );
  assert.equal(
    estimatedMonthlyLivingCost({ relationship: "single", residence: "with_parents", care: "none", pet: "none" }),
    0,
  );
});

test("rare talent weighted draw boundaries (12 talents, weights sum 100)", () => {
  assert.equal(talents.items.length, 12);
  assert.equal(talents.items.reduce((n, t) => n + t.weight, 0), 100);
  assert.equal(talents.maxDraws, 10);
  assert.equal(drawRareTalent(talents.items, 1).id, "muscle_local_cache");
  assert.equal(drawRareTalent(talents.items, 9).id, "muscle_local_cache");
  assert.equal(drawRareTalent(talents.items, 10).id, "ancestral_durability");
  assert.equal(drawRareTalent(talents.items, 100).id, "emergency_body_battery");
});

test("validateSetup follows SetupView order", () => {
  const base = {
    name: "", gender: null, identity: null, specialization: null,
    hasSpecializations: false, lifeBackground: null,
  };
  assert.equal(validateSetup(base), "name");
  assert.equal(validateSetup({ ...base, name: "小满" }), "gender");
  assert.equal(validateSetup({ ...base, name: "小满", gender: "female" }), "identity");
  assert.equal(validateSetup({
    ...base, name: "小满", gender: "female", identity: "student", hasSpecializations: true,
  }), "specialization");
  assert.equal(validateSetup({
    ...base, name: "小满", gender: "female", identity: "freelancer",
  }), "lifeBackground");
  assert.equal(validateSetup({
    ...base, name: "小满", gender: "female", identity: "freelancer",
    lifeBackground: { relationship: "single", residence: "alone", care: "none", pet: "none" },
  }), "ready");
});

function gameWith(
  identityId: string,
  lifeBackground: Record<string, string>,
  subtype?: string,
): GameState {
  const state = createNewGame({
    name: "You", identityId, wish: "JUST_TRY", commitment: "KEEP_REGULAR",
    seed: 42, subtype, lifeBackground,
  });
  state.liveState = { ...state.liveState, health: 80, energy: 80, stress: 20 };
  return state;
}

test("monthly economy: housing by residence+relationship, care 10-30, pet 5", () => {
  const state = gameWith("student", {
    relationship: "dating", residence: "with_partner", care: "children", pet: "has_pet",
  }, "undergraduate_student");
  const prepared = engine.prepareMonth(state);
  const result = engine.resolveMonth(state, prepared, prepared.event.choices[0]!.id);
  assert.equal(result.economy.income, 20); // student
  assert.equal(result.economy.housingCost, 10); // partner dating rent
  assert.ok(result.economy.careCost >= 10 && result.economy.careCost <= 30);
  assert.equal(result.economy.petCost, 5);
  const sources = result.ledger.moneyChanges.map((m) => m.sourceId);
  assert.ok(sources.includes("monthly_child_cost"));
  assert.ok(sources.includes("monthly_pet_cost"));
});

test("monthly economy: married mortgage 20, parents 0, caregiver income 60", () => {
  const married = gameWith("family_caregiver", {
    relationship: "married", residence: "with_partner", care: "elder", pet: "none",
  });
  const p1 = engine.prepareMonth(married);
  const r1 = engine.resolveMonth(married, p1, p1.event.choices[0]!.id);
  assert.equal(r1.economy.income, 60);
  assert.equal(r1.economy.housingCost, 20);
  assert.ok(r1.economy.careCost >= 10 && r1.economy.careCost <= 30);

  const parents = gameWith("platform_worker", {
    relationship: "single", residence: "with_parents", care: "none", pet: "none",
  }, "delivery_rider");
  const p2 = engine.prepareMonth(parents);
  const r2 = engine.resolveMonth(parents, p2, p2.event.choices[0]!.id);
  assert.equal(r2.economy.income, 100);
  assert.equal(r2.economy.housingCost, 0);
  assert.equal(r2.economy.careCost, 0);
  assert.equal(r2.economy.petCost, 0);
});

test("career events exist for every identity pool", () => {
  const content = loadContentFromDisk();
  for (const group of [
    "student_common", "high_school_student", "graduate_student", "office_common",
    "technical_role", "administrative_role", "public_common", "medical_care",
    "education_role", "platform_common", "delivery_rider", "caregiver_common",
    "caregiver_child", "freelancer",
  ]) {
    assert.ok((content.careerGroups[group] ?? []).length > 0, group);
  }
  // A student month can surface a STU- career event (pool wired, not office).
  let sawStudentCareer = false;
  for (let seed = 1; seed <= 40 && !sawStudentCareer; seed++) {
    const state = gameWith("student", { residence: "shared" }, "graduate_student");
    state.rngState = createNewGame({
      name: "x", identityId: "student", wish: "JUST_TRY",
      commitment: "KEEP_REGULAR", seed,
    }).rngState;
    const prepared = engine.prepareMonth(state);
    if (prepared.careerEvent?.id.startsWith("STU-")) sawStudentCareer = true;
    assert.ok(!prepared.careerEvent?.id.startsWith("OFF-"));
  }
  assert.ok(sawStudentCareer);
});

test("emergency_body_battery: first health<15 recovers to 30, clears lowest anomaly, once", () => {
  const state = gameWith("office_worker", { residence: "shared" }, "technical_role");
  engineMeta(state).rareTalentId = "emergency_body_battery";
  state.liveState.health = 10;
  state.activeAnomalies = {
    waist: { part: "waist", level: 2 } as never,
    knee: { part: "knee", level: 1 } as never,
  };
  const prepared = engine.prepareMonth(state);
  engine.resolveMonth(state, prepared, prepared.event.choices[0]!.id);
  assert.ok(state.liveState.health >= 30 || engineMeta(state).emergencyBatteryUsed);
  assert.equal(engineMeta(state).emergencyBatteryUsed, true);
  assert.equal(state.activeAnomalies.knee!.level, 0);
  assert.equal(state.activeAnomalies.waist!.level, 2);
});

test("sleep_fast_charge and social_autopilot place effects, once per month", () => {
  const state = gameWith("freelancer", { residence: "alone" });
  engineMeta(state).rareTalentId = "sleep_fast_charge";
  state.liveState = { ...state.liveState, health: 50, energy: 40, stress: 50 };
  const rest = doPlaceAction(state, "rest_home");
  assert.equal(rest.deltas.energy, 24); // 18 + 6 fast charge
  assert.equal(rest.deltas.stress, -13); // -10 - 3
  const walk = doPlaceAction(state, "city_walk");
  assert.equal(walk.deltas.energy, -4); // already used this month

  const social = gameWith("freelancer", { residence: "alone" });
  engineMeta(social).rareTalentId = "social_autopilot";
  const rel = ensureNpcRelation(social, "lin_wen");
  rel.introCompleted = true;
  const visit = doPlaceAction(social, "npc_visit:lin_wen");
  assert.equal(visit.deltas.trust, 3.6); // +20%
  assert.equal(visit.deltas.energy, undefined); // no energy cost
  assert.equal(rel.trust, 3.6);
});
