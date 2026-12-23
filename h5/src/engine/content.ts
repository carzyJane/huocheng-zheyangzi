import type { Choice, GameEvent, RawEffect } from "../domain/index.js";
import {
  type CareerEvent,
  type ContentPack,
  type NpcDefinition,
  type RawContent,
} from "./types.js";

/**
 * Normalizes extracted content JSON into a ContentPack.
 *
 * Phase 1 fixed the Lua `false` -> `true` serialization bug at the
 * extractor, so booleans in the JSON are now genuine and trusted as-is
 * (introCompleted=false on INTRO events, deferEventCompletion on the
 * route-wait choices, foreshadowOnly on the jing_tai first-aid card,
 * repeatable on rotation/common pools). The only normalization left is
 * empty Lua tables serializing as {} instead of [] in list fields
 * (effects/locationIds/npcIds/participants/homeLocations/facts/...).
 *
 * Jam pacing is fully rolled back (phase 2): Levi earliestMonths are the
 * original values (finale month 28), linwen_intro unlocks at month 60,
 * and no earliestMonth is clamped to a demo horizon.
 */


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
  c.gameOver = c.gameOver === true || typeof c.gameOverReason === "string";
  c.deferEventCompletion = c.deferEventCompletion === true;
  c.highConsumption =
    c.highConsumption === true || (c.tags as string[]).includes("high_consumption");
  return c as Choice;
}

function normalizeEvent(raw: unknown, warnings: string[]): GameEvent {
  const e = { ...asRecord(raw) } as unknown as GameEvent & Record<string, unknown>;
  e.choices = asArray(e.choices).map(normalizeChoice);
  e.foreshadowOnly = e.foreshadowOnly === true;
  e.repeatable = e.repeatable === true;
  e.npcIds = asArray<string>(e.npcIds);
  e.participants = asArray<string>(e.participants);
  e.locationIds = asArray<string>(e.locationIds);
  void warnings;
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
  // anomalies clamp to level 3 until the serious-injury system (phase 5),
  // so it can never match yet.

  const careerMajorEvents = asArray(asRecord(raw.careerMajor).events).map((e) =>
    normalizeEvent(e, warnings),
  );
  const lifeMajorEvents = asArray(asRecord(raw.lifeMajor).events).map((e) =>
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
    ...careerMajorEvents,
    ...lifeMajorEvents,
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
    careerMajorEvents,
    lifeMajorEvents,
    majorEvents: careerMajorEvents,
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
