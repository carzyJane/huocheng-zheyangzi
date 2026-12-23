import assert from "node:assert/strict";
import test from "node:test";
import {
  Rng,
  createNewGame,
  ensureNpcRelation,
  type GameState,
} from "../../domain/index.js";
import { blockedByOutsideParticipant, npcConditionsMet } from "../conditions.js";
import {
  resolveCareerMajor,
  schedulerMarkResolved,
  selectCareerMajorCandidate,
  selectLifeMajorCandidate,
} from "../scheduler.js";
import { MonthEngine } from "../engine.js";
import { loadContentFromDisk } from "../node-content.js";
import { JAM_NPC_IDS } from "../types.js";

const content = loadContentFromDisk();
const engine = new MonthEngine(content);

function newGame(seed = 42, identityId = "office_worker"): GameState {
  const state = createNewGame({
    name: "You",
    identityId,
    wish: "GET_STRONGER",
    commitment: "KEEP_REGULAR",
    seed,
    subtype: identityId === "office_worker" ? "technical_role" : undefined,
  });
  // registration.json baseStats
  if (identityId === "office_worker") {
    state.liveState = { ...state.liveState, health: 56, energy: 48, stress: 68 };
  } else {
    state.liveState = { ...state.liveState, health: 62, energy: 66, stress: 54 };
  }
  state.lifeBackground = { residence: "shared" };
  return state;
}

function introduce(state: GameState, npcId: string, month = 1): void {
  const relation = ensureNpcRelation(state, npcId);
  relation.introCompleted = true;
  relation.introducedMonth = month;
  relation.awarenessStage = "INTRODUCED";
}

test("content normalization repairs extraction quirks", () => {
  const combo = content.eventsById.get("health_zero_warning")!;
  const stop = combo.choices.find((c) => c.id === "health_zero_stop")!;
  const keep = combo.choices.find((c) => c.id === "health_zero_keep_training")!;
  assert.equal(stop.gameOver, false); // flipped false repaired
  assert.equal(keep.gameOver, true);
  assert.deepEqual(keep.effects, []); // {} -> []
  const jingIntro = content.eventsById.get("jing_tai_intro_missing_button")!;
  assert.equal(
    (jingIntro.conditions as Record<string, unknown>).introCompleted,
    false,
  );
  assert.equal(jingIntro.choices[0]!.deferEventCompletion, false);
  const card = content.eventsById.get("jing_tai_lost_first_aid_card")!;
  assert.deepEqual(card.npcIds, []);
  assert.deepEqual(card.locationIds, []);
  const body = content.bodyEvents[0]!;
  for (const choice of body.choices) {
    assert.equal(
      choice.highConsumption,
      (choice.tags ?? []).includes("high_consumption"),
    );
  }
  assert.equal(content.eventsById.get("linwen_intro")!.earliestMonth, 60); // original year-5 unlock
  assert.equal(content.npcs.jing_tai!.homeLocations.length, 0);
});

test("npc conditions: core gates", () => {
  const state = newGame();
  introduce(state, "bi_yi", 1);
  state.time.absoluteMonth = 3;
  const story = content.eventsById.get("biyi_negative_training_days")!;
  assert.equal(npcConditionsMet(state, content, story), false); // needs biyi_intro
  ensureNpcRelation(state, "bi_yi").completedEvents.push("biyi_intro");
  assert.equal(npcConditionsMet(state, content, story), true);
  // minTrust
  const deep = content.eventsById.get("biyi_spreadsheet_cannot_heal")!;
  ensureNpcRelation(state, "bi_yi").completedEvents.push("biyi_route_not_decree");
  state.time.absoluteMonth = 12;
  assert.equal(npcConditionsMet(state, content, deep), false);
  ensureNpcRelation(state, "bi_yi").trust = 40;
  assert.equal(npcConditionsMet(state, content, deep), true);
  // excludedEvents + healthAtMost
  const linwen = content.eventsById.get("linwen_no_answer_health")!;
  introduce(state, "lin_wen", 1);
  const lw = ensureNpcRelation(state, "lin_wen");
  lw.completedEvents.push("linwen_breakfast");
  lw.relationshipResult = "BEST_FRIEND";
  state.liveState.health = 40;
  assert.equal(npcConditionsMet(state, content, linwen), true);
  state.liveState.health = 60;
  assert.equal(npcConditionsMet(state, content, linwen), false);
  state.liveState.health = 40;
  lw.completedEvents.push("linwen_no_answer_injury");
  assert.equal(npcConditionsMet(state, content, linwen), false);
  // anomalyLevelAtLeast
  const injury = content.eventsById.get("linwen_no_answer_injury")!;
  lw.completedEvents = lw.completedEvents.filter((id) => id !== "linwen_no_answer_injury");
  assert.equal(npcConditionsMet(state, content, injury), false);
  state.activeAnomalies.waist = {
    part: "waist",
    level: 3,
    remainingMonths: 2,
    createdMonth: 3,
  };
  assert.equal(npcConditionsMet(state, content, injury), true);
});

