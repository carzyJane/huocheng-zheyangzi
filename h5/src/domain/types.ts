/**
 * Core domain types for the jam (slim, English) build of Live Like This.
 *
 * Field names deliberately mirror the Lua originals (scripts/core/GameState.lua,
 * scripts/core/UnifiedState.lua, scripts/core/EffectExecutor.lua,
 * scripts/core/ConditionEvaluator.lua) so extracted content JSON can be
 * consumed without a renaming pass. Only the subset of state the jam build
 * uses is modelled; cut subsystems (debt, dental, car accident, shop, ...)
 * have no fields here.
 */

/** Jam identities are office_worker + freelancer; other ids stay assignable. */
export type IdentityCategory = "office_worker" | "freelancer" | (string & {});

export type GamePhase = "MONTH_ACTIVE" | "MONTH_RESULT" | "GAME_OVER";

export interface Identity {
  category: IdentityCategory;
  /** Lua: identity.subtype (specialization id), may be absent. */
  subtype?: string;
  displayName?: string;
}

export interface GameTime {
  /** 1-based month counter since game start. Lua: time.absoluteMonth. */
  absoluteMonth: number;
  /** 1-based game year. Lua: time.year. */
  year: number;
  /** Calendar month 1-12. Lua: time.month. */
  month: number;
}

/** Lua: liveState. All values 0-100; health is additionally capped by maxHealth. */
export interface LiveState {
  health: number;
  maxHealth: number;
  permanentMaxHealth: number;
  energy: number;
  stress: number;
}

/** Lua: playerStats. weight/bodyFat/muscleMass keep 1 decimal place. */
export interface PlayerStats {
  weight: number;
  bodyFat: number;
  muscleMass: number;
  strength: number;
  endurance: number;
}

/**
 * One active body anomaly (Lua: activeAnomalies[partId]).
 * Jam simplification: level is clamped to 0-3 (Lua allows 4, which belonged
 * to the cut serious-injury system). Level 0 entries are removed.
 */
export interface Anomaly {
  part: string;
  level: number;
  sourceEventId?: string;
  remainingMonths: number;
  createdMonth: number;
}

/** Lua: tendencies. Known keys from GameState.CreateNew; extra keys allowed. */
export interface Tendencies {
  appearanceFocus: number;
  performanceDrive: number;
  foodControl: number;
  weightGainAcceptance: number;
  movementRisk: number;
  bodyRespect: number;
  socialDisplay: number;
  theoryReliance: number;
  publicRealityGap: number;
  jiahaoization: number;
  [key: string]: number;
}

export interface EconomyState {
  balance: number;
  totalEarned: number;
  totalSpent: number;
}

export interface AnnualPlan {
  year: number;
  /** Commitment id, e.g. "KEEP_REGULAR" (Definitions.AnnualCommitments). */
  commitment: string;
  /** Lua tuple hiddenWeeklyTargetRange[1..2] as a named object. */
  hiddenWeeklyTargetRange: { min: number; max: number };
  startedAtMonth: number;
  revision?: {
    reason: string;
    previousCommitment: string;
    newCommitment: string;
    revisedAtMonth: number;
  };
}

export type AwarenessStage =
  | "UNKNOWN"
  | "HEARD_ABOUT"
  | "SEEN"
  | "INTRODUCED"
  | "FAMILIAR"
  | "TRUSTED"
  | "CLOSE";

export interface SharedExperience {
  id: string;
  type: string;
  text: string;
  month: number;
  year?: number;
}

/**
 * Lua: npcRelations[npcId] (== npcStates), slimmed.
 * Deviations from Lua: revealedFlags -> flags, pending/completed event
 * set-maps -> string arrays (JSON-friendly, queue order preserved).
 */
export interface NpcRelation {
  /** -100..100. */
  trust: number;
  /** Lua: affinities. Each 0..100. */
  affinities: { romance: number; friend: number };
  /** Relationship stage id, e.g. "FAMILIAR_FACE". */
  stage: string;
  storyStage: number;
  currentState?: string;
  /** e.g. "LOVER" | "BEST_FRIEND" | "FORMER_LOVER"; set once (Lua semantics). */
  relationshipResult?: string;
  flags: Record<string, boolean>;
  counters: Record<string, number>;
  pendingEvents: string[];
  completedEvents: string[];
  sharedExperiences: SharedExperience[];
  interactionCount: number;
  introCompleted: boolean;
  introducedMonth?: number;
  discovered: boolean;
  heardAbout: boolean;
  awarenessStage: AwarenessStage;
  lastSeenMonth?: number;
  monthsSinceLastSeen: number;
  currentLocationIds?: string[];
  isActive: boolean;
  temporarilyUnavailable: boolean;
  unavailableUntilMonth?: number;
}

