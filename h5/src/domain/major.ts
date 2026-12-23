import { ensureNpcRelation } from "./state.js";
import type {
  CareerMajorProgress,
  CareerModifier,
  GameState,
  LifeMajorProgress,
  MonthLedger,
} from "./types.js";

/**
 * CareerMajorEventService + LifeStatusMajorEventService state layer
 * (scripts/simulation/*MajorEventService.lua), full-port phase 2.
 * Candidate selection lives in the engine (it needs the content pools);
 * everything that mutates state from an effect lives here so the domain
 * EffectExecutor and the engine share one implementation.
 */

export const LIFE_DIMENSIONS = ["relationship", "residence", "care", "pet"] as const;

export function isHighSchoolStudent(state: GameState): boolean {
  return (
    state.identity?.category === "student" &&
    state.identity?.subtype === "high_school_student"
  );
}

/** CareerMajorEventService.JobKey. Undefined = no career-major pool. */
export function careerJobKey(state: GameState): string | undefined {
  const category = state.identity?.category ?? state.occupation ?? "student";
  const subtype = state.identity?.subtype;
  if (category === "student") {
    if (subtype === "high_school_student") return "high_school_student";
    if (subtype === "graduate_student" || subtype === "phd_student") {
      return "graduate_academic";
    }
    return undefined;
  }
  if (category === "family_caregiver") {
    return state.lifeBackground?.care === "children" ? "caregiver_child" : undefined;
  }
  if (category === "freelancer") return "freelancer";
  if (category === "unemployed") return undefined;
  return subtype;
}

/** CareerMajorEventService.Ensure (job change resets tenure/reservation). */
export function ensureCareerMajor(state: GameState): CareerMajorProgress {
  const jobKey = careerJobKey(state);
  if (!state.careerMajorProgress) {
    state.careerMajorProgress = {
      currentJobKey: jobKey,
      monthsInCurrentJob: 0,
      completedEventIds: [],
      tags: [],
      modifiers: [],
      eligibleCheckCount: 0,
    };
  }
  const progress = state.careerMajorProgress;
  progress.completedEventIds = progress.completedEventIds ?? [];
  progress.tags = progress.tags ?? [];
  progress.modifiers = progress.modifiers ?? [];
  progress.monthsInCurrentJob = Math.max(0, progress.monthsInCurrentJob ?? 0);
  progress.eligibleCheckCount = Math.max(0, progress.eligibleCheckCount ?? 0);
  if (progress.currentJobKey !== jobKey) {
    if (progress.reservedEventId) {
      cancelSchedulerPending(state, progress.reservedEventId);
    }
    progress.currentJobKey = jobKey;
    progress.monthsInCurrentJob = 0;
    progress.reservedEventId = undefined;
    progress.eligibleCheckCount = 0;
    progress.lastCheckMonth = undefined;
    progress.jobChangedMonth = state.time.absoluteMonth;
  }
  return progress;
}

/** LifeStatusMajorEventService.Ensure + SyncStatuses. */
export function ensureLifeMajor(state: GameState): LifeMajorProgress {
  if (!state.lifeMajorProgress) {
    state.lifeMajorProgress = {
      completedEventIds: [],
      tags: [],
      pendingFollowups: {},
      dimensions: {},
      eligibleCheckCount: 0,
    };
  }
  const progress = state.lifeMajorProgress;
  progress.completedEventIds = progress.completedEventIds ?? [];
  progress.tags = progress.tags ?? [];
  progress.pendingFollowups = progress.pendingFollowups ?? {};
  progress.dimensions = progress.dimensions ?? {};
  progress.eligibleCheckCount = Math.max(0, progress.eligibleCheckCount ?? 0);
  const now = state.time.absoluteMonth;
  for (const dimension of LIFE_DIMENSIONS) {
    let dim = progress.dimensions[dimension];
    if (!dim) {
      // Existing saves have no status timeline: the current background is
      // treated as present since game start (Lua NewDimensionProgress).
      dim = {
        currentStatus: currentLifeStatus(state, dimension),
        monthsInStatus: Math.max(0, now - 1),
        statusChangedMonth: 0,
      };
      progress.dimensions[dimension] = dim;
    }
    dim.monthsInStatus = Math.max(0, dim.monthsInStatus ?? 0);
    const status = currentLifeStatus(state, dimension);
    if (dim.currentStatus !== status) {
      if (progress.reservedEventId) {
        // Lua cancels the reservation only when it belongs to the changed
        // dimension; the engine re-checks eligibility on selection, and
        // cancelling here is safe because a stale reservation re-rolls.
        cancelSchedulerPending(state, progress.reservedEventId);
        progress.reservedEventId = undefined;
        progress.eligibleCheckCount = 0;
        progress.lastCheckMonth = undefined;
        progress.lastRoll = undefined;
      }
      dim.currentStatus = status;
      dim.monthsInStatus = 0;
      dim.statusChangedMonth = now;
    }
  }
  return progress;
}

