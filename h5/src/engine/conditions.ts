import {
  ensureNpcRelation,
  highestAnomalyLevel,
  type GameEvent,
  type GameState,
  type NpcRelation,
} from "../domain/index.js";
import { asArray } from "./content.js";
import { JAM_NPC_IDS, type ContentPack } from "./types.js";

/**
 * Dict-style NPC event conditions (NpcEventService.ConditionsMet in Lua),
 * covering every key the extracted jam content uses (validation-report.md).
 *
 * Degradation rules for references to cut systems/NPCs (jam subset is
 * jing_tai/lin_wen/bi_yi/kun_kun/levi/zhou_kai_dan since 2026-12-22;
 * a_ruo/lu_si/hao_tiantian/tang_bo are cut):
 *
 * - An event whose participants (npcIds) include a cut NPC never fires,
 *   with two chain-critical exceptions (see CHAIN_CRITICAL_EXCEPTIONS):
 *   linwen_intro (levi is only the introducer in the text; all effects
 *   target lin_wen) and kunkun_aruo_intro (kun_kun's story chain is gated
 *   on it via requiredEvents; a_ruo effects are no-opped by the engine).
 * - requiredIntroducedNpcIds / requiredAvailableNpcIds naming a cut NPC
 *   fail, except on INTRO events, where the cut introducer is waived
 *   (kunkun_intro/linwen_intro require levi in the full game; the jam gym
 *   introduces them directly). requiredUnintroducedNpcIds naming a cut NPC
 *   pass: cut NPCs are never introduced.
 * - Global events owned by cut NPCs (hao_jing_tai_reveal, aruo_recovery_
 *   thing, ...) are treated as having completed at month 0. This is what
 *   keeps the jing_tai line alive: her INTRO is gated on Hao Tiantian's
 *   departure reveal, which does not exist in the jam build. Cross events
 *   gated on those globals stay locked anyway via their cut-NPC
 *   participant/introduced requirements. minMonthsSince*GlobalEvent then
 *   measures from month 0, which also paces jing_tai's intro to month >= 2
 *   (after her foreshadow card's guaranteed month 3 window opens).
 * - requiredTrainingLocationCondition passes: the training-location unlock
 *   chain is cut and the jam gym is fixed. This keeps bi_yi's story chain
 *   (unlock_climbing/unlock_cycling) from dead-ending; the matching
 *   UNLOCK_TRAINING_LOCATION effects degrade to warned no-ops.
 * - requiredBodyAgentGuideCompleted passes once jing_tai is introduced
 *   (BodyAgentService guide is cut; the meeting event itself is the gate,
 *   via introCompleted/minInteractions/minTrust). requiredBodyAgentReader
 *   checks the flag the engine sets when UNLOCK_BODY_AGENT_READER fires.
 * - requiredNpcRelationshipResults naming a cut NPC fails (their
 *   relationship result can never exist).
 */

const JAM_NPC_SET = new Set<string>(JAM_NPC_IDS);

export function isJamNpc(npcId: string): boolean {
  return JAM_NPC_SET.has(npcId);
}

const CHAIN_CRITICAL_EXCEPTIONS = new Set(["linwen_intro", "kunkun_aruo_intro"]);

/** True when the event can never fire because a cut NPC participates. */
export function blockedByOutsideParticipant(event: GameEvent): boolean {
  if (CHAIN_CRITICAL_EXCEPTIONS.has(event.id)) return false;
  return asArray<string>(event.npcIds).some((id) => !isJamNpc(id));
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
  if (relation.isActive === false || relation.temporarilyUnavailable) {
    return (
      relation.unavailableUntilMonth !== undefined &&
      state.time.absoluteMonth > relation.unavailableUntilMonth
    );
  }
  return true;
}

/** Month a global event completed; cut globals count as month 0. */
function globalEventMonth(
  state: GameState,
  content: ContentPack,
  eventId: string,
): number | undefined {
  const record = state.triggeredEvents?.[eventId];
  if (record) return record.lastMonth;
  // Lua tracks npcCompletedEvents separately from per-NPC completedEvents;
  // jam merges both into triggeredEvents, but accept either source.
  for (const relation of Object.values(state.npcRelations ?? {})) {
    if (relation.completedEvents.includes(eventId)) {
      return state.time.absoluteMonth;
    }
  }
  return content.eventsById.has(eventId) ? undefined : 0;
}

