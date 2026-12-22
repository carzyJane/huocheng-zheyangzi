/**
 * Places page — slim port of the original LOCATIONS page
 * (scripts/ui/LocationPage.lua + HealthLocationEngine): the player gets
 * 2 actions per month to spend at places before answering the month's
 * response event. Also the vending machine / store / cat hotspot from
 * EconomyPanel + the scene panel, which do not consume actions.
 *
 * All effects are real state mutations; bookkeeping lives in
 * state.engineMeta so old saves stay compatible.
 */
import type { GameState } from "../domain/index.js";
import { engineMeta } from "./types.js";

/** HealthLocationEngine.ActionLimit: 2 (3 while unemployed; cut in jam). */
export const PLACE_ACTION_LIMIT = 2;

export interface PlaceDef {
  id: string;
  /** ¥ cost, 0 = free. */
  cost: number;
  /** Consumes one of the month's place actions. */
  usesAction: boolean;
}

export const PLACES: PlaceDef[] = [
  { id: "gym_train", cost: 0, usesAction: true },
  { id: "rest_home", cost: 0, usesAction: true },
  { id: "city_walk", cost: 0, usesAction: true },
  { id: "massage", cost: 15, usesAction: true },
  { id: "street_stall", cost: 8, usesAction: true },
  { id: "hospital", cost: 20, usesAction: true },
  { id: "overtime", cost: 0, usesAction: true },
  // npc_visit:<npcId> is generated per met NPC in the UI.
];

export const VENDING_ITEMS: PlaceDef[] = [
  { id: "protein_bar", cost: 6, usesAction: false },
  { id: "black_coffee", cost: 5, usesAction: false },
  { id: "banana", cost: 3, usesAction: false },
];

export const STORE_ITEMS: PlaceDef[] = [
  { id: "foam_roller", cost: 25, usesAction: false },
  { id: "sleep_mask", cost: 18, usesAction: false },
  { id: "training_belt", cost: 30, usesAction: false },
];

export interface PlaceResult {
  ok: boolean;
  /** i18n-ish reason key when !ok: noActions | noMoney | already | owned | unknown */
  reason?: string;
  /** Numeric deltas actually applied, for UI feedback. */
  deltas: Record<string, number>;
}

const clampLive = (v: number) => Math.max(0, Math.min(100, Math.round(v * 10) / 10));

function applyLive(state: GameState, deltas: Record<string, number>, key: "health" | "energy" | "stress", delta: number) {
  const before = state.liveState[key];
  state.liveState[key] = clampLive(before + delta);
  deltas[key] = Math.round((state.liveState[key] - before) * 10) / 10;
}
function applyStat(state: GameState, deltas: Record<string, number>, key: "strength" | "endurance", delta: number) {
  state.playerStats[key] = Math.round((state.playerStats[key] + delta) * 10) / 10;
  deltas[key] = delta;
}
function spend(state: GameState, deltas: Record<string, number>, cost: number) {
  if (cost <= 0) return;
  state.economy.balance -= cost;
  state.economy.totalSpent += cost;
  deltas.money = -cost;
}

export function placeActionsLeft(state: GameState): number {
  const meta = engineMeta(state);
  if (meta.placesMonth !== state.time.absoluteMonth) return PLACE_ACTION_LIMIT;
  return Math.max(0, PLACE_ACTION_LIMIT - (meta.placesUsed ?? 0));
}

function log(state: GameState, id: string) {
  const meta = engineMeta(state);
  meta.placeLog = [...(meta.placeLog ?? []), { month: state.time.absoluteMonth, id }].slice(-60);
}

