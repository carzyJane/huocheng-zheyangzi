import {
  Rng,
  cancelSchedulerPending,
  currentLifeStatus,
  ensureCareerMajor,
  ensureLifeMajor,
  ensureNpcRelation,
  ensureScheduler,
  isHighSchoolStudent,
  type GameEvent,
  type GameState,
} from "../domain/index.js";
import { asArray } from "./content.js";
import { npcConditionsMet, primaryNpcId } from "./conditions.js";
import { engineMeta, type ContentPack, type EventSource } from "./types.js";

/**
 * Original scheduling layer, full-port phase 2:
 * - MajorEventScheduler.lua: candidate competition with pending queue,
 *   aging +9/month, expire urgency, handlingPriority, source-streak
 *   rotation penalty, stable jitter, world-status major gap of 2.
 * - NpcEventService.lua monthly selection: focused (interest guarantee)
 *   -> intro pool (opening/linked/mid-stage gate, cooldown 2, pity 4 at
 *   35%) -> story queue (QueueDueEvents + urgency 10/month + NPC rotation
 *   penalty) -> former-lover pool -> common/minor pool (type priority,
 *   rotation pools, repeat schedule). STORY/CROSS/DEEP/FINAL are the
 *   major-slot pools; INTRO/COMMON are minor. System-triggered events
 *   (jing_tai/zhou) enter as their own candidate, as in MonthEngine.
 * - CareerMajorEventService / LifeStatusMajorEventService candidate
 *   selection: tenure/status gates, extra triggers, check chance 30 with
 *   pity 4, cooldowns (career 12; life global 12 / dimension 24),
 *   reserved candidate while it loses the scheduler competition.
 *
 * Location adaptation: training locations land in phase 3, so the monthly
 * NPC slot is location-agnostic (venue intros/stories enter the same
 * pools instead of waiting for a visit). Pool order, pity and queue
 * semantics are the original ones.
 */

export interface SchedulerCandidate {
  event: GameEvent;
  source: EventSource;
  /** NpcInterestService score bonus + guarantee bonus, precomputed. */
  schedulerAdjustment?: number;
  compensationPartId?: string;
}

const SOURCE_DEFAULT_PRIORITY: Record<string, number> = {
  npc: 60,
  life: 55,
  career: 55,
  body: 45,
  random: 40,
  annual: 70,
};

function schedulerSource(event: GameEvent, fallback: string): string {
  let source = String(event.source ?? event.category ?? fallback).toLowerCase();
  if (source === "body_combo") return "body";
  if (source === "work") return "career";
  if (source === "daily" || source === "living") return "life";
  if (source === "physical" || source === "health") return "body";
  return source;
}

function stableJitter(eventId: string, month: number): number {
  let hash = month * 17;
  for (let i = 0; i < eventId.length; i++) {
    hash = (hash * 33 + eventId.charCodeAt(i)) % 9973;
  }
  return hash % 13;
}

function selectionJitter(eventId: string, month: number, contextId: string): number {
  let hash = month * 29;
  const seed = `${contextId}:${eventId}`;
  for (let i = 0; i < seed.length; i++) {
    hash = (hash * 33 + seed.charCodeAt(i)) % 10007;
  }
  return hash % 13;
}

/** MajorEventScheduler.RecentSourceStreak over resolved response events. */
function recentSourceStreak(state: GameState, source: string): number {
  const history = engineMeta(state).responseHistory ?? [];
  let streak = 0;
  for (let i = history.length - 1; i >= 0; i--) {
    if (history[i]!.source !== source) break;
    streak += 1;
    if (streak >= 3) break;
  }
  return streak;
}

function queueCandidate(state: GameState, candidate: SchedulerCandidate): void {
  const event = candidate.event;
  if (event.canDefer === false || event.schedulerManagedPending === false) return;
  const source = schedulerSource(event, candidate.source);
  if (source === "body") return; // rerolled from current physical state
  const schedule = ensureScheduler(state);
  schedule.pending[event.id] = schedule.pending[event.id] ?? {
    id: event.id,
    source,
    queuedMonth: state.time.absoluteMonth,
  };
}

export function worldStatusMajorReady(state: GameState): boolean {
  const last = ensureScheduler(state).lastWorldStatusMajorMonth;
  return last === undefined || state.time.absoluteMonth - last >= 2;
}

