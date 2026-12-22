/**
 * Character creation logic — port of RegistrationData.BuildProfile,
 * LifeBackgroundData (options / Normalize / Random / costs / Tags) and
 * RareTalentData.Draw. Pure functions over the extracted content JSON so
 * the UI and tests share one implementation.
 */

export interface LifeBackground {
  relationship: string;
  residence: string;
  care: string;
  pet: string;
  [key: string]: string | number | boolean | undefined;
}

export interface RegistrationContent {
  genders: Array<{ value: string; label: string }>;
  randomNames: string[];
  identities: Array<{
    value: string;
    label: string;
    specializations: Array<{ value: string; label: string }> | Record<string, never>;
  }>;
  baseStats: Record<string, { health: number; energy: number; stress: number }>;
  specializationAdjustments: Record<
    string,
    { health?: number; energy?: number; stress?: number }
  >;
  entryReasons: Record<string, string[]>;
  specializationEntryReasons: Record<string, string[]>;
}

export interface OccupationalConditionContent {
  [identity: string]: {
    conditionId: string;
    conditionName: string;
    summary: string;
    remarks: string[];
  };
}

export interface RareTalentItem {
  id: string;
  name: string;
  rarity: string;
  description: string;
  effect: string;
  weight: number;
}

/** EconomyData housing/living-cost constants (economy.json). */
export const HOUSING_COSTS = {
  alone: 40,
  shared: 20,
  partnerDatingRent: 10,
  partnerMarriedMortgage: 20,
} as const;
export const LIVING_COSTS = {
  alimony: 10,
  childEstimate: 20,
  childMinimum: 10,
  childMaximum: 30,
  elderEstimate: 20,
  elderMinimum: 10,
  elderMaximum: 30,
  pet: 5,
} as const;

const RELATIONSHIPS = ["single", "dating", "married", "divorced"];
const RESIDENCES = ["alone", "with_partner", "with_parents", "shared"];
const CARE = ["none", "children", "elder"];
const PETS = ["none", "has_pet"];

const isHighSchool = (specializationId?: string | null) =>
  specializationId === "high_school_student";

/** LifeBackgroundData.RelationshipOptions */
export function relationshipOptions(specializationId?: string | null): string[] {
  return isHighSchool(specializationId) ? ["single", "dating"] : [...RELATIONSHIPS];
}

/** LifeBackgroundData.CareOptions */
export function careOptions(
  identityId?: string | null,
  specializationId?: string | null,
): string[] {
  if (identityId === "family_caregiver") return ["children", "elder"];
  if (isHighSchool(specializationId)) return ["none", "elder"];
  return [...CARE];
}

/** LifeBackgroundData.ResidenceOptions */
export function residenceOptions(
  relationship?: string | null,
  specializationId?: string | null,
): string[] {
  if (isHighSchool(specializationId) || relationship === "single" || relationship === "divorced") {
    return ["alone", "with_parents", "shared"];
  }
  return [...RESIDENCES];
}

/** LifeBackgroundData.ResidenceCost */
export function residenceCost(residence?: string, relationship?: string): number {
  if (residence === "alone") return HOUSING_COSTS.alone;
  if (residence === "shared") return HOUSING_COSTS.shared;
  if (residence === "with_partner" && relationship === "dating") {
    return HOUSING_COSTS.partnerDatingRent;
  }
  if (residence === "with_partner" && relationship === "married") {
    return HOUSING_COSTS.partnerMarriedMortgage;
  }
  return 0;
}

/** LifeBackgroundData.EstimatedMonthlyLivingCost (display estimate). */
export function estimatedMonthlyLivingCost(background?: LifeBackground | null): number {
  if (!background) return 0;
  let total = residenceCost(background.residence, background.relationship);
  if (background.care === "children") total += LIVING_COSTS.childEstimate;
  else if (background.care === "elder") total += LIVING_COSTS.elderEstimate;
  else if (background.divorceObligation === "alimony") total += LIVING_COSTS.alimony;
  if (background.pet === "has_pet") total += LIVING_COSTS.pet;
  return total;
}

/** LifeBackgroundData.Normalize — repairs illegal combinations in place-copy. */
export function normalizeLifeBackground(
  background: LifeBackground,
  identityId?: string | null,
  specializationId?: string | null,
): LifeBackground {
  const normalized = { ...background };
  if (isHighSchool(specializationId)) {
    if (normalized.relationship === "married" || normalized.relationship === "divorced") {
      normalized.relationship = "single";
    }
    if (normalized.residence === "with_partner") normalized.residence = "with_parents";
    if (normalized.care === "children") normalized.care = "none";
  }
  if (
    (normalized.relationship === "single" || normalized.relationship === "divorced") &&
    normalized.residence === "with_partner"
  ) {
    normalized.residence = "alone";
  }
  if (identityId === "family_caregiver" && normalized.care === "none") {
    normalized.care = careOptions(identityId, specializationId)[0]!;
  }
  return normalized;
}