export function currentLifeStatus(
  state: GameState,
  dimension: string,
): string | undefined {
  const value = state.lifeBackground?.[dimension];
  return typeof value === "string" ? value : undefined;
}

/** MajorEventScheduler.Ensure/CancelPending (shared pending queue). */
export function ensureScheduler(state: GameState) {
  state.majorEventScheduler = state.majorEventScheduler ?? { pending: {} };
  state.majorEventScheduler.pending = state.majorEventScheduler.pending ?? {};
  return state.majorEventScheduler;
}

export function cancelSchedulerPending(state: GameState, eventId?: string): boolean {
  if (!eventId) return false;
  const pending = ensureScheduler(state).pending;
  if (!pending[eventId]) return false;
  delete pending[eventId];
  return true;
}

export function addCareerTag(state: GameState, tag: unknown): boolean {
  if (typeof tag !== "string" || !tag) return false;
  const progress = ensureCareerMajor(state);
  if (!progress.tags.includes(tag)) progress.tags.push(tag);
  return true;
}

export function addLifeMajorTag(state: GameState, tag: unknown): boolean {
  if (typeof tag !== "string" || !tag) return false;
  const progress = ensureLifeMajor(state);
  if (!progress.tags.includes(tag)) progress.tags.push(tag);
  return true;
}

export function addCareerModifier(state: GameState, modifier: unknown): boolean {
  if (!modifier || typeof modifier !== "object") return false;
  const value = modifier as CareerModifier;
  if (!value.id) return false;
  const progress = ensureCareerMajor(state);
  const stored: CareerModifier = {
    ...value,
    remainingMonths: Math.max(0, value.remainingMonths ?? 0),
  };
  progress.modifiers = progress.modifiers.filter((m) => m.id !== stored.id);
  progress.modifiers.push(stored);
  return true;
}

/** CareerMajorEventService.IncomeMultiplier. */
export function careerIncomeMultiplier(state: GameState): number {
  let multiplier = 1;
  for (const modifier of ensureCareerMajor(state).modifiers) {
    if ((modifier.remainingMonths ?? 0) > 0) {
      multiplier *= modifier.incomeMultiplier ?? 1;
    }
  }
  return multiplier;
}

/**
 * CareerMajorEventService.AdjustMonthlyIncome. Lua bases the fixed income
 * on student=20 / everyone else=100 when no fixed income exists yet
 * (freelancer 87 / caregiver 60 in EconomyData are the occupation-fixed
 * amounts; Lua's adjust path really does start from 100 — kept faithful).
 */
export function adjustMonthlyIncome(state: GameState, delta: number): void {
  let current = state.fixedMonthlyIncome;
  if (current === undefined) {
    const category = state.identity?.category ?? state.occupation;
    current = category === "student" ? 20 : 100;
  }
  state.fixedMonthlyIncome = Math.max(0, current + delta);
  state.incomeMode = "career_major_fixed";
}

/**
 * EconomySystem.MonthlyIncomeFor, given the EconomyData.MonthlyIncome
 * table. Random post-student income belongs to the student-career system
 * (phase 6); every other mode is resolved here.
 */
export function monthlyIncomeFor(
  state: GameState,
  monthlyIncome: Record<string, number>,
): number {
  let amount: number;
  if (state.employmentStatus === "unemployed" || state.incomeMode === "unemployed") {
    amount = 0;
  } else if (state.incomeMode === "post_unemployment_fixed") {
    amount = state.fixedMonthlyIncome ?? 50;
  } else if (state.incomeMode === "career_major_fixed") {
    amount = Math.max(0, state.fixedMonthlyIncome ?? 0);
  } else {
    const category = state.identity?.category ?? state.occupation ?? "student";
    amount = monthlyIncome[category] ?? 100;
  }
  return Math.max(0, Math.floor(amount * careerIncomeMultiplier(state) + 0.5));
}