/** MajorEventScheduler.Select. */
export function schedulerSelect(
  state: GameState,
  candidates: SchedulerCandidate[],
): SchedulerCandidate | undefined {
  const now = state.time.absoluteMonth;
  const schedule = ensureScheduler(state);
  const unique = new Set<string>();
  const scored: Array<{
    candidate: SchedulerCandidate;
    score: number;
    source: string;
    queueAge: number;
  }> = [];
  for (const candidate of candidates) queueCandidate(state, candidate);
  for (const candidate of candidates) {
    const event = candidate.event;
    if (unique.has(event.id)) continue;
    unique.add(event.id);
    const source = schedulerSource(event, candidate.source);
    const pending = schedule.pending[event.id];
    const queueAge = pending ? Math.max(0, now - pending.queuedMonth) : 0;
    const priority = event.priority ?? SOURCE_DEFAULT_PRIORITY[source] ?? 50;
    let urgency = queueAge * 9;
    if (typeof event.expireMonth === "number") {
      const remaining = event.expireMonth - now;
      if (remaining <= 0) urgency += 100;
      else if (remaining <= 2) urgency += (3 - remaining) * 20;
    }
    if (event.handlingPriority === "major") urgency += 20;
    const streak = recentSourceStreak(state, source);
    const rotationPenalty = streak === 0 ? 0 : streak === 1 ? 28 : 55;
    const score =
      priority +
      urgency -
      rotationPenalty +
      stableJitter(event.id, now) +
      (typeof event.schedulerPriorityAdjustment === "number"
        ? event.schedulerPriorityAdjustment
        : 0) +
      (candidate.schedulerAdjustment ?? 0);
    scored.push({ candidate, score, source, queueAge });
  }
  scored.sort(
    (a, b) =>
      b.score - a.score ||
      b.queueAge - a.queueAge ||
      a.candidate.event.id.localeCompare(b.candidate.event.id),
  );
  const selected = scored[0];
  if (!selected) return undefined;
  schedule.lastSelection = {
    eventId: selected.candidate.event.id,
    source: selected.source,
    month: now,
    score: selected.score,
  };
  return selected.candidate;
}

/** MajorEventScheduler.MarkResolved. */
export function schedulerMarkResolved(
  state: GameState,
  event: GameEvent,
  source: EventSource,
): void {
  const schedule = ensureScheduler(state);
  delete schedule.pending[event.id];
  schedule.lastResolved = {
    eventId: event.id,
    source: schedulerSource(event, source),
    month: state.time.absoluteMonth,
  };
  if (event.isCareerMajorEvent === true || event.isLifeStatusMajorEvent === true) {
    schedule.lastWorldStatusMajorMonth = state.time.absoluteMonth;
  }
}

/* ------------------------------------------------------------------ */
/* NPC pools (NpcEventService)                                         */
/* ------------------------------------------------------------------ */

export function usesMajorSlot(event: GameEvent): boolean {
  if (event.occupiesMajorSlot !== undefined) return event.occupiesMajorSlot === true;
  return ["STORY", "DEEP", "FINAL", "CROSS"].includes(event.type ?? "");
}

export function npcEventCompleted(state: GameState, event: GameEvent): boolean {
  for (const npcId of asArray<string>(event.npcIds)) {
    if (state.npcRelations[npcId]?.completedEvents.includes(event.id)) return true;
  }
  return event.repeatable !== true && state.triggeredEvents[event.id] !== undefined;
}

function npcEventPending(state: GameState, event: GameEvent): boolean {
  return asArray<string>(event.npcIds).some((npcId) =>
    state.npcRelations[npcId]?.pendingEvents.includes(event.id),
  );
}

function passesStableChance(
  state: GameState,
  event: GameEvent,
  contextId: string,
): boolean {
  const chance = event.chancePercent as number | undefined;
  if (typeof chance !== "number") return true;
  let hash = state.time.absoluteMonth * 97;
  const seed = `${contextId}:${event.id}`;
  for (let i = 0; i < seed.length; i++) {
    hash = (hash * 33 + seed.charCodeAt(i)) % 10007;
  }
  return (hash % 100) + 1 <= Math.max(0, Math.min(100, chance));
}