export function npcConditionsMet(
  state: GameState,
  content: ContentPack,
  event: GameEvent,
): boolean {
  if (blockedByOutsideParticipant(event)) return false;
  const conditions = (event.conditions ?? {}) as Record<string, unknown>;
  const now = state.time.absoluteMonth;
  const primaryId = primaryNpcId(event);
  const primary = primaryId ? ensureNpcRelation(state, primaryId) : undefined;
  if (primaryId && !isJamNpc(primaryId)) return false;
  if (!primary) return false;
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
  // requiredTrainingLocationCondition: always passes (fixed jam gym).

  if (
    conditions.introCompleted !== undefined &&
    primary.introCompleted !== conditions.introCompleted
  ) {
    return false;
  }
  for (const npcId of asArray<string>(conditions.requiredIntroducedNpcIds)) {
    if (!isJamNpc(npcId)) {
      if (!isIntro) return false;
      continue; // cut introducer waived for INTRO events
    }
    if (!isIntroduced(state, npcId)) return false;
  }
  for (const npcId of asArray<string>(conditions.requiredAvailableNpcIds)) {
    if (!isJamNpc(npcId)) {
      if (!isIntro) return false;
      continue;
    }
    if (!isAvailable(state, npcId)) return false;
  }
  for (const npcId of asArray<string>(conditions.requiredUnintroducedNpcIds)) {
    if (isJamNpc(npcId) && isIntroduced(state, npcId)) return false;
    // Cut NPCs are never introduced, so they always satisfy this.
  }
  for (const eventId of asArray<string>(conditions.requiredGlobalEvents)) {
    if (globalEventMonth(state, content, eventId) === undefined) return false;
  }
  if (conditions.requiredAnyGlobalEvents !== undefined) {
    const any = asArray<string>(conditions.requiredAnyGlobalEvents).some(
      (eventId) => globalEventMonth(state, content, eventId) !== undefined,
    );
    if (!any) return false;
  }
  if (conditions.minMonthsSinceGlobalEvent !== undefined) {
    const req = conditions.minMonthsSinceGlobalEvent as {
      eventId: string;
      months?: number;
    };
    const month = globalEventMonth(state, content, req.eventId);
    if (month === undefined || now - month < (req.months ?? 0)) return false;
  }
  if (conditions.minMonthsSinceAnyGlobalEvent !== undefined) {
    const req = conditions.minMonthsSinceAnyGlobalEvent as {
      eventIds?: string[];
      months?: number;
    };
    const eligible = asArray<string>(req.eventIds).some((eventId) => {
      const month = globalEventMonth(state, content, eventId);
      return month !== undefined && now - month >= (req.months ?? 0);
    });
    if (!eligible) return false;
  }
  if (typeof conditions.minMonthsSinceIntroduction === "number") {
    // Jam tuning (luo, 2026-12-22): NPC chain pacing halved so a main
    // storyline can complete inside the 24-month jam cap. Difficulty
    // formulas elsewhere stay at original values.
    const requiredMonths = Math.ceil(conditions.minMonthsSinceIntroduction / 2);
    if (
      primary.introducedMonth === undefined ||
      now - primary.introducedMonth < requiredMonths
    ) {
      return false;
    }
  }
  // Non-intro participants must be introduced (Lua ConditionsMet), except
  // foreshadow events and awareness reveals handled by the event itself.
  if (!isIntro && event.foreshadowOnly !== true) {
    const reveals = (event.awarenessReveals ?? {}) as Record<string, unknown>;
    for (const npcId of asArray<string>(event.npcIds)) {
      if (!isJamNpc(npcId)) continue; // chain-critical exception participants
      if (!isIntroduced(state, npcId) && reveals[npcId] === undefined) {
        return false;
      }
    }
  }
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
    conditions.requiredRelationshipResult !== undefined &&
    primary.relationshipResult !== conditions.requiredRelationshipResult
  ) {
    return false;
  }
  const requiredResults = (conditions.requiredNpcRelationshipResults ?? {}) as Record<
    string,
    string
  >;
  for (const [npcId, result] of Object.entries(requiredResults)) {
    if (!isJamNpc(npcId)) return false;
    if (relationOrUndefined(state, npcId)?.relationshipResult !== result) {
      return false;
    }
  }
  const requiredFlags = (conditions.requiredFlags ?? {}) as Record<string, unknown>;
  for (const [flag, expected] of Object.entries(requiredFlags)) {
    if (primary.flags?.[flag] !== expected) return false;
  }
  if (typeof conditions.healthAtMost === "number") {
    if (state.liveState.health > conditions.healthAtMost) return false;
  }
  if (typeof conditions.anomalyLevelAtLeast === "number") {
    if (highestAnomalyLevel(state) < conditions.anomalyLevelAtLeast) return false;
  }
  for (const eventId of asArray<string>(conditions.requiredEvents)) {
    if (!primary.completedEvents.includes(eventId)) return false;
  }
  for (const eventId of asArray<string>(conditions.excludedEvents)) {
    if (primary.completedEvents.includes(eventId)) return false;
  }
  // Levi/Zhou chains (NpcEventService.ConditionsMet): any-of gates.
  if (conditions.requiredAnyEvents !== undefined) {
    const any = asArray<string>(conditions.requiredAnyEvents).some((eventId) =>
      primary.completedEvents.includes(eventId),
    );
    if (!any) return false;
  }
  if (conditions.requiredAnyRelationshipResults !== undefined) {
    const any = asArray<string>(conditions.requiredAnyRelationshipResults).includes(
      primary.relationshipResult ?? "",
    );
    if (!any) return false;
  }
  const excludedFlags = (conditions.excludedFlags ?? {}) as Record<string, unknown>;
  for (const [flag, expected] of Object.entries(excludedFlags)) {
    if (primary.flags?.[flag] === expected) return false;
  }
  return true;
}
