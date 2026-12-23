import {
  ensureNpcRelation,
  highestAnomalyLevel,
  type GameEvent,
  type GameState,
  type NpcRelation,
} from "../domain/index.js";
import { asArray } from "./content.js";
import { NPC_IDS, type ContentPack } from "./types.js";

/**
 * Dict-style NPC event conditions (NpcEventService.ConditionsMet in Lua),
 * full cast, original values (phase 2: the jam halving of
 * minMonthsSinceIntroduction is rolled back).
 *
 * Remaining degradations, each tied to a later phase:
 * - requiredTrainingLocationCondition / requiredLocationHandledVisits
 *   pass until training locations land (phase 3); the unlock events they
 *   gate stay reachable so chains do not dead-end.
 * - requiredBodyAgentGuideCompleted passes once jing_tai is introduced
 *   (BodyAgent guide is phase 5); requiredBodyAgentReader checks the flag
 *   the engine sets when UNLOCK_BODY_AGENT_READER fires.
 * - Former-lover encounter rolls are phase 7; stage/cooldown/exit gates
 *   are enforced here.
 * Location availability (NpcEncounterService.CanAppear) is phase 3: the
 * monthly slot is location-agnostic until training locations exist, so
 * venue NPCs intro through the monthly intro pool instead of a visit.
 */

const NPC_SET = new Set<string>(NPC_IDS);

export function isJamNpc(npcId: string): boolean {
  return NPC_SET.has(npcId);
}
export const isNpc = isJamNpc;

/** True when the event can never fire because a non-cast NPC participates. */
export function blockedByOutsideParticipant(event: GameEvent): boolean {
  return asArray<string>(event.npcIds).some((id) => !NPC_SET.has(id));
}

/** Lua PrimaryState: conditionNpcId or npcIds[1]. */
export function primaryNpcId(event: GameEvent): string | undefined {
  const conditionNpcId = event.conditionNpcId as string | undefined;
  return conditionNpcId ?? asArray<string>(event.npcIds)[0];
}

function relationOrUndefined(
  state: GameState,
  npcId: string,
): NpcRelation | undefined {
  return state.npcRelations?.[npcId];
}

function isIntroduced(state: GameState, npcId: string): boolean {
  return relationOrUndefined(state, npcId)?.introCompleted === true;
}

function isAvailable(state: GameState, npcId: string): boolean {
  const relation = relationOrUndefined(state, npcId);
  if (!relation) return false;
  if (relation.permanentlyGone) return false;
  if (relation.isActive === false) return false;
  if (relation.temporarilyUnavailable) {
    return (
      relation.unavailableUntilMonth !== undefined &&
      state.time.absoluteMonth > relation.unavailableUntilMonth
    );
  }
  return true;
}

/** Month a global (npcCompletedEvents) event completed, if it has. */
function globalEventMonth(
  state: GameState,
  eventId: string,
): number | undefined {
  return state.triggeredEvents?.[eventId]?.lastMonth;
}

function formerLoverAccessAllowed(state: GameState, event: GameEvent): boolean {
  let hasActiveFormer = false;
  let hasInactiveFormer = false;
  const now = state.time.absoluteMonth;
  for (const npcId of asArray<string>(event.npcIds)) {
    const relation = relationOrUndefined(state, npcId);
    if (relation?.relationshipResult === "FORMER_LOVER") {
      if (relation.isActive === false || relation.permanentlyGone) {
        hasInactiveFormer = true;
        if (event.postExitEvent !== true) return false;
      } else {
        hasActiveFormer = true;
        if (event.formerLoverEvent !== true) return false;
        const stage = event.formerLoverStage as string | undefined;
        if (stage && relation.formerLoverStage !== stage) return false;
        const cooldown =
          typeof event.formerLoverCooldownMonths === "number"
            ? event.formerLoverCooldownMonths
            : 0;
        if (
          relation.lastFormerLoverEventMonth !== undefined &&
          now - relation.lastFormerLoverEventMonth < cooldown
        ) {
          return false;
        }
      }
    }
  }
  if (event.formerLoverEvent === true && !hasActiveFormer) return false;
  if (event.postExitEvent === true && !hasInactiveFormer) return false;
  return true;
}