export function passesRepeatSchedule(
  state: GameState,
  event: GameEvent,
  contextId: string,
): boolean {
  if (event.repeatable !== true) return true;
  const last = state.triggeredEvents[event.id]?.lastMonth;
  const cooldown =
    typeof event.cooldownMonths === "number" ? event.cooldownMonths : 6;
  if (last !== undefined && state.time.absoluteMonth - last < cooldown) return false;
  return passesStableChance(state, event, contextId);
}

function rotationEventAvailable(
  state: GameState,
  content: ContentPack,
  event: GameEvent,
): boolean {
  const poolId = event.rotationPoolId as string | undefined;
  if (!poolId) return true;
  state.npcEventRotationPools = state.npcEventRotationPools ?? {};
  const pool = (state.npcEventRotationPools[poolId] ??= {
    usedEventIds: [],
    cycle: 1,
  });
  const configured = content.npcEvents.filter((e) => e.rotationPoolId === poolId);
  if (configured.length > 0 && configured.every((e) => pool.usedEventIds.includes(e.id))) {
    pool.usedEventIds = [];
    pool.cycle += 1;
  }
  return !pool.usedEventIds.includes(event.id);
}

/** NpcEventService.QueueDueEvents: major-slot events enter the queue. */
export function queueDueNpcEvents(state: GameState, content: ContentPack): string[] {
  const now = state.time.absoluteMonth;
  state.npcEventQueuedMonths = state.npcEventQueuedMonths ?? {};
  const queued: string[] = [];
  for (const event of content.npcEvents) {
    if (event.systemFlavour === true || event.systemTriggered === true) continue;
    if (!usesMajorSlot(event)) continue;
    const alreadyPending = npcEventPending(state, event);
    const earliest =
      (event.earliestMonth as number | undefined) ??
      (event.preferredMonth as number | undefined) ??
      1;
    const preferred = (event.preferredMonth as number | undefined) ?? earliest;
    const expire = event.expireMonth ?? preferred;
    const due =
      now >= earliest &&
      (event.canDefer === true || now === preferred);
    if (
      !npcEventCompleted(state, event) &&
      (alreadyPending || (due && now <= expire)) &&
      npcConditionsMet(state, content, event)
    ) {
      for (const npcId of asArray<string>(event.npcIds)) {
        const relation = ensureNpcRelation(state, npcId);
        if (!relation.completedEvents.includes(event.id) &&
            !relation.pendingEvents.includes(event.id)) {
          relation.pendingEvents.push(event.id);
        }
      }
      state.npcEventQueuedMonths[event.id] ??= now;
      queued.push(event.id);
    }
  }
  return queued;
}

/** NpcInterestService.EventScoreBonus (primary 18 / cross 10). */
export function interestScoreBonus(state: GameState, event: GameEvent): number {
  const meta = engineMeta(state);
  const npcId = meta.interestNpcId;
  if (!npcId) return 0;
  if (meta.interestSelectedAtMonth !== undefined &&
      state.time.absoluteMonth <= meta.interestSelectedAtMonth) return 0;
  if (!asArray<string>(event.npcIds).includes(npcId)) return 0;
  return event.type === "CROSS" || primaryNpcId(event) !== npcId ? 10 : 18;
}

export function interestGuaranteeDue(state: GameState): boolean {
  const meta = engineMeta(state);
  return (
    meta.interestNpcId !== undefined &&
    meta.interestGuaranteePending === true &&
    state.time.absoluteMonth >= (meta.interestGuaranteeEligibleMonth ?? Infinity)
  );
}

function recentNpcRotationPenalty(state: GameState, npcId?: string): number {
  if (!npcId) return 0;
  const now = state.time.absoluteMonth;
  const history = engineMeta(state).responseHistory ?? [];
  let appearances = 0;
  let appearedLastMonth = false;
  for (let i = history.length - 1; i >= 0; i--) {
    const entry = history[i]!;
    const age = now - entry.month;
    if (age > 4) break;
    if (entry.category === "npc" && age >= 1 && entry.npcIds?.includes(npcId)) {
      appearances += 1;
      if (age === 1) appearedLastMonth = true;
    }
  }
  if (appearances === 0) return 0;
  let penalty = appearances * 18;
  if (appearedLastMonth) penalty += 32;
  if (appearances >= 2) penalty += (appearances - 1) * 40;
  return penalty;
}