test("npc conditions: cut-reference degradation", () => {
  const state = newGame();
  // Cross event participants are all in the full cast now; the gate is
  // the real introduced/available/global conditions.
  const cross = content.eventsById.get("jing_cross_ed_fairy")!;
  assert.equal(blockedByOutsideParticipant(cross), false);
  assert.equal(npcConditionsMet(state, content, cross), false);
  // kunkun intro: Levi is his introducer (now in the cast, so the gate
  // is real again); not met until Levi is introduced.
  const kunIntro = content.eventsById.get("kunkun_intro")!;
  assert.equal(npcConditionsMet(state, content, kunIntro), false);
  introduce(state, "levi", 1);
  assert.equal(npcConditionsMet(state, content, kunIntro), true);
  // jing_tai intro: gated on Hao Tiantian's reveal/departure globals
  // (full cast: no longer cut-global month-0 degradation).
  const jingIntro = content.eventsById.get("jing_tai_intro_missing_button")!;
  state.time.absoluteMonth = 2;
  assert.equal(npcConditionsMet(state, content, jingIntro), false);
  state.triggeredEvents.hao_jing_tai_reveal = { count: 1, firstMonth: 0, lastMonth: 0 };
  state.triggeredEvents.hao_departure = { count: 1, firstMonth: 0, lastMonth: 0 };
  assert.equal(npcConditionsMet(state, content, jingIntro), true);
  // requiredTrainingLocationCondition passes (bi_yi chain stays alive).
  introduce(state, "bi_yi", 1);
  ensureNpcRelation(state, "bi_yi").completedEvents.push("biyi_gym_completed");
  const climbing = content.eventsById.get("biyi_unlock_climbing")!;
  assert.equal(npcConditionsMet(state, content, climbing), true);
  // requiredBodyAgentReader needs the unlock flag.
  introduce(state, "jing_tai", 1);
  const jt = ensureNpcRelation(state, "jing_tai");
  jt.trust = 20;
  jt.interactionCount = 5;
  jt.completedEvents.push("jing_tai_body_agent_meeting");
  state.triggeredEvents.jing_tai_body_agent_meeting = {
    count: 1,
    firstMonth: 4,
    lastMonth: 4,
  };
  state.time.absoluteMonth = 6; // minMonthsSinceGlobalEvent: meeting + 1
  const echo = content.eventsById.get("jing_tai_body_agent_echo")!;
  assert.equal(npcConditionsMet(state, content, echo), false);
  jt.flags.body_agent_reader = true;
  assert.equal(npcConditionsMet(state, content, echo), true);
  // requiredNpcRelationshipResults on cut NPC fails.
  const hao = content.eventsById.get("jing_tai_knows_hao_lover")!;
  assert.equal(npcConditionsMet(state, content, hao), false);
});

test("prepare/resolve a month deterministically", () => {
  const run = (): string => {
    const state = newGame(7);
    const prepared = engine.prepareMonth(state);
    const result = engine.resolveMonth(state, prepared, prepared.event.choices[0]!.id);
    return `${prepared.event.id}/${result.choiceId}/${state.liveState.health}/${state.economy.balance}`;
  };
  assert.equal(run(), run());
  const state = newGame(7);
  const prepared = engine.prepareMonth(state);
  assert.ok(prepared.event.choices.length > 0);
  assert.ok(prepared.plannedSessions >= 8);
  assert.throws(() => engine.resolveMonth(state, prepared, "nope"));
});

test("jing_tai rescue intercepts health-zero game over once", () => {
  const state = newGame(11);
  introduce(state, "jing_tai", 1);
  state.time.absoluteMonth = 5;
  state.liveState.health = 0;
  const prepared = engine.prepareMonth(state);
  assert.equal(prepared.event.id, "health_zero_warning");
  assert.equal(prepared.eventSource, "body_combo");
  const result = engine.resolveMonth(state, prepared, "health_zero_keep_training");
  assert.equal(result.rescued, true);
  assert.equal(result.ending, undefined);
  assert.equal(state.liveState.health, 12);
  assert.equal(state.liveState.energy, 3);
  assert.equal(state.liveState.stress, 90);
  assert.equal(result.training.actualVisits, 0);
  assert.ok(ensureNpcRelation(state, "jing_tai").trust >= 45);
  // Second time: rescue spent -> real game over.
  engine.nextMonth(state);
  state.liveState.health = 0;
  const prepared2 = engine.prepareMonth(state);
  const result2 = engine.resolveMonth(state, prepared2, "health_zero_keep_training");
  assert.equal(result2.rescued, false);
  assert.equal(result2.ending?.kind, "GAME_OVER");
  assert.equal(result2.ending?.reason, "health_zero_continue_training");
  assert.equal(state.phase, "GAME_OVER");
});

