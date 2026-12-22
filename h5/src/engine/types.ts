import type {
  GameEvent,
  GameState,
  MonthLedger,
  RawEffect,
} from "../domain/index.js";

/**
 * Engine-facing types for the jam slim month engine.
 *
 * The engine is a rewrite of the MonthEngine.lua priority/formula skeleton
 * (PrepareMonth/ResolveMonth), not a line port. State stays in the domain
 * GameState/MonthLedger; the small amount of cross-month engine bookkeeping
 * that Lua kept in cut subsystems (JingTai rescue, body-combo chance bonus,
 * injury-risk charges) lives in `state.engineMeta`, a JSON-serializable
 * optional field the domain layer ignores, so saves round-trip untouched.
 */

export const JAM_MONTH_CAP = 24;

/** NPCs in the jam subset. Everyone else is a cut-system reference. */
export const JAM_NPC_IDS = ["jing_tai", "lin_wen", "bi_yi", "kun_kun", "levi", "zhou_kai_dan"] as const;
export type JamNpcId = (typeof JAM_NPC_IDS)[number];

/** NPC ids referenced by extracted content but cut from the jam build. */
export const OUTSIDE_NPC_IDS = [
  "a_ruo",
  "lu_si",
  "hao_tiantian",
  "tang_bo",
] as const;

export interface EngineMeta {
  /** JingTaiService rescue is once per run (Lua: jingTaiSystem.rescueUsed). */
  jingTaiRescueUsed?: boolean;
  jingTaiRescueMonth?: number;
  /** Training stays blocked through this absolute month (rescueMonth + 2). */
  trainingBlockedUntilMonth?: number;
  /** BodyComboEventEngine chance bonus (choice.bodyEventChanceBonus). */
  bodyEventChanceBonus?: number;
  bodyEventChanceBonusMonths?: number;
  /** ADD_INJURY_RISK_REDUCTION_CHARGE charges (Lua crossEventBonuses). */
  injuryRiskReductionCharges?: number;
  /** Absolute month the engine last ran NPC lifecycle advance for. */
  npcLifecycleMonth?: number;
  /** MajorEventScheduler pending queue: eventId -> first eligible month. */
  pendingSince?: Record<string, number>;
  /** Primary NPC of last month's NPC event (jam chain-continuation pacing). */
  lastNpcEventNpcId?: string;
  /** Places page (原版 LOCATIONS): actions spent in `placesMonth`. */
  placesMonth?: number;
  placesUsed?: number;
  /** Log of place actions / purchases for the profile records. */
  placeLog?: Array<{ month: number; id: string }>;
  /** Vending machine: one item per month (原版 EconomyPanel). */
  vendingMonth?: number;
  /** Cat hotspot: once per month. */
  catMonth?: number;
  /** Owned store equipment ids (permanent bonuses). */
  ownedItems?: string[];
  /** 颅内剧场 observation markers (Lua sceneObservationProgress). */
  theatreDiscovered?: string[];
  theatreViewedMonth?: number;
  theatreViewed?: string[];
  /** Registration profile labels (RegistrationData.BuildProfile). */
  profile?: {
    bodyType: string;
    strengthLabel: string;
    enduranceLabel: string;
    occupationalConditionId: string;
    entryReasonKey?: string;
  };
  /** RareTalentData item id chosen at setup + draws left (10 per file). */
  rareTalentId?: string;
  rareTalentDrawsRemaining?: number;
  /** emergency_body_battery: once per run. */
  emergencyBatteryUsed?: boolean;
  /** sleep_fast_charge / social_autopilot: absolute month last triggered. */
  sleepFastChargeMonth?: number;
  socialAutopilotMonth?: number;
  /** MainPageTutorial (main_page_first_visit_v1): status/step persisted. */
  tutorial?: { status: "active" | "completed"; step: number };
  /** ResultCoachMark NPC guide: shown once on first NPC unlock. */
  npcGuideShown?: boolean;
  coachGuide?: { kind: "NPC"; targetId: string; step: number } | null;
  /** NpcInterestService selected NPC (关注, one at a time). */
  interestNpcId?: string;
  /** Career major event: fixed once at end of month 12 (luo, 2026-12-22). */
  majorEventFiredMonth?: number;
  majorEventId?: string;
  /** ADJUST_MONTHLY_INCOME cumulative delta (career major choices). */
  monthlyIncomeDelta?: number;
  /** ADD_CAREER_TAG records. */
  careerTags?: string[];
  /** ADD_CAREER_MODIFIER records (id -> expiry absolute month). */
  careerModifiers?: Array<{ id: string; untilMonth: number }>;
  /** ZHOU_RECORD_SPEND cumulative recorded spend. */
  zhouSpendTotal?: number;
  /** ADD_INJURY_RISK_INCREASE_CHARGE charges. */
  injuryRiskIncreaseCharges?: number;
}

export type EngineGameState = GameState & { engineMeta?: EngineMeta };

export function engineMeta(state: GameState): EngineMeta {
  const s = state as EngineGameState;
  s.engineMeta = s.engineMeta ?? {};
  return s.engineMeta;
}

/* ------------------------------------------------------------------ */
/* Content pack (normalized extracted JSON, see content.ts)            */
/* ------------------------------------------------------------------ */

export interface NpcDefinition {
  id: string;
  relationshipStages: Array<{
    id: string;
    label?: string;
    minTrust?: number;
    minInteractions?: number;
    minStoryStage?: number;
    requiredEvents?: string[];
    requiredRelationshipResult?: string;
  }>;
  homeLocations: string[];
  defaultStateText?: string;
  [key: string]: unknown;
}