export function npcConditionsMet(
  state: GameState,
  content: ContentPack,
  event: GameEvent,
): boolean {
  void content;
  if (blockedByOutsideParticipant(event)) return false;
  const conditions = (event.conditions ?? {}) as Record<string, unknown>;
  const now = state.time.absoluteMonth;
  const primaryId = primaryNpcId(event);
  if (!primaryId || !NPC_SET.has(primaryId)) return false;
  const primary = ensureNpcRelation(state, primaryId);
  const isIntro = event.type === "INTRO";

  // Cut-system gates, degraded as documented in the header.
  if (conditions.requiredBodyAgentGuideCompleted) {
    if (!isIntroduced(state, "jing_tai")) return false;
  }
  if (conditions.requiredBodyAgentReader) {
    const readerId = String(conditions.requiredBodyAgentReader);
    const reader = relationOrUndefined(state, readerId);
    if (!reader?.flags?.body_agent_reader) return false;
  }
  // requiredTrainingLocationCondition / requiredLocationHandledVisits:
  // always pass until training locations land (phase 3).

  const identityCategory = state.identity?.category;
  if (conditions.requiredIdentityCategories !== undefined) {
    if (!asArray<string>(conditions.requiredIdentityCategories).includes(identityCategory)) {
      return false;
    }
  }
  for (const category of asArray<string>(conditions.excludedIdentityCategories)) {
    if (category === identityCategory) return false;
  }

  const noContactUntil = primary.flags?.no_contact_until_month as unknown;
  if (typeof noContactUntil === "number" && now < noContactUntil) return false;
  if (
    event.ignoreLocationAvailability !== true &&
    (primary.permanentlyGone ||
      (primary.temporarilyUnavailable &&
        !(
          primary.unavailableUntilMonth !== undefined &&
          now > primary.unavailableUntilMonth
        )))
  ) {
    return false;
  }

  if (
    conditions.introCompleted !== undefined &&
    primary.introCompleted !== conditions.introCompleted
  ) {
    return false;
  }
  for (const npcId of asArray<string>(conditions.requiredIntroducedNpcIds)) {
    if (!isIntroduced(state, npcId)) return false;
  }
  for (const npcId of asArray<string>(conditions.requiredAvailableNpcIds)) {
    if (!isAvailable(state, npcId)) return false;
  }
  for (const npcId of asArray<string>(conditions.requiredUnintroducedNpcIds)) {
    if (isIntroduced(state, npcId)) return false;
  }
  for (const eventId of asArray<string>(conditions.requiredGlobalEvents)) {
    if (globalEventMonth(state, eventId) === undefined) return false;
  }
  if (conditions.requiredAnyGlobalEvents !== undefined) {
    const any = asArray<string>(conditions.requiredAnyGlobalEvents).some(
      (eventId) => globalEventMonth(state, eventId) !== undefined,
    );
    if (!any) return false;
  }
  if (conditions.minMonthsSinceGlobalEvent !== undefined) {
    const req = conditions.minMonthsSinceGlobalEvent as {
      eventId: string;
      months?: number;
    };
    const month = globalEventMonth(state, req.eventId);
    if (month === undefined || now - month < (req.months ?? 0)) return false;
  }
  if (conditions.minMonthsSinceAnyGlobalEvent !== undefined) {
    const req = conditions.minMonthsSinceAnyGlobalEvent as {
      eventIds?: string[];
      months?: number;
    };
    const eligible = asArray<string>(req.eventIds).some((eventId) => {
      const month = globalEventMonth(state, eventId);
      return month !== undefined && now - month >= (req.months ?? 0);
    });
    if (!eligible) return false;
  }
  if (conditions.noActiveAnomalies && Object.keys(state.activeAnomalies).length > 0) {
    return false;
  }
  if (conditions.minMonthsSinceNpcFlag !== undefined) {
    const req = conditions.minMonthsSinceNpcFlag as { key: string; months?: number };
    const recorded = primary.flags?.[req.key] as unknown;
    if (typeof recorded !== "number" || now - recorded < (req.months ?? 0)) {
      return false;
    }
  }
  if (typeof conditions.minMonthsSinceIntroduction === "number") {
    // Original value (jam halving rolled back, phase 2).
    if (
      primary.introducedMonth === undefined ||
      now - primary.introducedMonth < conditions.minMonthsSinceIntroduction
    ) {
      return false;
    }
  }
  if (
    typeof conditions.minMonthsSinceLastSeen === "number" &&
    (primary.monthsSinceLastSeen ?? 0) < conditions.minMonthsSinceLastSeen
  ) {
    return false;
  }
  // Non-intro participants must be introduced (Lua ConditionsMet), except
  // foreshadow events and awareness reveals handled by the event itself.
  if (!isIntro && event.foreshadowOnly !== true) {
    const reveals = (event.awarenessReveals ?? {}) as Record<string, unknown>;
    for (const npcId of asArray<string>(event.npcIds)) {
      if (!isIntroduced(state, npcId) && reveals[npcId] === undefined) {
        return false;
      }
    }
  }
  if (!formerLoverAccessAllowed(state, event)) return false;
  if (conditions.discoveredNpc && !primary.discovered) return false;
  if (typeof conditions.minTrust === "number" && primary.trust < conditions.minTrust) {
    return false;
  }
  if (typeof conditions.maxTrust === "number" && primary.trust > conditions.maxTrust) {
    return false;
  }
  if (
    typeof conditions.minInteractions === "number" &&
    primary.interactionCount < conditions.minInteractions
  ) {
    return false;
  }
  if (
    typeof conditions.minStoryStage === "number" &&
    primary.storyStage < conditions.minStoryStage
  ) {
    return false;
  }
  if (
    conditions.requiredCurrentState !== undefined &&
    primary.currentState !== conditions.requiredCurrentState
  ) {
    return false;
  }
  if (
    conditions.requiredRelationshipResult !== undefined &&
    primary.relationshipResult !== conditions.requiredRelationshipResult
  ) {
    return false;
  }
  if (conditions.requiredAnyRelationshipResults !== undefined) {
    const any = asArray<string>(conditions.requiredAnyRelationshipResults).includes(
      primary.relationshipResult ?? "",
    );
    if (!any) return false;
  }
  if (conditions.requiredNoRelationshipResult && primary.relationshipResult !== undefined) {
    return false;
  }
  if (conditions.noActiveLover) {
    for (const relation of Object.values(state.npcRelations ?? {})) {
      if (relation.relationshipResult === "LOVER" && relation.isActive !== false) {
        return false;
      }
    }
  }
  const requiredResults = (conditions.requiredNpcRelationshipResults ?? {}) as Record<
    string,
    string
  >;
  for (const [npcId, result] of Object.entries(requiredResults)) {
    if (relationOrUndefined(state, npcId)?.relationshipResult !== result) {
      return false;
    }
  }
  const requiredFlags = (conditions.requiredFlags ?? {}) as Record<string, unknown>;
  for (const [flag, expected] of Object.entries(requiredFlags)) {
    if (primary.flags?.[flag] !== expected) return false;
  }
  const excludedFlags = (conditions.excludedFlags ?? {}) as Record<string, unknown>;
  for (const [flag, expected] of Object.entries(excludedFlags)) {
    if (expected && primary.flags?.[flag] === true) return false;
  }
  const enhancement = state.enhancementSystem ?? {};
  if (conditions.requiredEnhancementUnlocked && enhancement.hiddenVendingUnlocked !== true) {
    return false;
  }
  if (
    typeof conditions.minEnhancementUses === "number" &&
    (enhancement.mysteryDrugUses ?? 0) < conditions.minEnhancementUses
  ) {
    return false;
  }
  if (
    typeof conditions.maxEnhancementUses === "number" &&
    (enhancement.mysteryDrugUses ?? 0) > conditions.maxEnhancementUses
  ) {
    return false;
  }
  if (typeof conditions.minMonthsSinceEnhancementUnlock === "number") {
    if (
      enhancement.unlockedMonth === undefined ||
      now - enhancement.unlockedMonth < conditions.minMonthsSinceEnhancementUnlock
    ) {
      return false;
    }
  }
  const live = state.liveState;
  if (typeof conditions.healthAtLeast === "number" && live.health < conditions.healthAtLeast) {
    return false;
  }
  if (typeof conditions.healthAtMost === "number" && live.health > conditions.healthAtMost) {
    return false;
  }
  if (typeof conditions.energyAtLeast === "number" && live.energy < conditions.energyAtLeast) {
    return false;
  }
  if (typeof conditions.stressAtMost === "number" && live.stress > conditions.stressAtMost) {
    return false;
  }
  if (typeof conditions.anomalyLevelAtLeast === "number") {
    if (highestAnomalyLevel(state) < conditions.anomalyLevelAtLeast) return false;
  }
  for (const eventId of asArray<string>(conditions.requiredEvents)) {
    if (!primary.completedEvents.includes(eventId)) return false;
  }
  if (conditions.requiredAnyEvents !== undefined) {
    const any = asArray<string>(conditions.requiredAnyEvents).some((eventId) =>
      primary.completedEvents.includes(eventId),
    );
    if (!any) return false;
  }
  for (const eventId of asArray<string>(conditions.excludedEvents)) {
    if (primary.completedEvents.includes(eventId)) return false;
  }
  return true;
}