export interface TriggeredEventRecord {
  count: number;
  firstMonth: number;
  lastMonth: number;
  lastChoiceId?: string;
}

/** Serializable RNG state (see rng.ts). Stored inside GameState for saves. */
export interface RngState {
  seed: number;
  /** Internal mulberry32 state, uint32. */
  state: number;
  /** Number of draws so far; useful for bug reports / replay. */
  counter: number;
}

export interface GameState {
  /** Jam save schema version (not the Lua saveVersion). */
  version: 1;
  playerName: string;
  gender?: string;
  /**
   * Optional starting age in years. Lua removed age from the model
   * (UnifiedState.Ensure clears initialAge); kept optional for jam UI only.
   */
  startAge?: number;
  phase: GamePhase;
  time: GameTime;
  identity: Identity;
  lifeTags: string[];
  /** Read by the LIFE_BACKGROUND condition as lifeBackground[key]. */
  lifeBackground: Record<string, string | number | boolean>;
  /** Wish id, e.g. "GET_STRONGER" (Definitions.Wishes). */
  initialWish: string;
  annualPlans: AnnualPlan[];
  liveState: LiveState;
  playerStats: PlayerStats;
  activeAnomalies: Record<string, Anomaly>;
  tendencies: Tendencies;
  economy: EconomyState;
  npcRelations: Record<string, NpcRelation>;
  /** eventId -> trigger record, for dedup/cooldown/ending summaries. */
  triggeredEvents: Record<string, TriggeredEventRecord>;
  rngState: RngState;
  gameOverReason?: string;
}

/** One recorded numeric change (Lua: ledger.statChanges entry). */
export interface StatChange {
  year?: number;
  month?: number;
  sourceEventId?: string;
  target: string;
  before: number;
  delta: number;
  after: number;
}

export interface MoneyChange {
  sourceId: string;
  delta: number;
  balance: number;
}

export interface BodyConditionChange {
  partId: string;
  part: string;
  kind: "NEW_ANOMALY" | "LEVEL_WORSENED" | "LEVEL_RECOVERED" | "RECOVERY_PHASE_STARTED" | "RECURRENCE";
  beforeLevel: number;
  level?: number;
  recoveryMonths?: number;
  sourceId?: string;
}

/**
 * Per-month scratch ledger (Lua: state.currentLedger, slimmed).
 * Kept outside GameState in the jam build; the engine owns its lifetime.
 * ADD_FACT writes here, and the FACT condition reads here — facts are
 * month-scoped, exactly as in Lua.
 */
export interface MonthLedger {
  year: number;
  month: number;
  absoluteMonth: number;
  facts: Record<string, number>;
  statChanges: StatChange[];
  moneyChanges: MoneyChange[];
  bodyConditionChanges: BodyConditionChange[];
  selectedResultText: string[];
  healthCapChanges: Array<{
    sourceId: string;
    before: number;
    after: number;
    highestAnomalyLevel: number;
    affectedPartCount: number;
  }>;
}

/* ------------------------------------------------------------------ */
/* Conditions (scripts/core/ConditionEvaluator.lua)                    */
/* ------------------------------------------------------------------ */

/**
 * Condition list items, as read by ConditionEvaluator.Check.
 * NOTE: Lua has 10 condition types, not 9 as the inventory stated.
 * Unknown types evaluate to true in Lua; see conditions.ts.
 */
export type Condition =
  | { type: "IDENTITY_SUBTYPE"; value: string }
  | { type: "IDENTITY_CATEGORY"; value: string }
  | { type: "LIFE_TAG"; value: string }
  | { type: "LIFE_BACKGROUND"; key: string; value: string | number | boolean }
  | { type: "MONTH_AT_LEAST"; value: number }
  | { type: "MONTH_EQUALS"; value: number }
  | { type: "YEAR_EQUALS"; value: number }
  | { type: "FACT"; value: string }
  | { type: "NPC_STAGE"; npcId: string; value: string }
  | { type: "TENDENCY_AT_LEAST"; key: string; value: number };

export type ConditionType = Condition["type"];

/**
 * NPC event gating in Lua is NOT the Condition list above: NPC event data
 * carries a `conditions` map interpreted by NpcEventService. Only the keys
 * the jam NPC files actually use are typed here; the engine phase owns the
 * evaluation. Extra keys from extraction are tolerated via the index type.
 */
