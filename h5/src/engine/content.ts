import type { Choice, GameEvent, RawEffect } from "../domain/index.js";
import {
  JAM_MONTH_CAP,
  type CareerEvent,
  type ContentPack,
  type NpcDefinition,
  type RawContent,
} from "./types.js";

/**
 * Normalizes extracted content JSON into a ContentPack.
 *
 * Extraction quirks handled here (all verified against the Lua sources;
 * tools/extract.mjs is outside the engine's edit scope, so the engine
 * defends itself and reports via pack.warnings):
 *
 * 1. Empty Lua tables serialize as {} instead of [] in list fields
 *    (effects/locationIds/npcIds/participants/homeLocations/facts/...).
 * 2. Lua `false` serializes as `true`. Fields this corrupts in the jam
 *    subset, and how they are repaired:
 *    - conditions.introCompleted=false on the 4 INTRO events and the
 *      jing_tai foreshadow card (BiYi/JingTai/KunKun/LinWen EventData).
 *    - choice.gameOver=false on every body-combo choice; only choices
 *      with a gameOverReason are really game-over (BodyComboEventData
 *      builder: gameOver = options.gameOver == true).
 *    - choice.deferEventCompletion=false on every jing_tai choice
 *      (JingTaiEventData builder uses `== true`); the only genuinely
 *      deferring choices in the subset are allowlisted below.
 *    - choice.highConsumption=false on body choices; the builder's
 *      `tags = { "high_consumption" }` is only present when true, so
 *      tags are the source of truth.
 *    - foreshadowOnly=false on every jing_tai event except the first-aid
 *      card (allowlisted below).
 *    - occupiesMajorSlot/canDefer/systemTriggered/schedulerManagedPending
 *      are likewise flipped; the engine simply never reads them.
 * 3. linwen_intro has earliestMonth/preferredMonth 60 (a year-5 unlock in
 *    the full game). Beyond the 24-month jam cap that would delete the
 *    whole lin_wen line, so out-of-horizon earliest months reset to 1 and
 *    the event's low priority (42) paces it naturally.
 */

const INTRO_COMPLETED_FALSE_IDS = new Set([
  "biyi_intro",
  "kunkun_intro",
  "linwen_intro",
  "levi_intro",
  "zhou_intro",
  "jing_tai_intro_missing_button",
  "jing_tai_lost_first_aid_card",
]);

/** Only genuinely foreshadow-only event; the jing_tai builder's
 *  `foreshadowOnly == true` flipped every jing_tai event to true. */
const FORESHADOW_ONLY_IDS = new Set(["jing_tai_lost_first_aid_card"]);

const DEFER_COMPLETION_CHOICE_IDS = new Set([
  "biyi_route_wait",
  "kunkun_route_wait",
  "kunkun_source_unreliable",
  "jing_tai_hyrox_rest_only",
]);

/** {} (empty Lua table) and missing both mean "empty list". */
export function asArray<T = unknown>(value: unknown): T[] {
  return Array.isArray(value) ? (value as T[]) : [];
}

function asRecord(value: unknown): Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : {};
}

function normalizeChoice(raw: unknown): Choice {
  const c = { ...asRecord(raw) } as unknown as Choice & Record<string, unknown>;
  c.effects = asArray<RawEffect>(c.effects) as unknown as Choice["effects"];
  c.resultText = asArray<string>(c.resultText);
  c.tags = asArray<string>(c.tags);
  // Flipped-boolean repairs (see header).
  c.gameOver = typeof c.gameOverReason === "string";
  c.deferEventCompletion = DEFER_COMPLETION_CHOICE_IDS.has(c.id);
  c.highConsumption = (c.tags as string[]).includes("high_consumption");
  return c as Choice;
}

function normalizeEvent(raw: unknown, warnings: string[]): GameEvent {
  const e = { ...asRecord(raw) } as unknown as GameEvent & Record<string, unknown>;
  e.choices = asArray(e.choices).map(normalizeChoice);
  e.foreshadowOnly = FORESHADOW_ONLY_IDS.has(e.id);
  // repeatable=false flips to true (SpecialLocation builder:
  // `repeatable = options.repeatable == true`). Genuine repeatables in
  // the subset carry a cooldownMonths, are priority-1 gym echoes, or
  // former-lover events with their own cooldown field.
  if (e.repeatable === true) {
    e.repeatable =
      typeof e.cooldownMonths === "number" ||
      (e.priority ?? 60) <= 1 ||
      typeof e.formerLoverCooldownMonths === "number";
  }
  e.npcIds = asArray<string>(e.npcIds);
  e.participants = asArray<string>(e.participants);
  e.locationIds = asArray<string>(e.locationIds);
  if (e.conditions !== undefined && !Array.isArray(e.conditions)) {
    const conditions = { ...asRecord(e.conditions) };
    if (INTRO_COMPLETED_FALSE_IDS.has(e.id) && conditions.introCompleted === true) {
      conditions.introCompleted = false;
    }
    e.conditions = conditions;
  }
  // tang_bo is cut; levi_no_audience was gated on tang_bo_intro (his
  // introduction of Tang Bo). Waive that single requiredEvent so Levi's
  // main chain stays completable (chain-critical, like linwen_intro).
  if (e.id === "levi_no_audience" && e.conditions && !Array.isArray(e.conditions)) {
    const conditions = { ...(e.conditions as Record<string, unknown>) };
    conditions.requiredEvents = asArray<string>(conditions.requiredEvents).filter(
      (id) => id !== "tang_bo_intro",
    );
    e.conditions = conditions;
  }
  // Jam pacing (luo, 2026-12-22): Levi's chain is earliestMonth-paced to
  // month 28 in the full game; compress to 75% so the route finale and
  // lover/friend endings can land inside the 24-month cap.
  if (
    e.eventNpcId === "levi" &&
    typeof e.earliestMonth === "number" &&
    e.earliestMonth > 1
  ) {
    e.earliestMonth = Math.max(2, Math.ceil(e.earliestMonth * 0.75));
    if (typeof e.preferredMonth === "number" && e.preferredMonth > 1) {
      e.preferredMonth = Math.max(2, Math.ceil(e.preferredMonth * 0.75));
    }
  }
  if (typeof e.earliestMonth === "number" && e.earliestMonth > JAM_MONTH_CAP) {
    warnings.push(
      `${e.id}: earliestMonth ${e.earliestMonth} beyond jam cap, reset to 1`,
    );
    e.earliestMonth = 1;
    if (typeof e.preferredMonth === "number" && e.preferredMonth > JAM_MONTH_CAP) {
      e.preferredMonth = 1;
    }
  }
  return e as GameEvent;
}