interface ScoredEvent {
  event: GameEvent;
  score: number;
  queuedMonth: number;
}

/** NpcEventService.StoryCandidates (STORY/CROSS/DEEP/FINAL queue). */
function storyCandidates(
  state: GameState,
  content: ContentPack,
  focusedNpcId?: string,
): ScoredEvent[] {
  queueDueNpcEvents(state, content);
  const now = state.time.absoluteMonth;
  const candidates: ScoredEvent[] = [];
  for (const event of content.npcEvents) {
    if (event.systemTriggered === true) continue;
    if (!usesMajorSlot(event)) continue;
    if (!npcEventPending(state, event)) continue;
    if (npcEventCompleted(state, event)) continue;
    if (focusedNpcId && !asArray<string>(event.npcIds).includes(focusedNpcId)) {
      continue;
    }
    if (!npcConditionsMet(state, content, event)) continue;
    if (!passesRepeatSchedule(state, event, "monthly")) continue;
    const queuedMonth = state.npcEventQueuedMonths?.[event.id] ?? now;
    const expire = event.expireMonth ?? Infinity;
    let urgency = Math.max(0, now - queuedMonth) * 10;
    if (now >= expire) urgency += 100;
    candidates.push({
      event,
      score:
        (event.priority ?? 0) +
        urgency -
        recentNpcRotationPenalty(state, primaryNpcId(event)) +
        interestScoreBonus(state, event) +
        selectionJitter(event.id, now, "monthly"),
      queuedMonth,
    });
  }
  candidates.sort(
    (a, b) =>
      b.score - a.score ||
      a.queuedMonth - b.queuedMonth ||
      a.event.id.localeCompare(b.event.id),
  );
  return candidates;
}

function ensureIntroSchedule(state: GameState) {
  state.npcIntroductionSchedule = state.npcIntroductionSchedule ?? {
    eligibleMonths: 0,
    cooldownMonths: 2,
    pityMonths: 4,
    chancePercent: 35,
  };
  const schedule = state.npcIntroductionSchedule;
  schedule.eligibleMonths = schedule.eligibleMonths ?? 0;
  schedule.cooldownMonths = schedule.cooldownMonths ?? 2;
  schedule.pityMonths = schedule.pityMonths ?? 4;
  schedule.chancePercent = schedule.chancePercent ?? 35;
  return schedule;
}

function introducedNpcCount(state: GameState): number {
  return Object.values(state.npcRelations).filter(
    (r) => r.introCompleted && !r.permanentlyGone,
  ).length;
}

function hasMidStageNpc(state: GameState): boolean {
  return Object.values(state.npcRelations).some(
    (r) =>
      r.introCompleted &&
      !r.permanentlyGone &&
      (r.interactionCount >= 3 || r.trust >= 15 || r.storyStage >= 1),
  );
}

function isLinkedIntroduction(state: GameState, event: GameEvent): boolean {
  if (event.linkedIntroduction === true) return true;
  const npcIds = asArray<string>(event.npcIds);
  if (npcIds.length < 2) return false;
  if (!state.npcRelations[npcIds[0]!]?.introCompleted) return false;
  return npcIds
    .slice(1)
    .some((npcId) => !state.npcRelations[npcId]?.introCompleted);
}