export interface CareerEvent {
  id: string;
  title: string;
  body: string;
  /** Normalized to "positive" | "negative" (content stores i18n keys). */
  polarity: "positive" | "negative";
  effects: RawEffect[];
  facts: string[];
  [key: string]: unknown;
}

export interface ContentPack {
  /** All response events by id (npc + body + body-combo + waist block). */
  eventsById: Map<string, GameEvent>;
  npcEvents: GameEvent[];
  bodyEvents: GameEvent[];
  bodyFollowupEvents: GameEvent[];
  comboEvents: GameEvent[];
  waistBlockEvent?: GameEvent;
  careerGroups: Record<string, CareerEvent[]>;
  /** CareerMajorEventData subset (minCareerMonths <= 12). */
  majorEvents: GameEvent[];
  npcs: Record<string, NpcDefinition>;
  npcOrder: string[];
  economy: {
    monthlyIncome: Record<string, number>;
    housing: {
      alone: number;
      shared: number;
      partnerDatingRent: number;
      partnerMarriedMortgage: number;
      [key: string]: number;
    };
    livingCosts: {
      alimony: number;
      childMinimum: number;
      childMaximum: number;
      elderMinimum: number;
      elderMaximum: number;
      pet: number;
      [key: string]: number;
    };
    initialBalance: number;
  };
  /** Non-fatal normalization notes (degraded references, flipped booleans). */
  warnings: string[];
}

/** Raw extracted JSON pieces, as imported by content-default.ts or read
 *  from disk by tests/sim. Injection keeps the core engine free of JSON
 *  imports (Node test compile) while vite bundles the default pack. */
export interface RawContent {
  npcEvents: unknown[]; // concatenated events-npc-*.json arrays
  body: unknown; // events-body.json
  bodyCombo: unknown; // events-body-combo.json
  career: unknown; // events-career.json
  careerMajor?: unknown; // events-career-major.json
  npcs: unknown; // npcs.json
  economy: unknown; // economy.json
}

/* ------------------------------------------------------------------ */
/* Month flow                                                          */
/* ------------------------------------------------------------------ */

export interface MonthContext {
  workload: number;
  scheduleStability: number;
  timeOwnership: number;
  interruptionLevel: number;
  mentalLoad: number;
  physicalDemand: number;
  sleepQuality: number;
  recoveryCondition: number;
  gymAccessibility: number;
  socialPull: number;
}

export type EventSource =
  | "career_major"
  | "forced"
  | "body_combo"
  | "body"
  | "npc"
  | "fallback";

export interface ExtremeRisks {
  health: boolean;
  energy: boolean;
  stress: boolean;
  /** Jam: anomaly level 3 with poor vitals (Lua level 4 was cut). */
  seriousInjury: boolean;
}

export interface PreparedMonth {
  absoluteMonth: number;
  year: number;
  month: number;
  ledger: MonthLedger;
  context: MonthContext;
  plannedSessions: number;
  trainingPreview: { minimum: number; maximum: number };
  extremeRisks: ExtremeRisks;
  /** The one response event the player must answer this month. */
  event: GameEvent;
  eventSource: EventSource;
  /** Career mini-event already applied into the ledger (Lua ApplyCareerEvent). */
  careerEvent?: CareerEvent;
  /** True when JingTai rescue recovery (or waist lv3) blocks training. */
  trainingBlocked: boolean;
  absenceReason?: string;
  workStress?: { delta: number; minimum: number; maximum: number };
  lifeEnergyCost?: { value: number; minimum: number; maximum: number };
  bodyEventChance?: number;
  bodyEventRoll?: number;
  /** Random healthy part for anomaly_compensation_warning dynamicAnomaly. */
  compensationPartId?: string;
  warnings: string[];
}

export interface TrainingSummary {
  plannedSessions: number;
  availableWindows: number;
  actualVisits: number;
  effectiveSessions: number;
  cancelledSessions: number;
  blocked: boolean;
  absenceReason?: string;
}

export interface EconomySummary {
  income: number;
  housingCost: number;
  /** ChargeMonthlyFamilyObligation (children/elder random 10-30, alimony 10). */
  careCost: number;
  /** ChargeMonthlyPetCost. */
  petCost: number;
  balance: number;
}

export type EndingKind = "COMPLETED_24" | "GAME_OVER";

export interface EndingSummary {
  monthsPlayed: number;
  health: number;
  energy: number;
  stress: number;
  weight: number;
  bodyFat: number;
  muscleMass: number;
  strength: number;
  endurance: number;
  balance: number;
  totalEarned: number;
  totalSpent: number;
  highestAnomalyLevel: number;
  eventsTriggered: number;
  jingTaiRescued: boolean;
  npcs: Array<{
    npcId: string;
    introduced: boolean;
    trust: number;
    stage: string;
    awarenessStage: string;
    relationshipResult?: string;
    interactionCount: number;
    completedEventCount: number;
  }>;
}

export interface Ending {
  kind: EndingKind;
  /** Lua gameOverReason, e.g. "health_zero_continue_training". */
  reason?: string;
  month: number;
  summary: EndingSummary;
}

/** Feedback line: i18n key, optionally with interpolation params
 *  (e.g. event.relationRecord.<npc> carries {value}). */
export type ResultTextLine =
  | string
  | { key: string; params: Record<string, string | number> };

export interface MonthResult {
  absoluteMonth: number;
  eventId: string;
  choiceId: string;
  /** i18n keys (or literals) for the choice feedback lines. */
  resultText: ResultTextLine[];
  ledger: MonthLedger;
  training: TrainingSummary;
  economy: EconomySummary;
  /** JingTai rescue intercepted a game-over choice this month. */
  rescued: boolean;
  /** Present when the run ended this month (24-month cap or game over). */
  ending?: Ending;
  warnings: string[];
}