function normalizeCareerEvent(raw: unknown): CareerEvent {
  const e = { ...asRecord(raw) } as unknown as CareerEvent & Record<string, unknown>;
  e.effects = asArray<RawEffect>(e.effects);
  e.facts = asArray<string>(e.facts);
  // Content stores the i18n key ("career.polarity.positive"); the engine
  // needs the enum. Lua CareerEventEngine compares against "正面"/"负面".
  e.polarity = String(e.polarity ?? "").endsWith("negative")
    ? "negative"
    : "positive";
  return e as CareerEvent;
}

export function buildContentPack(raw: RawContent): ContentPack {
  const warnings: string[] = [];
  const npcEvents = raw.npcEvents.map((e) => normalizeEvent(e, warnings));
  const body = asRecord(raw.body);
  const bodyEvents = asArray(body.events).map((e) => normalizeEvent(e, warnings));
  const bodyFollowupEvents = asArray(body.followupEvents).map((e) =>
    normalizeEvent(e, warnings),
  );
  const waistBlockEvent = body.waistBlockEvent
    ? normalizeEvent(body.waistBlockEvent, warnings)
    : undefined;
  const combo = asRecord(raw.bodyCombo);
  const comboEvents = asArray(combo.events).map((e) => normalizeEvent(e, warnings));
  // waistLevelFourEmergency (anomaly lv4) is intentionally not loaded:
  // jam anomalies clamp to level 3 (domain), so it can never match.

  const majorEvents = asArray(asRecord(raw.careerMajor).events).map((e) =>
    normalizeEvent(e, warnings),
  );
  const careerGroups: Record<string, CareerEvent[]> = {};
  for (const [group, events] of Object.entries(asRecord(asRecord(raw.career).groups))) {
    careerGroups[group] = asArray(events).map(normalizeCareerEvent);
  }

  const npcsRaw = asRecord(raw.npcs);
  const npcs: Record<string, NpcDefinition> = {};
  for (const [id, def] of Object.entries(asRecord(npcsRaw.npcs))) {
    const npc = { ...asRecord(def) } as unknown as NpcDefinition;
    npc.id = id;
    npc.homeLocations = asArray<string>(npc.homeLocations);
    npc.relationshipStages = asArray(npc.relationshipStages);
    npcs[id] = npc;
  }

  const economyRaw = asRecord(raw.economy);
  const housing = asRecord(economyRaw.housing);
  const livingCosts = asRecord(economyRaw.livingCosts);
  const num = (v: unknown, fallback: number) => (typeof v === "number" ? v : fallback);
  const eventsById = new Map<string, GameEvent>();
  for (const event of [
    ...npcEvents,
    ...bodyEvents,
    ...bodyFollowupEvents,
    ...comboEvents,
    ...majorEvents,
    ...(waistBlockEvent ? [waistBlockEvent] : []),
  ]) {
    if (eventsById.has(event.id)) warnings.push(`duplicate event id: ${event.id}`);
    eventsById.set(event.id, event);
  }

  return {
    eventsById,
    npcEvents,
    bodyEvents,
    bodyFollowupEvents,
    comboEvents,
    waistBlockEvent,
    careerGroups,
    majorEvents,
    npcs,
    npcOrder: asArray<string>(npcsRaw.order),
    economy: {
      monthlyIncome: asRecord(economyRaw.monthlyIncome) as Record<string, number>,
      housing: {
        alone: num(housing.alone, 40),
        shared: num(housing.shared, 20),
        partnerDatingRent: num(housing.partnerDatingRent, 10),
        partnerMarriedMortgage: num(housing.partnerMarriedMortgage, 20),
      },
      livingCosts: {
        alimony: num(livingCosts.alimony, 10),
        childMinimum: num(livingCosts.childMinimum, 10),
        childMaximum: num(livingCosts.childMaximum, 30),
        elderMinimum: num(livingCosts.elderMinimum, 10),
        elderMaximum: num(livingCosts.elderMaximum, 30),
        pet: num(livingCosts.pet, 5),
      },
      initialBalance:
        typeof economyRaw.initialBalance === "number" ? economyRaw.initialBalance : 80,
    },
    warnings,
  };
}
