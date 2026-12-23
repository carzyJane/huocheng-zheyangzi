import { Rng, createNewGame, type GameState } from "../domain/index.js";
import { MonthEngine } from "./engine.js";
import { loadContentFromDisk } from "./node-content.js";
import { doPlaceAction } from "./places.js";
import { NPC_IDS } from "./types.js";

/**
 * Simulation harness (phase 2): seeded random-choice long runs with no
 * month cap. Each run plays to --months (default 120) or GameOver,
 * asserting no crashes and bounded vitals/trust/money. Identities and
 * life backgrounds rotate so career/life major pools all get exercised.
 *
 * Run: npm run sim -- --runs 200 --months 120
 */

const IDENTITIES = [
  { id: "office_worker", subtype: "technical_role" },
  { id: "freelancer", subtype: undefined },
  { id: "student", subtype: "graduate_student" },
  { id: "public_institution", subtype: "education_role" },
  { id: "platform_worker", subtype: "delivery_rider" },
  { id: "family_caregiver", subtype: undefined },
] as const;

/** registration.json baseStats */
const BASE_STATS: Record<string, { health: number; energy: number; stress: number }> = {
  family_caregiver: { health: 58, energy: 60, stress: 84 },
  freelancer: { health: 62, energy: 66, stress: 54 },
  office_worker: { health: 56, energy: 48, stress: 68 },
  platform_worker: { health: 62, energy: 42, stress: 68 },
  public_institution: { health: 61, energy: 48, stress: 64 },
  student: { health: 75, energy: 89, stress: 32 },
};

const BACKGROUNDS = [
  { relationship: "single", residence: "shared", care: "none", pet: "none" },
  { relationship: "dating", residence: "with_partner", care: "none", pet: "has_pet" },
  { relationship: "married", residence: "with_partner", care: "children", pet: "none" },
  { relationship: "married", residence: "with_partner", care: "none", pet: "has_pet" },
  { relationship: "single", residence: "with_parents", care: "elder", pet: "none" },
  { relationship: "divorced", residence: "alone", care: "none", pet: "has_pet" },
] as const;

function newGame(seed: number, run: number): GameState {
  const identity = IDENTITIES[run % IDENTITIES.length]!;
  const state = createNewGame({
    name: "You",
    identityId: identity.id,
    wish: "GET_STRONGER",
    commitment: "KEEP_REGULAR",
    seed,
    subtype: identity.subtype,
  });
  state.liveState = { ...state.liveState, ...BASE_STATS[identity.id] };
  state.lifeBackground = { ...BACKGROUNDS[run % BACKGROUNDS.length]! };
  return state;
}

function assertBounds(state: GameState, where: string): void {
  const live = state.liveState;
  const fail = (msg: string): never => {
    throw new Error(`sim bound violated at ${where}: ${msg}`);
  };
  if (!(live.health >= 0 && live.health <= 100)) fail(`health=${live.health}`);
  if (!(live.energy >= 0 && live.energy <= 100)) fail(`energy=${live.energy}`);
  if (!(live.stress >= 0 && live.stress <= 100)) fail(`stress=${live.stress}`);
  if (!Number.isFinite(state.economy.balance) || state.economy.balance < 0) {
    fail(`balance=${state.economy.balance}`);
  }
  for (const [npcId, relation] of Object.entries(state.npcRelations)) {
    if (!NPC_IDS.includes(npcId as (typeof NPC_IDS)[number])) {
      fail(`unknown NPC relation created: ${npcId}`);
    }
    if (!(relation.trust >= -100 && relation.trust <= 100)) {
      fail(`${npcId} trust=${relation.trust}`);
    }
    for (const key of ["romance", "friend"] as const) {
      const value = relation.affinities[key];
      if (!(value >= 0 && value <= 100)) fail(`${npcId} affinity ${key}=${value}`);
    }
  }
  for (const [part, anomaly] of Object.entries(state.activeAnomalies)) {
    if (!(anomaly.level >= 1 && anomaly.level <= 3)) {
      fail(`anomaly ${part} level=${anomaly.level}`);
    }
  }
}