test("no rescue before jing_tai introduction; rest choice recovers", () => {
  const state = newGame(13);
  state.time.absoluteMonth = 3;
  state.liveState.energy = 0;
  const prepared = engine.prepareMonth(state);
  assert.equal(prepared.event.id, "energy_zero_warning");
  const result = engine.resolveMonth(state, prepared, "energy_zero_rest");
  assert.equal(result.ending, undefined);
  assert.ok(state.liveState.energy > 0);
});

test("waist level 3 forces training-block event", () => {
  const state = newGame(17);
  state.time.absoluteMonth = 4;
  state.liveState = { ...state.liveState, health: 70, energy: 60, stress: 40 };
  state.activeAnomalies.waist = {
    part: "waist",
    level: 3,
    remainingMonths: 2,
    createdMonth: 3,
  };
  const prepared = engine.prepareMonth(state);
  assert.equal(prepared.event.id, "waist_level_3_training_block");
  const result = engine.resolveMonth(state, prepared, prepared.event.choices[0]!.id);
  assert.equal(result.training.actualVisits, 0);
  assert.equal(result.training.blocked, true);
});

test("random playthroughs stay in bounds over 120 months, no month cap", () => {
  for (let seed = 1; seed <= 20; seed++) {
    const state = newGame(seed * 101, seed % 2 ? "office_worker" : "freelancer");
    const picker = new Rng(seed * 7919);
    let ending;
    for (let month = 1; month <= 120 && !ending; month++) {
      const prepared = engine.prepareMonth(state);
      const choice = picker.pick(prepared.event.choices);
      const result = engine.resolveMonth(state, prepared, choice.id);
      const live = state.liveState;
      assert.ok(live.health >= 0 && live.health <= 100, `health ${live.health}`);
      assert.ok(live.energy >= 0 && live.energy <= 100, `energy ${live.energy}`);
      assert.ok(live.stress >= 0 && live.stress <= 100, `stress ${live.stress}`);
      assert.ok(Number.isFinite(state.economy.balance) && state.economy.balance >= 0);
      for (const npcId of Object.keys(state.npcRelations)) {
        assert.ok(
          JAM_NPC_IDS.includes(npcId as (typeof JAM_NPC_IDS)[number]),
          `unknown NPC relation created: ${npcId}`,
        );
        const trust = state.npcRelations[npcId]!.trust;
        assert.ok(trust >= -100 && trust <= 100);
      }
      ending = result.ending;
      if (!ending) engine.nextMonth(state);
    }
    // No 24-month cap: a run ends only at GameOver, or is still alive
    // at month 120 with the annual plan for year 11 registered.
    if (ending) assert.equal(ending.kind, "GAME_OVER");
    else assert.ok(state.annualPlans.some((p) => p.year === 11));
  }
});

test("relationRecord feedback carries its {value} interpolation", () => {
  // Every relationRecord template line must have a matching ADD_RELATION
  // effect to fill {value}; resolved lines must be param objects, never
  // bare template keys (regression: "Jing Tai record {value}").
  let templates = 0;
  for (const event of content.eventsById.values()) {
    for (const choice of event.choices) {
      const lines = Array.isArray(choice.resultText) ? choice.resultText : [];
      for (const line of lines) {
        const m = String(line).match(/^event\.relationRecord\.(.+)$/);
        if (!m) continue;
        templates++;
        const effects = Array.isArray(choice.effects) ? choice.effects : [];
        assert.ok(
          effects.some((e) => e.type === "ADD_RELATION" && e.npcId === m[1]),
          `${event.id}/${choice.id} relationRecord without ADD_RELATION`,
        );
      }
    }
  }
  assert.ok(templates > 100, `expected many templates, got ${templates}`);
  for (let seed = 1; seed <= 10; seed++) {
    const state = newGame(seed * 31);
    for (let month = 1; month <= 24; month++) {
      const prepared = engine.prepareMonth(state);
      const result = engine.resolveMonth(state, prepared, prepared.event.choices[0]!.id);
      for (const line of result.resultText) {
        if (typeof line === "string") {
          assert.ok(!line.startsWith("event.relationRecord."),
            `bare relationRecord key leaked: ${line}`);
        } else {
          assert.match(String(line.params.value), /^[+-]?\d+$/);
        }
      }
      if (result.ending) break;
      engine.nextMonth(state);
    }
  }
});