/** NpcEventService.SelectIntroductionEvent (location-agnostic). */
function selectIntroductionEvent(
  state: GameState,
  content: ContentPack,
  rng: Rng,
): { event: GameEvent; adjustment: number } | undefined {
  const now = state.time.absoluteMonth;
  const schedule = ensureIntroSchedule(state);
  let available = content.npcEvents.filter((event) => {
    if (event.type !== "INTRO" || event.systemTriggered === true) return false;
    const earliest =
      (event.earliestMonth as number | undefined) ??
      (event.preferredMonth as number | undefined) ??
      1;
    const expire = event.expireMonth ?? Infinity;
    return (
      now >= earliest &&
      now <= expire &&
      !npcEventCompleted(state, event) &&
      npcConditionsMet(state, content, event)
    );
  });
  if (available.length === 0) {
    schedule.pendingIntroEventId = undefined;
    return undefined;
  }
  available.sort((a, b) => (b.priority ?? 0) - (a.priority ?? 0));
  const pending = available.find((e) => e.id === schedule.pendingIntroEventId);
  if (pending) return { event: pending, adjustment: 18 };

  if (introducedNpcCount(state) === 0) {
    const opening = available.filter((e) => e.openingCandidate === true);
    if (opening.length === 0) return undefined;
    const selected = rng.pick(opening);
    schedule.pendingIntroEventId = selected.id;
    return { event: selected, adjustment: 40 };
  }
  for (const event of available) {
    if (isLinkedIntroduction(state, event)) {
      schedule.pendingIntroEventId = event.id;
      return { event, adjustment: 28 };
    }
  }
  if (!hasMidStageNpc(state)) {
    available = available.filter((e) => e.bypassMidStageGate === true);
    if (available.length === 0) return undefined;
  }
  if (
    schedule.lastIntroMonth !== undefined &&
    now - schedule.lastIntroMonth <= schedule.cooldownMonths
  ) {
    return undefined;
  }
  if (schedule.lastEligibilityMonth !== now) {
    schedule.lastEligibilityMonth = now;
    schedule.eligibleMonths += 1;
    schedule.lastRoll = rng.int(1, 100);
  }
  const unlocked =
    schedule.eligibleMonths >= schedule.pityMonths ||
    (schedule.lastRoll ?? 100) <= schedule.chancePercent;
  if (!unlocked) return undefined;
  schedule.pendingIntroEventId = available[0]!.id;
  return { event: available[0]!, adjustment: 8 };
}

/** NpcEventService.SelectSystemEvent. */
export function selectSystemNpcEvent(
  state: GameState,
  content: ContentPack,
): GameEvent | undefined {
  queueDueNpcEvents(state, content);
  const now = state.time.absoluteMonth;
  const candidates: ScoredEvent[] = [];
  for (const event of content.npcEvents) {
    if (event.systemTriggered !== true) continue;
    const earliest =
      (event.earliestMonth as number | undefined) ??
      (event.preferredMonth as number | undefined) ??
      1;
    const expire = event.expireMonth ?? 2400;
    const pending = npcEventPending(state, event);
    const pendingOrIntro =
      event.type === "INTRO" ||
      event.repeatable === true ||
      event.systemFlavour === true ||
      pending;
    const conditionsSatisfied =
      npcConditionsMet(state, content, event) ||
      (pending && event.retainPendingWhenConditionsChange === true);
    if (
      now >= earliest &&
      now <= expire &&
      pendingOrIntro &&
      !npcEventCompleted(state, event) &&
      conditionsSatisfied &&
      passesRepeatSchedule(state, event, "system")
    ) {
      const preferred = (event.preferredMonth as number | undefined) ?? earliest;
      const urgency =
        event.repeatable === true ? 0 : Math.max(0, now - preferred) * 8;
      candidates.push({
        event,
        score: (event.priority ?? 0) + urgency,
        queuedMonth: earliest,
      });
    }
  }
  candidates.sort(
    (a, b) => b.score - a.score || a.event.id.localeCompare(b.event.id),
  );
  return candidates[0]?.event;
}

/** NpcEventService.SelectFormerLoverEvent (monthly). */
function selectFormerLoverEvent(
  state: GameState,
  content: ContentPack,
): GameEvent | undefined {
  const candidates = content.npcEvents.filter((event) => {
    if (event.formerLoverEvent !== true) return false;
    if (event.trigger === "LOCATION_VISIT") return false;
    if (
      event.repeatable === true &&
      state.triggeredEvents[event.id] !== undefined
    ) {
      return false;
    }
    return (
      (event.repeatable === true || !npcEventCompleted(state, event)) &&
      passesRepeatSchedule(state, event, "monthly") &&
      npcConditionsMet(state, content, event)
    );
  });
  if (candidates.length === 0) return undefined;
  candidates.sort(
    (a, b) => (b.priority ?? 0) - (a.priority ?? 0) || a.id.localeCompare(b.id),
  );
  let hash = state.time.absoluteMonth * 17;
  for (const ch of "monthly") hash = (hash * 33 + ch.charCodeAt(0)) % 9973;
  return candidates[hash % candidates.length];
}