const CAREER_TARGETS: Record<string, { category: string; subtype?: string }> = {
  office_technical: { category: "office_worker", subtype: "technical_role" },
  office_admin: { category: "office_worker", subtype: "administrative_role" },
  public_education: { category: "public_institution", subtype: "education_role" },
  freelancer: { category: "freelancer" },
};

/** CareerMajorEventService.ChangeCareer. */
export function changeCareer(state: GameState, targetId: unknown): boolean {
  if (typeof targetId !== "string") return false;
  const target = CAREER_TARGETS[targetId];
  if (!target) return false;
  const previous = state.identity?.category ?? state.occupation;
  state.identity = state.identity ?? { category: target.category };
  state.identity.category = target.category;
  state.identity.subtype = target.subtype;
  state.identity.displayName = undefined;
  state.occupation = target.category;
  state.employmentStatus = "employed";
  state.incomeMode = "occupation_fixed";
  state.fixedMonthlyIncome = undefined;
  if (state.unemploymentState) {
    state.unemploymentState.isUnemployed = false;
    state.unemploymentState.isResolved = true;
  }
  state.careerHistory = state.careerHistory ?? [];
  state.careerHistory.push({
    fromOccupation: previous,
    toOccupation: target.category,
    transitionType: "career_major_choice",
    gameYear: state.time.year,
    gameMonth: state.time.month,
  });
  ensureCareerMajor(state);
  return true;
}

/**
 * CareerMajorEventService.EnterUnemployment ->
 * StudentCareerSystem.ForceEnterUnemployment (StartUnemployment core:
 * identity becomes unemployed, income stops, career history records it).
 * The forced unemployment event chain itself is phase 4/6.
 */
export function enterUnemployment(state: GameState): boolean {
  if (state.employmentStatus === "unemployed") return false;
  const previous = state.identity?.category ?? state.occupation;
  state.unemploymentState = {
    isUnemployed: true,
    hasTriggered: true,
    isResolved: false,
    monthsUnemployed: 0,
    previousOccupation: previous,
  };
  state.employmentStatus = "unemployed";
  state.incomeMode = "unemployed";
  state.identity = state.identity ?? { category: "unemployed" };
  state.identity.category = "unemployed";
  state.identity.subtype = undefined;
  state.identity.displayName = undefined;
  state.careerHistory = state.careerHistory ?? [];
  state.careerHistory.push({
    type: "job_loss",
    occupation: previous,
    transitionType: "career_major_job_loss",
    gameYear: state.time.year,
    gameMonth: state.time.month,
  });
  ensureCareerMajor(state);
  return true;
}

/** LifeStatusMajorEventService.ChangeStatus. */
export function changeLifeStatus(
  state: GameState,
  dimension: unknown,
  value: unknown,
  options: {
    breakupReason?: string;
    shouldExitAfterBreakup?: boolean;
    exitReason?: string;
    departureLabel?: string;
  } = {},
): boolean {
  if (typeof dimension !== "string" || typeof value !== "string") return false;
  if (
    isHighSchoolStudent(state) &&
    ((dimension === "relationship" && (value === "married" || value === "divorced")) ||
      (dimension === "residence" && value === "with_partner") ||
      (dimension === "care" && value === "children"))
  ) {
    return false;
  }
  state.lifeBackground = state.lifeBackground ?? {
    relationship: "single",
    residence: "alone",
    care: "none",
    pet: "none",
  };
  const background = state.lifeBackground;
  if (background[dimension] === value) return false;
  if (dimension === "relationship") {
    const oldRelationship = background.relationship;
    const ending = value === "single" || value === "divorced";
    if (ending && background.partnerType === "npc" && background.partnerNpcId) {
      // NpcBreakupService.EndFromLifeEvent detail is phase 7; the state
      // core (partner retired, exit honoured) lands here.
      const partnerId = String(background.partnerNpcId);
      const relation = ensureNpcRelation(state, partnerId);
      if (relation.relationshipResult === "LOVER") {
        relation.relationshipResult = "FORMER_LOVER";
        relation.formerLoverStage = relation.formerLoverStage ?? "AWKWARD";
      }
      relation.flags.life_event_breakup = true;
      if (options.shouldExitAfterBreakup) {
        relation.isActive = false;
        relation.permanentlyGone = true;
      }
      const rec = (state.systemRecords ??= {});
      rec.lifePartnerRetired = {
        npcId: partnerId,
        reason: options.breakupReason,
        exitReason: options.exitReason,
        departureLabel: options.departureLabel,
        atMonth: state.time.absoluteMonth,
      };
    }
    background.previousRelationship = oldRelationship;
    background.relationship = value;
    if (ending) {
      delete background.partnerType;
      delete background.partnerNpcId;
      delete background.partnerName;
      if (background.residence === "with_partner") background.residence = "alone";
    }
  } else {
    background[dimension] = value;
  }
  ensureLifeMajor(state);
  return true;
}