/** Spend one place action (or a free hotspot) and apply its effects. */
export function doPlaceAction(state: GameState, actionId: string): PlaceResult {
  const meta = engineMeta(state);
  const now = state.time.absoluteMonth;
  const deltas: Record<string, number> = {};
  const owned = new Set(meta.ownedItems ?? []);

  // --- free hotspots -------------------------------------------------
  if (actionId === "cat") {
    if (meta.catMonth === now) return { ok: false, reason: "already", deltas };
    meta.catMonth = now;
    applyLive(state, deltas, "stress", -5);
    applyLive(state, deltas, "energy", 5); // original cat: 压力 -5｜精力 +5
    log(state, actionId);
    return { ok: true, deltas };
  }
  const vending = VENDING_ITEMS.find((i) => i.id === actionId);
  if (vending) {
    if (meta.vendingMonth === now) return { ok: false, reason: "already", deltas };
    if (state.economy.balance < vending.cost) return { ok: false, reason: "noMoney", deltas };
    meta.vendingMonth = now;
    spend(state, deltas, vending.cost);
    if (actionId === "protein_bar") { applyLive(state, deltas, "energy", 10); applyLive(state, deltas, "health", 2); }
    if (actionId === "black_coffee") { applyLive(state, deltas, "energy", 14); applyLive(state, deltas, "stress", 4); }
    if (actionId === "banana") { applyLive(state, deltas, "health", 3); applyLive(state, deltas, "energy", 5); }
    log(state, actionId);
    return { ok: true, deltas };
  }
  const store = STORE_ITEMS.find((i) => i.id === actionId);
  if (store) {
    if (owned.has(actionId)) return { ok: false, reason: "owned", deltas };
    if (state.economy.balance < store.cost) return { ok: false, reason: "noMoney", deltas };
    spend(state, deltas, store.cost);
    meta.ownedItems = [...(meta.ownedItems ?? []), actionId];
    log(state, actionId);
    return { ok: true, deltas };
  }

  // --- action-consuming places --------------------------------------
  const isNpcVisit = actionId.startsWith("npc_visit:");
  const place = PLACES.find((p) => p.id === actionId);
  if (!place && !isNpcVisit) return { ok: false, reason: "unknown", deltas };
  if (placeActionsLeft(state) <= 0) return { ok: false, reason: "noActions", deltas };
  const cost = place?.cost ?? 0;
  if (state.economy.balance < cost) return { ok: false, reason: "noMoney", deltas };

  if (meta.placesMonth !== now) { meta.placesMonth = now; meta.placesUsed = 0; }
  meta.placesUsed = (meta.placesUsed ?? 0) + 1;
  spend(state, deltas, cost);

  switch (actionId) {
    case "gym_train": {
      const waist = state.activeAnomalies.waist?.level ?? 0;
      applyLive(state, deltas, "energy", waist >= 2 ? -18 : -12);
      applyLive(state, deltas, "stress", -8);
      applyLive(state, deltas, "health", 2);
      applyStat(state, deltas, "strength", owned.has("training_belt") ? 0.9 : 0.6);
      applyStat(state, deltas, "endurance", 0.5);
      break;
    }
    case "rest_home":
      applyLive(state, deltas, "energy", owned.has("sleep_mask") ? 24 : 18);
      applyLive(state, deltas, "stress", -10);
      applyLive(state, deltas, "health", owned.has("foam_roller") ? 5 : 3);
      break;
    case "city_walk":
      applyLive(state, deltas, "energy", -4);
      applyLive(state, deltas, "stress", -12);
      applyStat(state, deltas, "endurance", 0.3);
      break;
    case "massage":
      applyLive(state, deltas, "stress", -15);
      applyLive(state, deltas, "health", owned.has("foam_roller") ? 6 : 4);
      applyLive(state, deltas, "energy", 6);
      break;
    case "street_stall":
      applyLive(state, deltas, "stress", -8);
      applyLive(state, deltas, "energy", 8);
      applyLive(state, deltas, "health", -1);
      break;
    case "hospital": {
      const worst = Object.values(state.activeAnomalies)
        .filter((a) => a.level > 0)
        .sort((a, b) => b.level - a.level)[0];
      if (worst) {
        worst.level = Math.max(0, worst.level - 1);
        deltas.anomaly = -1;
        applyLive(state, deltas, "health", 8);
      } else {
        applyLive(state, deltas, "health", 3);
      }
      applyLive(state, deltas, "stress", -4);
      break;
    }
    case "overtime": {
      const pay = state.identity?.category === "freelancer" ? 36 : 30;
      state.economy.balance += pay;
      state.economy.totalEarned += pay;
      deltas.money = pay;
      applyLive(state, deltas, "energy", -14);
      applyLive(state, deltas, "stress", 12);
      break;
    }
    default: {
      // npc_visit:<id>
      const npcId = actionId.slice("npc_visit:".length);
      const rel = state.npcRelations[npcId];
      if (!rel) return { ok: false, reason: "unknown", deltas: {} };
      rel.trust = Math.max(-100, Math.min(100, rel.trust + 3));
      rel.affinities.friend = Math.min(100, rel.affinities.friend + 2);
      rel.interactionCount += 1;
      rel.lastSeenMonth = now;
      rel.monthsSinceLastSeen = 0;
      deltas.trust = 3;
      applyLive(state, deltas, "stress", -6);
      applyLive(state, deltas, "energy", -4);
    }
  }
  log(state, actionId);
  return { ok: true, deltas };
}