/** NpcEventService.SelectLocationEvent minor pool (COMMON/RELATIONSHIP). */
function selectCommonEvent(
  state: GameState,
  content: ContentPack,
  focusedNpcId?: string,
): GameEvent | undefined {
  const now = state.time.absoluteMonth;
  const typePriority: Record<string, number> = {
    INTRO: 5,
    STORY: 4,
    DEEP: 4,
    FINAL: 4,
    CROSS: 3,
    COMMON: 2,
  };
  const candidates = content.npcEvents.filter((event) => {
    if (event.systemTriggered === true || event.type === "INTRO") return false;
    if (usesMajorSlot(event)) return false;
    if (focusedNpcId && !asArray<string>(event.npcIds).includes(focusedNpcId)) {
      return false;
    }
    const earliest =
      (event.earliestMonth as number | undefined) ??
      (event.preferredMonth as number | undefined) ??
      1;
    if (now < earliest || now > (event.expireMonth ?? Infinity)) return false;
    return (
      npcConditionsMet(state, content, event) &&
      (event.repeatable === true || !npcEventCompleted(state, event)) &&
      (event.relationshipPostRotation === true ||
        event.repeatable !== true ||
        state.triggeredEvents[event.id] === undefined) &&
      rotationEventAvailable(state, content, event) &&
      passesRepeatSchedule(state, event, "monthly")
    );
  });
  const score = (event: GameEvent): number =>
    (typePriority[event.type ?? ""] ?? 0) * 1000 +
    Math.floor(
      ((event.priority ?? 0) * 20 + 24) *
        (interestScoreBonus(state, event) > 0 ? 1.75 : 1) +
        0.5,
    ) +
    selectionJitter(event.id, now, "monthly");
  candidates.sort((a, b) => score(b) - score(a) || a.id.localeCompare(b.id));
  return candidates[0];
}

/**
 * NpcEventService.SelectMonthlyEvent: focused guarantee -> intro ->
 * story queue -> former lover -> common. Returns the one NPC candidate
 * that enters MajorEventScheduler competition.
 */
export function selectMonthlyNpcEvent(
  state: GameState,
  content: ContentPack,
  rng: Rng,
): { event: GameEvent; adjustment: number } | undefined {
  const meta = engineMeta(state);
  if (interestGuaranteeDue(state) && meta.interestNpcId) {
    const focusedStory = storyCandidates(state, content, meta.interestNpcId)[0];
    if (focusedStory) {
      return {
        event: focusedStory.event,
        adjustment: interestScoreBonus(state, focusedStory.event) + 1000,
      };
    }
    const focusedCommon = selectCommonEvent(state, content, meta.interestNpcId);
    if (focusedCommon) {
      return {
        event: focusedCommon,
        adjustment: interestScoreBonus(state, focusedCommon) + 1000,
      };
    }
  }
  const intro = selectIntroductionEvent(state, content, rng);
  if (intro) {
    return {
      event: intro.event,
      adjustment: intro.adjustment + interestScoreBonus(state, intro.event),
    };
  }
  const story = storyCandidates(state, content)[0];
  if (story) {
    return { event: story.event, adjustment: interestScoreBonus(state, story.event) };
  }
  const former = selectFormerLoverEvent(state, content);
  if (former) {
    return { event: former, adjustment: interestScoreBonus(state, former) };
  }
  const common = selectCommonEvent(state, content);
  if (common) {
    return { event: common, adjustment: interestScoreBonus(state, common) };
  }
  return undefined;
}

/** ResolveEvent bookkeeping for intro schedule / rotation / guarantee. */
export function npcEventResolved(state: GameState, event: GameEvent): void {
  const now = state.time.absoluteMonth;
  if (state.npcEventQueuedMonths) delete state.npcEventQueuedMonths[event.id];
  const poolId = event.rotationPoolId as string | undefined;
  if (poolId) {
    state.npcEventRotationPools = state.npcEventRotationPools ?? {};
    const pool = (state.npcEventRotationPools[poolId] ??= {
      usedEventIds: [],
      cycle: 1,
    });
    if (!pool.usedEventIds.includes(event.id)) pool.usedEventIds.push(event.id);
  }
  if (event.type === "INTRO") {
    const schedule = ensureIntroSchedule(state);
    schedule.lastIntroMonth = now;
    schedule.lastIntroEventId = event.id;
    schedule.pendingIntroEventId = undefined;
    schedule.eligibleMonths = 0;
    schedule.lastEligibilityMonth = undefined;
    schedule.lastRoll = undefined;
  }
  const meta = engineMeta(state);
  if (
    interestGuaranteeDue(state) &&
    meta.interestNpcId &&
    asArray<string>(event.npcIds).includes(meta.interestNpcId)
  ) {
    const relation = state.npcRelations[meta.interestNpcId];
    const stable =
      relation?.relationshipResult === "BEST_FRIEND" ||
      relation?.relationshipResult === "LOVER";
    meta.interestGuaranteePending = stable;
    meta.interestGuaranteeEligibleMonth = stable ? now + 3 : undefined;
    meta.interestLastGuaranteedMonth = now;
  }
}

