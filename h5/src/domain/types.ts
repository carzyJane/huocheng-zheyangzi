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
  /** Lua: permanentlyGone (departed NPCs never re-enter scheduling). */
  permanentlyGone?: boolean;
  /** Former-lover chain state (NpcBreakupService; phase 7 detail). */
  formerLoverStage?: string;
  lastFormerLoverEventMonth?: number;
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

/** CareerMajorEventService progress (Lua: state.careerMajorProgress). */
export interface CareerModifier {
  id: string;
  remainingMonths: number;
  trainingVisitDelta?: number;
  trainingGainMultiplier?: number;
  incomeMultiplier?: number;
  [key: string]: unknown;
}
export interface CareerMajorProgress {
  currentJobKey?: string;
  monthsInCurrentJob: number;
  completedEventIds: string[];
  tags: string[];
  modifiers: CareerModifier[];
  reservedEventId?: string;
  eligibleCheckCount: number;
  lastCheckMonth?: number;
  lastRoll?: number;
  lastResolvedMonth?: number;
  jobChangedMonth?: number;
  lastSettledMonthKey?: string;
}
/** LifeStatusMajorEventService progress (Lua: state.lifeMajorProgress). */
export interface LifeDimensionProgress {
  currentStatus?: string;
  monthsInStatus: number;
  lastResolvedMonth?: number;
  statusChangedMonth: number;
}
export interface LifeMajorProgress {
  completedEventIds: string[];
  tags: string[];
  pendingFollowups: Record<string, { queuedMonth: number }>;
  dimensions: Record<string, LifeDimensionProgress>;
  reservedEventId?: string;
  eligibleCheckCount: number;
  lastCheckMonth?: number;
  lastRoll?: number;
  lastResolvedMonth?: number;
  familyPlanning?: {
    route: string;
    status: "WAITING" | "COMPLETED" | "CANCELLED";
    startedMonth: number;
    dueMonth: number;
    completedMonth?: number;
  };
  lastSettledMonthKey?: string;
}
/** MajorEventScheduler pending queue (Lua: state.majorEventScheduler). */
export interface MajorSchedulerState {
  pending: Record<string, { id: string; source: string; queuedMonth: number }>;
  lastSelection?: { eventId: string; source: string; month: number; score: number };
  lastResolved?: { eventId: string; source: string; month: number };
  lastWorldStatusMajorMonth?: number;
}
/** NpcEventService introduction pity schedule. */
export interface NpcIntroductionSchedule {
  eligibleMonths: number;
  cooldownMonths: number;
  pityMonths: number;
  chancePercent: number;
  lastIntroMonth?: number;
  lastIntroEventId?: string;
  pendingIntroEventId?: string;
  lastEligibilityMonth?: number;
  lastRoll?: number;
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
  /** Full-port system records (training unlocks, tags, JingTai/Zhou records,
   *  charges, ...). Later phases promote fields out of here into typed
   *  subsystem state; phase 1 records them faithfully instead of dropping. */
  systemRecords?: Record<string, unknown>;
  /** Full-port phase 2 service state (Lua field names kept). */
  careerMajorProgress?: CareerMajorProgress;
  lifeMajorProgress?: LifeMajorProgress;
  majorEventScheduler?: MajorSchedulerState;
  npcIntroductionSchedule?: NpcIntroductionSchedule;
  npcEventQueuedMonths?: Record<string, number>;
  npcEventRotationPools?: Record<string, { usedEventIds: string[]; cycle: number }>;
  employmentStatus?: "employed" | "unemployed";
  incomeMode?: string;
  fixedMonthlyIncome?: number;
  occupation?: string;
  careerHistory?: Array<Record<string, unknown>>;
  unemploymentState?: {
    isUnemployed: boolean;
    hasTriggered?: boolean;
    isResolved?: boolean;
    monthsUnemployed?: number;
    previousOccupation?: string;
  };
  enhancementSystem?: {
    hiddenVendingUnlocked?: boolean;
    mysteryDrugUses?: number;
    unlockedMonth?: number;
  };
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
  | { type: "ADD_MONEY"; value: number }
  | { type: "SET_NPC_AVAILABILITY"; npcId: string; temporarilyUnavailable?: boolean; unavailableMonths?: number }
  | { type: "UNLOCK_TRAINING_LOCATION"; value: string }
  | { type: "DEFER_TRAINING_LOCATION_UNLOCK"; value: string; months?: number }
  | { type: "ADD_INJURY_RISK_REDUCTION_CHARGE"; value?: number }
  | { type: "ADD_INJURY_RISK_INCREASE_CHARGE"; value?: number }
  | { type: "SHORTEN_ANOMALY_RECOVERY" }
  | { type: "ADD_JING_TAI_RECORD"; value: unknown }
  | { type: "UNLOCK_BODY_AGENT_READER"; npcId?: string }
  | { type: "SET_BODY_AGENT_EXPRESSION"; value: string }
  | { type: "ZHOU_RECORD_SPEND"; value: number; hasAnnualPackage?: boolean }
  | { type: "ZHOU_CLOSE_ROMANCE"; mode?: string }
  | { type: "UNLOCK_ARUO_VENDING" }
  // CareerMajor / LifeStatusMajor service effects (phase 2).
  | { type: "ADD_CAREER_TAG"; value: string }
  | { type: "ADD_LIFE_MAJOR_TAG"; value: string }
  | {
      type: "CHANGE_LIFE_STATUS";
      dimension: string;
      value: string;
      breakupReason?: string;
      shouldExitAfterBreakup?: boolean;
      exitReason?: string;
      departureLabel?: string;
    }
  | { type: "QUEUE_LIFE_FOLLOWUP"; value: string }
  | { type: "START_CHILD_PLAN"; route?: string; months?: number }
  | { type: "ADD_CAREER_MODIFIER"; value: CareerModifier }
  | { type: "ADJUST_MONTHLY_INCOME"; value: number }
  | { type: "CHANGE_CAREER"; value: string }
  | { type: "ENTER_UNEMPLOYMENT" }
  | { type: "ROLL_UNEMPLOYMENT"; chancePercent?: number };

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
