/**
 * 颅内剧场 (cranial theatre) — port of scripts/ui/MonthlyScene.lua +
 * AppView.BuildPixelScenePanel hotspots. Scene layers/stickers resolve from
 * state; clicking equipment / window / body-agent character / cat shows
 * observation copy (locales theatre.*), the vending machine is a functional
 * entry, and observation markers track discovered/viewed hotspots.
 */
import type { GameState } from "../domain/index.js";
import { engineMeta } from "./types.js";

/** All theatre locale keys (validate.mjs scans engine literals). */
export const THEATRE_LOCALE_KEYS = [
  "theatre.character.unwell", "theatre.character.sick",
  "theatre.character.exhausted", "theatre.character.tired",
  "theatre.character.neutral", "theatre.character.energetic",
  "theatre.character.empty", "theatre.equipment.default",
  "theatre.equipment.with_items", "theatre.window.sunny",
  "theatre.window.overcast", "theatre.window.rainy", "theatre.window.night",
  "theatre.cat.resident", "theatre.cat.first", "theatre.cat.repeat",
  "theatre.narration.1", "theatre.narration.2", "theatre.narration.3",
  "theatre.narration.4", "theatre.gym.prefix",
] as const;

export type TheatreHotspot = "character" | "equipment" | "window" | "cat";
export type CharacterVariant =
  | "unwell" | "sick" | "exhausted" | "tired" | "neutral" | "energetic" | "empty";
export type WindowVariant = "sunny" | "overcast" | "rainy" | "night";

export interface GymObservationEntry {
  id: string;
  text: string; // locale key theatre.gym.<id>
  npcIds: string[];
}

export interface TheatreScene {
  monthKey: string;
  characterVariant: CharacterVariant;
  characterArt: string;
  equipmentVariant: "default" | "with_items";
  equipmentArt: string;
  windowVariant: WindowVariant;
  windowArt: string;
  /** Locale key shown in the narration bar before any hotspot is clicked. */
  narrationKey: string;
  /** Locale keys per hotspot (equipment may be a gym observation). */
  observationKeys: Record<TheatreHotspot, string>;
  gymObservationId?: string;
}

/** MonthlyScene.ResolveCharacter thresholds, adapted to slim state. */
export function resolveCharacterVariant(state: GameState): CharacterVariant {
  const meta = engineMeta(state);
  if ((meta.trainingBlockedUntilMonth ?? 0) >= state.time.absoluteMonth) return "empty";
  if ((state.activeAnomalies.waist?.level ?? 0) >= 2) return "sick";
  if (Object.values(state.activeAnomalies).some((a) => a.level > 0)) return "unwell";
  const { health, energy, stress } = state.liveState;
  if (energy <= 15 || health <= 25 || stress >= 85 ||
      (health < 45 && energy < 30 && stress >= 70)) return "exhausted";
  const warnings = (health < 50 ? 1 : 0) + (energy < 40 ? 1 : 0) + (stress >= 60 ? 1 : 0);
  if (energy < 30 || health < 40 || stress >= 75 || warnings >= 2) return "tired";
  if (health >= 70 && energy >= 60 && stress < 45) return "energetic";
  return "neutral";
}

/** MonthlyScene.ResolveWindow: calendar-month weather. */
export function resolveWindowVariant(month: number): WindowVariant {
  if (month === 12 || month <= 2) return "night";
  if (month === 3 || month === 6 || month === 9) return "rainy";
  if (month === 10 || month === 11) return "overcast";
  return "sunny";
}

function npcAvailable(state: GameState, npcId: string): boolean {
  const rel = state.npcRelations[npcId];
  return !!rel && (rel.introCompleted === true || rel.introducedMonth !== undefined);
}

/** MonthlyScene.ResolveGymObservation: deterministic monthly pick. */
export function resolveGymObservation(
  state: GameState,
  entries: GymObservationEntry[],
): GymObservationEntry | undefined {
  const eligible = entries.filter((e) => e.npcIds.every((id) => npcAvailable(state, id)));
  if (!eligible.length) return undefined;
  let hash = state.time.absoluteMonth * 97;
  for (const entry of eligible) {
    for (let i = 0; i < entry.id.length; i++) {
      hash = (hash * 33 + entry.id.charCodeAt(i)) % 10007;
    }
  }
  return eligible[hash % eligible.length];
}

export function resolveTheatre(
  state: GameState,
  gymEntries: GymObservationEntry[] = [],
): TheatreScene {
  const characterVariant = resolveCharacterVariant(state);
  const windowVariant = resolveWindowVariant(state.time.month);
  const meta = engineMeta(state);
  const visited = (meta.placeLog ?? []).some(
    (r) => r.id === "gym_train" && r.month >= state.time.absoluteMonth - 1,
  );
  const equipmentVariant = visited ? "with_items" : "default";
  const gym = resolveGymObservation(state, gymEntries);
  return {
    monthKey: `year${String(state.time.year).padStart(2, "0")}-month${String(state.time.month).padStart(2, "0")}`,
    characterVariant,
    characterArt: characterVariant === "sick" ? "character-waist-pain" : `character-${characterVariant}`,
    equipmentVariant,
    equipmentArt: `equipment-${equipmentVariant === "with_items" ? "with-items" : "default"}`,
    windowVariant,
    windowArt: `window-${windowVariant}`,
    narrationKey: `theatre.narration.${((state.time.month - 1) % 4) + 1}`,
    observationKeys: {
      character: `theatre.character.${characterVariant}`,
      equipment: gym ? gym.text : `theatre.equipment.${equipmentVariant}`,
      window: `theatre.window.${windowVariant}`,
      cat: "theatre.cat.resident",
    },
    gymObservationId: gym?.id,
  };
}

/** Observation marker (message sticker): shown until viewed this month. */
export function theatreMarkerVisible(state: GameState, hotspot: TheatreHotspot): boolean {
  if (hotspot === "cat") return false; // original marks equipment/window/character
  const meta = engineMeta(state);
  if (meta.theatreViewedMonth !== state.time.absoluteMonth) return true;
  return !(meta.theatreViewed ?? []).includes(hotspot);
}

export function markTheatreViewed(state: GameState, hotspot: TheatreHotspot): void {
  const meta = engineMeta(state);
  if (meta.theatreViewedMonth !== state.time.absoluteMonth) {
    meta.theatreViewedMonth = state.time.absoluteMonth;
    meta.theatreViewed = [];
  }
  if (!meta.theatreViewed!.includes(hotspot)) meta.theatreViewed!.push(hotspot);
  meta.theatreDiscovered = [...new Set([...(meta.theatreDiscovered ?? []), hotspot])];
}