export function runSim(runs: number, maxMonths: number): void {
  const content = loadContentFromDisk();
  const engine = new MonthEngine(content);
  const endings = new Map<string, number>();
  const eventCounts = new Map<string, number>();
  const sourceCounts = new Map<string, number>();
  const warningKinds = new Map<string, number>();
  const npcIntroduced = new Map<string, number>();
  const npcIntroMonthSum = new Map<string, number>();
  const npcResults = new Map<string, number>();
  let totalMonths = 0;
  let survived = 0;
  let careerMajorTotal = 0;
  let lifeMajorTotal = 0;
  let careerMajorRuns = 0;
  let lifeMajorRuns = 0;
  let careerMajorFirstSum = 0;
  let lifeMajorFirstSum = 0;
  let rescues = 0;
  let finalHealth = 0;
  let finalEnergy = 0;
  let finalStress = 0;
  let finalBalance = 0;

  for (let run = 0; run < runs; run++) {
    const state = newGame(1000 + run * 37, run);
    const picker = new Rng(5000 + run * 131);
    let ending;
    let careerMajors = 0;
    let lifeMajors = 0;
    let monthsPlayed = 0;
    for (let month = 1; month <= maxMonths && !ending; month++) {
      // Engaged player: visit a random introduced NPC when energy allows.
      const introduced = NPC_IDS.filter(
        (id) => state.npcRelations[id]?.introCompleted,
      );
      if (introduced.length > 0 && state.liveState.energy > 35 && month % 2 === 0) {
        doPlaceAction(state, `npc_visit:${picker.pick(introduced)}`);
      }
      const prepared = engine.prepareMonth(state);
      assertBounds(state, `run ${run} month ${month} prepare`);
      eventCounts.set(prepared.event.id, (eventCounts.get(prepared.event.id) ?? 0) + 1);
      sourceCounts.set(
        prepared.eventSource,
        (sourceCounts.get(prepared.eventSource) ?? 0) + 1,
      );
      if (prepared.eventSource === "career_major") {
        careerMajors += 1;
        if (careerMajors === 1) careerMajorFirstSum += month;
      }
      if (prepared.eventSource === "life_major") {
        lifeMajors += 1;
        if (lifeMajors === 1) lifeMajorFirstSum += month;
      }
      const choice = picker.pick(prepared.event.choices);
      const result = engine.resolveMonth(state, prepared, choice.id);
      assertBounds(state, `run ${run} month ${month} resolve`);
      for (const warning of result.warnings) {
        const kind = warning.replace(/^[^:]+: /, "").replace(/[0-9]+/g, "N").trim();
        warningKinds.set(kind, (warningKinds.get(kind) ?? 0) + 1);
      }
      if (result.rescued) rescues += 1;
      monthsPlayed = month;
      ending = result.ending;
      if (!ending) engine.nextMonth(state);
    }
    careerMajorTotal += careerMajors;
    lifeMajorTotal += lifeMajors;
    if (careerMajors > 0) careerMajorRuns += 1;
    if (lifeMajors > 0) lifeMajorRuns += 1;
    totalMonths += monthsPlayed;
    if (!ending) {
      survived += 1;
      endings.set(`SURVIVED_${maxMonths}`, (endings.get(`SURVIVED_${maxMonths}`) ?? 0) + 1);
    } else {
      const key =
        ending.kind === "GAME_OVER" ? `GAME_OVER:${ending.reason}` : ending.kind;
      endings.set(key, (endings.get(key) ?? 0) + 1);
    }
    finalHealth += state.liveState.health;
    finalEnergy += state.liveState.energy;
    finalStress += state.liveState.stress;
    finalBalance += state.economy.balance;
    for (const npcId of NPC_IDS) {
      const relation = state.npcRelations[npcId];
      if (relation?.introducedMonth !== undefined) {
        npcIntroduced.set(npcId, (npcIntroduced.get(npcId) ?? 0) + 1);
        npcIntroMonthSum.set(
          npcId,
          (npcIntroMonthSum.get(npcId) ?? 0) + relation.introducedMonth,
        );
      }
      if (relation?.relationshipResult) {
        const k = `${npcId}:${relation.relationshipResult}`;
        npcResults.set(k, (npcResults.get(k) ?? 0) + 1);
      }
    }
  }

  const pct = (n: number): string => `${((n / runs) * 100).toFixed(1)}%`;
  console.log(
    `sim runs: ${runs} x up to ${maxMonths} months ` +
      `(identities rotate ${IDENTITIES.map((i) => i.id).join("/")}; ` +
      `life backgrounds rotate ${BACKGROUNDS.length} combos)`,
  );
  console.log(
    `avg months played: ${(totalMonths / runs).toFixed(2)}; ` +
      `survived to ${maxMonths}: ${survived} (${pct(survived)})`,
  );
  console.log("endings:");
  for (const [key, count] of [...endings].sort((a, b) => b[1] - a[1])) {
    console.log(`  ${key}: ${count} (${pct(count)})`);
  }
  console.log(`jing_tai rescues: ${rescues}`);
  console.log(
    `avg final vitals: health ${(finalHealth / runs).toFixed(1)} energy ${(finalEnergy / runs).toFixed(1)} stress ${(finalStress / runs).toFixed(1)} balance ${(finalBalance / runs).toFixed(1)}`,
  );
  console.log("event sources (response event):");
  for (const [key, count] of [...sourceCounts].sort((a, b) => b[1] - a[1])) {
    console.log(`  ${key}: ${count}`);
  }
  console.log(
    `career major: ${careerMajorTotal} fired, ${(careerMajorTotal / runs).toFixed(2)}/run, ` +
      `runs with >=1 ${pct(careerMajorRuns)}, avg first month ` +
      `${careerMajorRuns ? (careerMajorFirstSum / careerMajorRuns).toFixed(1) : "-"}`,
  );
  console.log(
    `life major: ${lifeMajorTotal} fired, ${(lifeMajorTotal / runs).toFixed(2)}/run, ` +
      `runs with >=1 ${pct(lifeMajorRuns)}, avg first month ` +
      `${lifeMajorRuns ? (lifeMajorFirstSum / lifeMajorRuns).toFixed(1) : "-"}`,
  );
  console.log(
    `event coverage: ${eventCounts.size} distinct response events fired; ` +
      `content pool ${content.eventsById.size} events`,
  );
  const neverFired = [...content.eventsById.keys()].filter(
    (id) => !eventCounts.has(id),
  );
  console.log(`never fired: ${neverFired.length}`);
  console.log("npc introduced rate (avg intro month):");
  for (const npcId of NPC_IDS) {
    const count = npcIntroduced.get(npcId) ?? 0;
    const avg = count ? ((npcIntroMonthSum.get(npcId) ?? 0) / count).toFixed(1) : "-";
    console.log(`  ${npcId}: ${pct(count)} (avg m${avg})`);
  }
  console.log("relationship results:");
  if (npcResults.size === 0) console.log("  (none)");
  for (const [key, count] of [...npcResults].sort((a, b) => b[1] - a[1])) {
    console.log(`  ${key}: ${count} (${pct(count)})`);
  }
  console.log("warnings by kind:");
  if (warningKinds.size === 0) console.log("  (none)");
  for (const [key, count] of [...warningKinds].sort((a, b) => b[1] - a[1])) {
    console.log(`  ${key}: ${count}`);
  }
}

const isMain =
  typeof process !== "undefined" &&
  process.argv[1] !== undefined &&
  /sim\.(js|ts)$/.test(process.argv[1]);

if (isMain) {
  const arg = (name: string, fallback: number): number => {
    const idx = process.argv.indexOf(`--${name}`);
    return idx >= 0 ? Number(process.argv[idx + 1]) || fallback : fallback;
  };
  runSim(arg("runs", 200), arg("months", 120));
}