/** LifeBackgroundData.Random (rand: () => [0,1)) */
export function randomLifeBackground(
  identityId: string | null,
  specializationId: string | null,
  rand: () => number,
): LifeBackground {
  const pick = (options: string[]) => options[Math.floor(rand() * options.length)]!;
  const relationship = pick(relationshipOptions(specializationId));
  return normalizeLifeBackground(
    {
      relationship,
      residence: pick(residenceOptions(relationship, specializationId)),
      care: pick(careOptions(identityId, specializationId)),
      pet: pick(PETS),
    },
    identityId,
    specializationId,
  );
}

/** LifeBackgroundData.Tags */
export function lifeBackgroundTags(background: LifeBackground): string[] {
  return [
    `relationship:${background.relationship}`,
    `residence:${background.residence}`,
    `care:${background.care}`,
    `pet:${background.pet}`,
  ];
}

export type BodyTypeId = "puff" | "slim" | "soft";
export type StrengthLabelId = "swap_hands" | "barely_carry";
export type EnduranceLabelId = "negotiate_stairs" | "three_minute_battery";

export interface InitialProfile {
  health: number;
  energy: number;
  stress: number;
  bodyType: BodyTypeId;
  strengthLabel: StrengthLabelId;
  enduranceLabel: EnduranceLabelId;
  /** i18n key of the current entry reason (specialization first). */
  entryReasonKey: string;
  occupationalConditionId: string;
}

const BODY_TYPES: Record<string, BodyTypeId> = {
  office_worker: "puff",
  student: "slim",
  public_institution: "soft",
  platform_worker: "slim",
  family_caregiver: "soft",
  freelancer: "puff",
};

/** RegistrationData.BuildProfile (stats/body labels/entry reason). */
export function buildInitialProfile(
  registration: RegistrationContent,
  occupational: OccupationalConditionContent,
  identityId: string,
  specializationId: string | null,
  reasonIndex: number,
): InitialProfile | null {
  const base = registration.baseStats[identityId];
  if (!base) return null;
  const adjustment =
    (specializationId && registration.specializationAdjustments[specializationId]) || {};
  const clamp = (v: number) => Math.max(0, Math.min(100, v));
  const health = clamp(base.health + (adjustment.health ?? 0));
  const energy = clamp(base.energy + (adjustment.energy ?? 0));
  const stress = clamp(base.stress + (adjustment.stress ?? 0));
  const reasons =
    (specializationId && registration.specializationEntryReasons[specializationId]) ||
    registration.entryReasons[identityId] ||
    [];
  const entryReasonKey = reasons[(((reasonIndex || 1) - 1) % reasons.length + reasons.length) % reasons.length] ?? "";
  return {
    health,
    energy,
    stress,
    bodyType: BODY_TYPES[identityId] ?? "soft",
    strengthLabel: health < 60 ? "swap_hands" : "barely_carry",
    enduranceLabel: energy < 45 ? "negotiate_stairs" : "three_minute_battery",
    entryReasonKey,
    occupationalConditionId:
      occupational[identityId]?.conditionId ?? occupational.student!.conditionId,
  };
}

/** RareTalentData.Draw — weighted roll 1..100. */
export function drawRareTalent(items: RareTalentItem[], roll: number): RareTalentItem {
  let cursor = 0;
  for (const talent of items) {
    cursor += talent.weight;
    if (roll <= cursor) return talent;
  }
  return items[items.length - 1]!;
}

/** SetupView.UpdateValidation — first missing piece, or "ready". */
export type SetupValidation =
  | "name"
  | "gender"
  | "identity"
  | "specialization"
  | "lifeBackground"
  | "ready";

export function validateSetup(input: {
  name: string;
  gender: string | null;
  identity: string | null;
  specialization: string | null;
  hasSpecializations: boolean;
  lifeBackground: LifeBackground | null;
}): SetupValidation {
  if (input.name.trim() === "") return "name";
  if (!input.gender) return "gender";
  if (!input.identity) return "identity";
  if (input.hasSpecializations && !input.specialization) return "specialization";
  if (!input.lifeBackground) return "lifeBackground";
  return "ready";
}