export function queueLifeFollowup(state: GameState, followupId: unknown): boolean {
  if (typeof followupId !== "string" || !followupId) return false;
  ensureLifeMajor(state).pendingFollowups[followupId] = {
    queuedMonth: state.time.absoluteMonth,
  };
  return true;
}

/** LifeStatusMajorEventService.StartChildPlan. */
export function startChildPlan(
  state: GameState,
  route: unknown,
  months: unknown,
): boolean {
  const background = state.lifeBackground ?? {};
  if (
    background.relationship !== "married" ||
    background.care !== "none" ||
    isHighSchoolStudent(state)
  ) {
    return false;
  }
  const progress = ensureLifeMajor(state);
  if (progress.familyPlanning?.status === "WAITING") return false;
  const now = state.time.absoluteMonth;
  const delay = Math.max(1, typeof months === "number" ? months : 12);
  progress.familyPlanning = {
    route: typeof route === "string" ? route : "birth",
    status: "WAITING",
    startedMonth: now,
    dueMonth: now + delay,
  };
  return true;
}

/**
 * CareerMajorEventService.CompleteSettledMonth +
 * LifeStatusMajorEventService.CompleteSettledMonth (tenure, modifier
 * countdown, dimension tenure, due child plan). Idempotent per month.
 * Returns feedback keys appended for a completed child plan.
 */
export function completeMajorSettledMonth(
  state: GameState,
  ledger?: MonthLedger | null,
): string[] {
  const feedback: string[] = [];
  const key = `${state.time.year}-${String(state.time.month).padStart(2, "0")}`;
  const career = ensureCareerMajor(state);
  if (career.lastSettledMonthKey !== key) {
    career.lastSettledMonthKey = key;
    if (
      state.employmentStatus !== "unemployed" &&
      career.currentJobKey &&
      career.jobChangedMonth !== state.time.absoluteMonth
    ) {
      career.monthsInCurrentJob += 1;
    }
    for (const modifier of career.modifiers) {
      modifier.remainingMonths = Math.max(0, (modifier.remainingMonths ?? 0) - 1);
    }
    career.modifiers = career.modifiers.filter((m) => m.remainingMonths > 0);
  }
  const life = ensureLifeMajor(state);
  if (life.lastSettledMonthKey !== key) {
    life.lastSettledMonthKey = key;
    for (const dimension of LIFE_DIMENSIONS) {
      const dim = life.dimensions[dimension]!;
      if (dim.statusChangedMonth !== state.time.absoluteMonth) {
        dim.monthsInStatus += 1;
      }
    }
    const plan = life.familyPlanning;
    if (
      plan?.status === "WAITING" &&
      state.time.absoluteMonth >= plan.dueMonth
    ) {
      if (isHighSchoolStudent(state)) {
        plan.status = "CANCELLED";
      } else {
        plan.status = "COMPLETED";
        plan.completedMonth = state.time.absoluteMonth;
        changeLifeStatus(state, "care", "children");
        if (!life.tags.includes("child_arrived_after_family_plan")) {
          life.tags.push("child_arrived_after_family_plan");
        }
        feedback.push("event.familyPlanning.completed");
        ledger?.selectedResultText.push("event.familyPlanning.completed");
      }
    }
  }
  return feedback;
}