test("career/life major candidates: tenure gate, pity, cooldown, competition", () => {
  const state = newGame(23);
  state.lifeBackground = { relationship: "single", residence: "shared", care: "none", pet: "none" };
  const rng = new Rng(99);
  // Month 1: no tenure/status months yet, so no major candidate.
  assert.equal(selectCareerMajorCandidate(state, content, rng), undefined);
  assert.equal(selectLifeMajorCandidate(state, content, rng), undefined);
  // Tenure reached: check chance 30 with pity 4 guarantees a candidate
  // within 4 eligible checks, and it stays reserved while it waits.
  state.careerMajorProgress!.monthsInCurrentJob = 12;
  let candidate;
  for (let month = 13; month <= 16 && !candidate; month++) {
    state.time.absoluteMonth = month;
    candidate = selectCareerMajorCandidate(state, content, rng);
  }
  assert.ok(candidate, "career major candidate by pity check 4");
  assert.match(candidate!.id, /^TEC-M/);
  assert.equal(selectCareerMajorCandidate(state, content, rng)?.id, candidate!.id);
  // Resolving starts the 12-month cooldown and the world-status gap.
  resolveCareerMajor(state, candidate!);
  schedulerMarkResolved(state, candidate!, "career_major");
  assert.equal(selectCareerMajorCandidate(state, content, rng), undefined);
  assert.equal(selectLifeMajorCandidate(state, content, rng), undefined);
  // Life major: status tenure + pity, dimension cooldown after resolve.
  state.time.absoluteMonth += 2;
  for (const dim of Object.values(state.lifeMajorProgress!.dimensions)) {
    dim.monthsInStatus = 24;
  }
  let lifeCandidate;
  for (let i = 0; i < 4 && !lifeCandidate; i++) {
    state.time.absoluteMonth += 1;
    lifeCandidate = selectLifeMajorCandidate(state, content, rng);
  }
  assert.ok(lifeCandidate, "life major candidate by pity check 4");
  assert.equal(lifeCandidate!.isLifeStatusMajorEvent, true);
});

test("no month cap: month 25+ prepares, annual report/plan each year", () => {
  const state = newGame(41);
  const picker = new Rng(1234);
  for (let month = 1; month <= 25; month++) {
    state.liveState = { ...state.liveState, health: 80, energy: 80, stress: 30 };
    const prepared = engine.prepareMonth(state);
    const result = engine.resolveMonth(state, prepared, picker.pick(prepared.event.choices).id);
    assert.equal(result.ending, undefined, `month ${month} must not end the run`);
    if (month === 12) {
      const report = engine.annualReport(state);
      assert.equal(report.year, 1);
      assert.ok(report.plannedSessions > 0);
    }
    engine.nextMonth(state);
  }
  assert.equal(state.time.year, 3);
  assert.ok(state.annualPlans.some((p) => p.year === 3));
  // Legacy demo save: finished at month 24 with no reason -> COMPLETED_24.
  const legacy = newGame(43);
  legacy.time.absoluteMonth = 24;
  legacy.phase = "GAME_OVER";
  assert.equal(engine.evaluateEnding(legacy)?.kind, "COMPLETED_24");
  const archived = engine.archiveEnding(newGame(44));
  assert.equal(archived.reason, "voluntary_end");
});

test("levi and zhou kai dan are in the cast with completable chains", () => {
  assert.ok(content.npcs.levi);
  assert.ok(content.npcs.zhou_kai_dan);
  const leviIntro = content.eventsById.get("levi_intro")!;
  assert.equal(
    (leviIntro.conditions as Record<string, unknown>).introCompleted,
    false,
  );
  const state = newGame(31);
  assert.equal(npcConditionsMet(state, content, leviIntro), true);
  const zhouIntro = content.eventsById.get("zhou_intro")!;
  assert.equal(npcConditionsMet(state, content, zhouIntro), true);
  // Levi chain pacing at original values (jam compression rolled back).
  assert.equal(content.eventsById.get("levi_final_route")!.earliestMonth, 20);
  assert.equal(content.eventsById.get("levi_lover_ending")!.earliestMonth, 28);
  // tang_bo gate is real now that he is in the cast.
  introduce(state, "levi", 1);
  const levi = ensureNpcRelation(state, "levi");
  levi.trust = 50;
  levi.completedEvents.push("levi_questioned");
  state.time.absoluteMonth = 10;
  assert.equal(
    npcConditionsMet(state, content, content.eventsById.get("levi_no_audience")!),
    false,
  );
  levi.completedEvents.push("tang_bo_intro");
  assert.equal(
    npcConditionsMet(state, content, content.eventsById.get("levi_no_audience")!),
    true,
  );
});
