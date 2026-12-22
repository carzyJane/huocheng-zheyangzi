import { Rng, createNewGame, type GameState } from "../domain/index.js";
import { blockedByOutsideParticipant } from "./conditions.js";
import { MonthEngine } from "./engine.js";
import { loadContentFromDisk } from "./node-content.js";

/**
 * Simulation harness: seeded random-choice playthroughs (half office_worker,
 * half freelancer) asserting no crashes, bounded vitals/trust/money, and
 * that every run reaches an ending within the 24-month cap.
 *
 * Run: npm run sim -- --runs 200
 */

function newGame(seed: number, identityId: string): GameState {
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
    if (!["jing_tai", "lin_wen", "bi_yi", "kun_kun"].includes(npcId)) {
      fail(`cut NPC relation created: ${npcId}`);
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

export function runSim(runs: number): void {
  const content = loadContentFromDisk();
  const engine = new MonthEngine(content);
  const blockedIds = new Set(
    content.npcEvents.filter(blockedByOutsideParticipant).map((e) => e.id),
  );
  const endings = new Map<string, number>();
  const eventCounts = new Map<string, number>();
  const sourceCounts = new Map<string, number>();
  const warningKinds = new Map<string, number>();
  const npcIntroduced = new Map<string, number>();
  const npcResults = new Map<string, number>();
  let totalMonths = 0;
  let rescues = 0;
  let finalHealth = 0;
  let finalEnergy = 0;
  let finalStress = 0;
  let finalBalance = 0;

  for (let run = 0; run < runs; run++) {
    const identityId = run % 2 === 0 ? "office_worker" : "freelancer";
    const state = newGame(1000 + run * 37, identityId);
    const picker = new Rng(5000 + run * 131);
    let ending;
    for (let month = 1; month <= 24 && !ending; month++) {
      const prepared = engine.prepareMonth(state);
      assertBounds(state, `run ${run} month ${month} prepare`);
      if (blockedIds.has(prepared.event.id)) {
        throw new Error(`sim: blocked cross event fired: ${prepared.event.id}`);
      }
      eventCounts.set(prepared.event.id, (eventCounts.get(prepared.event.id) ?? 0) + 1);
      sourceCounts.set(
        prepared.eventSource,
        (sourceCounts.get(prepared.eventSource) ?? 0) + 1,
      );
      const choice = picker.pick(prepared.event.choices);
      const result = engine.resolveMonth(state, prepared, choice.id);
      assertBounds(state, `run ${run} month ${month} resolve`);
      for (const warning of result.warnings) {
        const kind = warning.replace(/^[^:]+: /, "").replace(/\(.*\)/, "").trim();
        warningKinds.set(kind, (warningKinds.get(kind) ?? 0) + 1);
      }
      if (result.rescued) rescues += 1;
      ending = result.ending;
      if (!ending) engine.nextMonth(state);
    }
    if (!ending) throw new Error(`sim: run ${run} reached no ending in 24 months`);
    const key =
      ending.kind === "GAME_OVER" ? `GAME_OVER:${ending.reason}` : ending.kind;
    endings.set(key, (endings.get(key) ?? 0) + 1);
    totalMonths += ending.summary.monthsPlayed;
    finalHealth += ending.summary.health;
    finalEnergy += ending.summary.energy;
    finalStress += ending.summary.stress;
    finalBalance += ending.summary.balance;
    for (const npc of ending.summary.npcs) {
      if (npc.introduced) {
        npcIntroduced.set(npc.npcId, (npcIntroduced.get(npc.npcId) ?? 0) + 1);
      }
      if (npc.relationshipResult) {
        const k = `${npc.npcId}:${npc.relationshipResult}`;
        npcResults.set(k, (npcResults.get(k) ?? 0) + 1);
      }
    }
  }

  const pct = (n: number): string => `${((n / runs) * 100).toFixed(1)}%`;
  console.log(`sim runs: ${runs} (office_worker ${Math.ceil(runs / 2)}, freelancer ${Math.floor(runs / 2)})`);
  console.log(`avg months played: ${(totalMonths / runs).toFixed(2)}`);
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
  const reachable = content.eventsById.size - blockedIds.size;
  console.log(
    `event coverage: ${eventCounts.size} distinct response events fired; ` +
      `${blockedIds.size} NPC events blocked by cut participants; ` +
      `content pool ${content.eventsById.size} events (${reachable} not participant-blocked)`,
  );
  const neverFired = [...content.eventsById.keys()].filter(
    (id) => !eventCounts.has(id) && !blockedIds.has(id),
  );
  console.log(`never fired (not participant-blocked): ${neverFired.length}`);
  if (neverFired.length > 0) console.log(`  ${neverFired.join(", ")}`);
  console.log("npc introduced rate:");
  for (const npcId of ["jing_tai", "lin_wen", "bi_yi", "kun_kun"]) {
    console.log(`  ${npcId}: ${pct(npcIntroduced.get(npcId) ?? 0)}`);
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
  const runsArg = process.argv.indexOf("--runs");
  const runs = runsArg >= 0 ? Number(process.argv[runsArg + 1]) : 200;
  runSim(Number.isFinite(runs) && runs > 0 ? runs : 200);
}