/* ------------------------------------------------------------------ */
/* CareerMajor / LifeStatusMajor candidates                            */
/* ------------------------------------------------------------------ */

const MAJOR_CHECK_CHANCE = 30;
const MAJOR_PITY_CHECKS = 4;

function hasRelevantAnomaly(state: GameState, parts?: Set<string>): boolean {
  return Object.entries(state.activeAnomalies).some(
    ([partId, anomaly]) => (!parts || parts.has(partId)) && anomaly.level > 0,
  );
}

function extraConditionMet(state: GameState, condition: unknown): boolean {
  if (condition === undefined || condition === null) return true;
  if (condition === "body_growth") {
    return state.playerStats.muscleMass >= 25 || state.playerStats.strength >= 25;
  }
  if (condition === "lower_or_waist_anomaly") {
    return hasRelevantAnomaly(state, new Set(["knee", "waist"]));
  }
  if (condition === "any_anomaly") return hasRelevantAnomaly(state);
  return false;
}

function careerMajorEligible(
  state: GameState,
  event: GameEvent,
): boolean {
  const progress = ensureCareerMajor(state);
  let tenureUnlocked =
    progress.monthsInCurrentJob >= ((event.minCareerMonths as number) ?? 0);
  if (
    event.earlyExtraTrigger !== undefined &&
    extraConditionMet(state, event.earlyExtraTrigger)
  ) {
    tenureUnlocked = true;
  }
  return (
    event.jobKey === progress.currentJobKey &&
    tenureUnlocked &&
    !progress.completedEventIds.includes(event.id) &&
    extraConditionMet(state, event.extraTrigger)
  );
}

/** CareerMajorEventService.SelectCandidate. */
export function selectCareerMajorCandidate(
  state: GameState,
  content: ContentPack,
  rng: Rng,
): GameEvent | undefined {
  if (state.employmentStatus === "unemployed") return undefined;
  const progress = ensureCareerMajor(state);
  if (!progress.currentJobKey) return undefined;
  if (!worldStatusMajorReady(state)) return undefined;
  if (progress.reservedEventId) {
    const reserved = content.careerMajorEvents.find(
      (e) => e.id === progress.reservedEventId,
    );
    if (reserved && careerMajorEligible(state, reserved)) return reserved;
    cancelSchedulerPending(state, progress.reservedEventId);
    progress.reservedEventId = undefined;
  }
  const now = state.time.absoluteMonth;
  if (
    progress.lastResolvedMonth !== undefined &&
    now - progress.lastResolvedMonth < 12
  ) {
    return undefined;
  }
  const candidates = content.careerMajorEvents.filter((event) =>
    careerMajorEligible(state, event),
  );
  if (candidates.length === 0) return undefined;
  if (progress.lastCheckMonth !== now) {
    progress.lastCheckMonth = now;
    progress.eligibleCheckCount += 1;
    progress.lastRoll = rng.int(1, 100);
  }
  if (
    progress.eligibleCheckCount < MAJOR_PITY_CHECKS &&
    (progress.lastRoll ?? 100) > MAJOR_CHECK_CHANCE
  ) {
    return undefined;
  }
  const weight = (event: GameEvent): number => {
    const elapsed = Math.max(
      0,
      progress.monthsInCurrentJob - ((event.minCareerMonths as number) ?? 0),
    );
    let w = elapsed <= 6 ? 4 : elapsed <= 18 ? 2 : 1;
    if (event.extraTrigger !== undefined) w += 3;
    return w;
  };
  const selected = rng.weighted(candidates, weight);
  progress.reservedEventId = selected.id;
  return selected;
}