export interface NpcEventConditions {
  introCompleted?: boolean;
  minTrust?: number;
  maxTrust?: number;
  minMonthsSinceIntroduction?: number;
  minStoryStage?: number;
  requiredEvents?: string[];
  requiredFlags?: string[];
  excludedFlags?: string[];
  requiredIntroducedNpcIds?: string[];
  requiredUnintroducedNpcIds?: string[];
  requiredRelationshipResult?: string;
  [key: string]: unknown;
}

/* ------------------------------------------------------------------ */
/* Effects (scripts/core/EffectExecutor.lua, jam subset)               */
/* ------------------------------------------------------------------ */

/**
 * Supported effect shapes. Field names are exactly what EffectExecutor.lua
 * reads. Anything outside this union is reported as unhandled by
 * applyEffect instead of being silently swallowed (Lua silently ignores
 * unknown types; the jam build must not, so content validation can catch
 * references to cut systems).
 */
export type Effect =
  | {
      type: "STATE_DELTA";
      /** "liveState.health" | "liveState.energy" | "liveState.stress" | "playerStats.<key>" */
      target: string;
      delta: number;
      ignoreStressRecoveryPenalty?: boolean;
    }
  | {
      type: "ABNORMAL_PART";
      partId?: string;
      part?: string;
      label?: string;
      level?: number;
      duration?: number;
      remainingMonths?: number;
      sourceEventId?: string;
    }
  | { type: "ADD_FACT"; value: string; amount?: number }
  | { type: "ADD_TENDENCY"; key: string; value: number }
  | {
      type: "ADD_RELATION";
      npcId: string;
      value: number;
      /** Lua only honours key == "trust" or absent; anything else is a no-op. */
      key?: string;
    }
  | { type: "SET_NPC_TRUST"; npcId: string; value: number }
  | { type: "ADD_NPC_AFFINITY"; npcId: string; key: string; value: number }
  | { type: "ADD_NPC_COUNTER"; npcId: string; key: string; value?: number }
  | { type: "ADD_NPC_FLAG"; npcId: string; key: string; value?: boolean }
  | { type: "SET_NPC_STATE"; npcId: string; value: string }
  | {
      type: "SET_NPC_STATE_BY_RELATIONSHIP";
      npcId: string;
      values?: Record<string, string>;
      defaultValue?: string;
    }
  | { type: "SET_NPC_STORY_STAGE"; npcId: string; value: number }
  | { type: "SET_NPC_AWARENESS"; npcId: string; value: string }
  | { type: "SET_NPC_LOCATIONS"; npcId: string; value: string[] }
  | { type: "SET_RELATIONSHIP_RESULT"; npcId: string; value: string }
  | { type: "QUEUE_NPC_EVENT"; npcId: string; eventId: string }
  | {
      type: "ADD_SHARED_EXPERIENCE";
      npcId: string;
      value: string | { id?: string; type?: string; text?: string; month?: number };
    }
  | { type: "ADD_MONEY"; value: number };

export type EffectType = Effect["type"];

/** Loose effect shape as it arrives from extracted content JSON. */
export interface RawEffect {
  type: string;
  [key: string]: unknown;
}

export interface RawCondition {
  type: string;
  [key: string]: unknown;
}

/* ------------------------------------------------------------------ */
/* Events / choices (extracted content shape)                          */
/* ------------------------------------------------------------------ */

export interface Choice {
  id: string;
  /** i18n key or literal text, depending on content pipeline stage. */
  text: string;
  effects: Effect[];
  /** Lua: resultText is a list of feedback lines. */
  resultText?: string[];
  tags?: string[];
  highConsumption?: boolean;
  trainingGrowthModifier?: number;
  trainingSessionMultiplier?: number;
  trainingSessionDelta?: number;
  trainingBlocked?: boolean;
  [key: string]: unknown;
}

export interface GameEvent {
  id: string;
  title: string;
  body: string;
  choices: Choice[];
  category?: string;
  source?: string;
  /** NPC event pool type: INTRO/COMMON/STORY/CROSS/DEEP/FINAL/... */
  type?: string;
  eventNpcId?: string;
  npcIds?: string[];
  priority?: number;
  handlingPriority?: string;
  earliestMonth?: number;
  expireMonth?: number;
  storyStage?: number;
  repeatable?: boolean;
  cooldownMonths?: number;
  baseWeight?: number;
  /**
   * Lua reuses one field name for two systems: a ConditionEvaluator list
   * (career/body events, checked by MonthEngine) or an NpcEventService map
   * (NPC events). Use Array.isArray to tell them apart.
   */
  conditions?: Condition[] | NpcEventConditions;
  [key: string]: unknown;
}