export function resolveCareerMajor(state: GameState, event: GameEvent): void {
  if (event.isCareerMajorEvent !== true) return;
  const progress = ensureCareerMajor(state);
  if (!progress.completedEventIds.includes(event.id)) {
    progress.completedEventIds.push(event.id);
  }
  progress.reservedEventId = undefined;
  progress.lastResolvedMonth = state.time.absoluteMonth;
  progress.eligibleCheckCount = 0;
  progress.lastCheckMonth = undefined;
  progress.lastRoll = undefined;
}

function lifeMajorAgeEligible(state: GameState, event: GameEvent): boolean {
  const adultOnly =
    event.adultOnly === true ||
    event.requiredStatus === "married" ||
    event.requiredStatus === "divorced";
  return !adultOnly || !isHighSchoolStudent(state);
}

function lifeMajorEligible(state: GameState, event: GameEvent): boolean {
  const progress = ensureLifeMajor(state);
  const dimension = event.dimension as string;
  const dim = progress.dimensions[dimension];
  if (!dim) return false;
  return (
    lifeMajorAgeEligible(state, event) &&
    currentLifeStatus(state, dimension) === event.requiredStatus &&
    (event.requiredCareStatus === undefined ||
      currentLifeStatus(state, "care") === event.requiredCareStatus) &&
    (event.requiredNoChildPlan !== true ||
      progress.familyPlanning?.status !== "WAITING") &&
    dim.monthsInStatus >= ((event.minStatusMonths as number) ?? 0) &&
    !progress.completedEventIds.includes(event.id)
  );
}

/** LifeStatusMajorEventService.SelectCandidate. */
export function selectLifeMajorCandidate(
  state: GameState,
  content: ContentPack,
  rng: Rng,
): GameEvent | undefined {
  const progress = ensureLifeMajor(state);
  if (!worldStatusMajorReady(state)) return undefined;
  if (progress.reservedEventId) {
    const reserved = content.lifeMajorEvents.find(
      (e) => e.id === progress.reservedEventId,
    );
    if (reserved && lifeMajorEligible(state, reserved)) return reserved;
    cancelSchedulerPending(state, progress.reservedEventId);
    progress.reservedEventId = undefined;
  }
  const now = state.time.absoluteMonth;
  if (
    progress.lastResolvedMonth !== undefined &&
    now - progress.lastResolvedMonth < 12
  ) {
    return undefined;
  }
  const candidates = content.lifeMajorEvents.filter((event) => {
    if (!lifeMajorEligible(state, event)) return false;
    const dim = progress.dimensions[event.dimension as string]!;
    return (
      dim.lastResolvedMonth === undefined ||
      now - dim.lastResolvedMonth >= 24
    );
  });
  if (candidates.length === 0) return undefined;
  if (progress.lastCheckMonth !== now) {
    progress.lastCheckMonth = now;
    progress.eligibleCheckCount += 1;
    progress.lastRoll = rng.int(1, 100);
  }
  if (
    progress.eligibleCheckCount < MAJOR_PITY_CHECKS &&
    (progress.lastRoll ?? 100) > MAJOR_CHECK_CHANCE
  ) {
    return undefined;
  }
  const familyPlanning = candidates.find((e) => e.familyPlanningEvent === true);
  const weight = (event: GameEvent): number => {
    const dim = progress.dimensions[event.dimension as string]!;
    const elapsed = Math.max(
      0,
      dim.monthsInStatus - ((event.minStatusMonths as number) ?? 0),
    );
    return elapsed <= 6 ? 4 : elapsed <= 18 ? 2 : 1;
  };
  const selected = familyPlanning ?? rng.weighted(candidates, weight);
  progress.reservedEventId = selected.id;
  return selected;
}

export function resolveLifeMajor(state: GameState, event: GameEvent): void {
  if (event.isLifeStatusMajorEvent !== true) return;
  const progress = ensureLifeMajor(state);
  const now = state.time.absoluteMonth;
  if (!progress.completedEventIds.includes(event.id)) {
    progress.completedEventIds.push(event.id);
  }
  progress.reservedEventId = undefined;
  progress.lastResolvedMonth = now;
  progress.eligibleCheckCount = 0;
  progress.lastCheckMonth = undefined;
  progress.lastRoll = undefined;
  const dim = progress.dimensions[event.dimension as string];
  if (dim) dim.lastResolvedMonth = now;
}
