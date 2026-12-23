// Validation for the extracted full-port content (src/content + src/locales).
//
// Checks:
//  (a) effect-type and condition inventory, classified against the jam
//      subset (core-inventory §2/§4): core / review / out-of-scope.
//      Out-of-scope references are reported, never silently removed.
//  (b) npcId / eventId references that point outside the extracted subset.
//  (c) en.json missing keys and empty placeholders.
//  (d) zh.json keys vs keys actually referenced from content, and any
//      Chinese copy left behind in content JSON.
//
// Writes tools/validation-report.md and prints a JSON summary.
// Exit code 1 only on hard errors (Chinese left in content, duplicate
// event ids, zh/content key mismatch, en missing keys). Empty en
// placeholders and out-of-scope references are warnings by design.
//
// Usage: node tools/validate.mjs   (from h5/)

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const TOOLS_DIR = path.dirname(fileURLToPath(import.meta.url));
const H5_DIR = path.resolve(TOOLS_DIR, "..");
const CONTENT_DIR = path.join(H5_DIR, "src", "content");
const LOCALES_DIR = path.join(H5_DIR, "src", "locales");

const JAM_NPCS = [
  "jing_tai", "tang_bo", "levi", "lu_si", "hao_tiantian", "kun_kun", "bi_yi",
  "lin_wen", "a_ruo", "zhou_kai_dan", "zhou_xu", "qiao_mian", "dai_quan",
  "zhen_ziran", "chi_zhou", "he_zu", "chang_xie", "gu_huan", "yue_zhen",
];
const HAS_HANZI = /[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]/;
const HAS_CJK_PUNCT = /[\u3000-\u303f\uff00-\uffef]/;

// --- Jam classification (core-inventory §2 EffectExecutor row, §4 scope) ---
const EFFECT_TIERS = {
  // Domain SUPPORTED_EFFECT_TYPES (src/domain/effects.ts): every effect
  // type in extracted content must be implemented there or in the engine
  // guarded layer. Unclassified = hard error (phase 2).
  core: [
    "STATE_DELTA", "ABNORMAL_PART", "ADD_FACT", "ADD_TENDENCY", "ADD_RELATION",
    "SET_NPC_TRUST", "ADD_NPC_AFFINITY", "ADD_NPC_COUNTER", "ADD_NPC_FLAG",
    "SET_NPC_STATE", "SET_NPC_STATE_BY_RELATIONSHIP", "SET_NPC_STORY_STAGE",
    "SET_NPC_AWARENESS", "SET_NPC_LOCATIONS", "SET_RELATIONSHIP_RESULT",
    "QUEUE_NPC_EVENT", "ADD_SHARED_EXPERIENCE", "ADD_MONEY",
    "SET_NPC_AVAILABILITY", "UNLOCK_TRAINING_LOCATION",
    "DEFER_TRAINING_LOCATION_UNLOCK", "ADD_INJURY_RISK_REDUCTION_CHARGE",
    "ADD_INJURY_RISK_INCREASE_CHARGE", "SHORTEN_ANOMALY_RECOVERY",
    "ADD_JING_TAI_RECORD", "UNLOCK_BODY_AGENT_READER",
    "SET_BODY_AGENT_EXPRESSION", "ZHOU_RECORD_SPEND", "ZHOU_CLOSE_ROMANCE",
    "UNLOCK_ARUO_VENDING",
    // CareerMajor / LifeStatusMajor service layer (phase 2).
    "ADD_CAREER_TAG", "ADD_LIFE_MAJOR_TAG", "CHANGE_LIFE_STATUS",
    "QUEUE_LIFE_FOLLOWUP", "START_CHILD_PLAN", "ADD_CAREER_MODIFIER",
    "ADJUST_MONTHLY_INCOME", "CHANGE_CAREER", "ENTER_UNEMPLOYMENT",
    "ROLL_UNEMPLOYMENT",
  ],
  review: [],
  out: [],
};
const CONDITION_KEY_TIERS = {
  // NpcEventService.ConditionsMet keys implemented in engine/conditions.ts.
  core: [
    "minTrust", "maxTrust", "minInteractions", "minMonthsSinceIntroduction",
    "minMonthsSinceLastSeen", "minStoryStage", "introCompleted",
    "requiredEvents", "requiredAnyEvents", "excludedEvents", "requiredFlags",
    "excludedFlags", "requiredRelationshipResult",
    "requiredAnyRelationshipResults", "requiredNoRelationshipResult",
    "requiredNpcRelationshipResults", "requiredIntroducedNpcIds",
    "requiredUnintroducedNpcIds", "requiredAvailableNpcIds",
    "requiredGlobalEvents", "requiredAnyGlobalEvents",
    "minMonthsSinceGlobalEvent", "minMonthsSinceAnyGlobalEvent",
    "requiredIdentityCategories", "excludedIdentityCategories",
    "requiredEnhancementUnlocked", "minEnhancementUses",
    "maxEnhancementUses", "minMonthsSinceEnhancementUnlock",
    "anomalyLevelAtLeast", "healthAtMost", "healthAtLeast", "energyAtLeast",
    "stressAtMost", "noActiveAnomalies", "noActiveLover", "discoveredNpc",
    "requiredCurrentState", "minMonthsSinceNpcFlag",
  ],
  review: [
    // Degraded until their phase lands (documented in conditions.ts):
    // training locations (phase 3), body-agent guide (phase 5).
    "requiredTrainingLocationCondition", "requiredLocationHandledVisits",
    "requiredBodyAgentGuideCompleted", "requiredBodyAgentReader",
  ],
  out: [],
};
// ConditionEvaluator typed conditions (core/ConditionEvaluator.lua).
const TYPED_CONDITIONS = [
  "IDENTITY_SUBTYPE", "IDENTITY_CATEGORY", "LIFE_TAG", "LIFE_BACKGROUND",
  "MONTH_AT_LEAST", "MONTH_EQUALS", "YEAR_EQUALS", "FACT", "NPC_STAGE",
  "TENDENCY_AT_LEAST",
];

const tierOf = (tiers, name) =>
  Object.entries(tiers).find(([, list]) => list.includes(name))?.[0] ?? "unclassified";

// ---------------------------------------------------------------------------

const contentFiles = fs.readdirSync(CONTENT_DIR).filter((f) => f.endsWith(".json")).sort();
const content = Object.fromEntries(
  contentFiles.map((f) => [f, JSON.parse(fs.readFileSync(path.join(CONTENT_DIR, f), "utf8"))]),
);
const zh = JSON.parse(fs.readFileSync(path.join(LOCALES_DIR, "zh.json"), "utf8"));
const en = JSON.parse(fs.readFileSync(path.join(LOCALES_DIR, "en.json"), "utf8"));

const hardErrors = [];
const bump = (map, key, example) => {
  if (!map.has(key)) map.set(key, { count: 0, examples: [] });
  const e = map.get(key);
  e.count++;
  if (example && e.examples.length < 6 && !e.examples.includes(example)) e.examples.push(example);
};

const effectTypes = new Map();
const conditionKeys = new Map();
const typedConditions = new Map();
const npcRefs = new Map(); // npcId -> {count, examples}
const eventRefs = new Map(); // referenced eventId -> {count, examples}
const locationRefs = new Map();
const referencedKeys = new Map(); // i18n key -> count in content
const hanziLeftovers = [];
const cjkPunctOnly = new Map();
const emptyListLikeFields = new Map();
const eventIds = new Map(); // id -> file
const duplicateChoiceIds = [];

const LIST_LIKE_FIELDS = new Set([
  "npcIds", "participants", "locationIds", "effects", "choices",
  "requiredEvents", "excludedEvents", "homeLocations", "tags", "facts",
]);

function noteNpcRef(id, where) {
  if (typeof id === "string") bump(npcRefs, id, where);
}
function noteEventRef(id, where) {
  if (typeof id === "string") bump(eventRefs, id, where);
}

// Walk everything; `eventId` tracks the enclosing event for examples.
function walk(node, file, atPath, eventId) {
  if (typeof node === "string") {
    if (HAS_HANZI.test(node)) hanziLeftovers.push({ file, atPath, text: node.slice(0, 60) });
    else if (HAS_CJK_PUNCT.test(node)) bump(cjkPunctOnly, node, `${file}:${atPath}`);
    if (node in zh) bump(referencedKeys, node, null);
    return;
  }
  if (Array.isArray(node)) {
    node.forEach((item, i) => walk(item, file, `${atPath}[${i}]`, eventId));
    return;
  }
  if (!node || typeof node !== "object") return;

  const isEvent =
    typeof node.id === "string" && typeof node.title === "string" && typeof node.body === "string";
  if (isEvent) {
    if (eventIds.has(node.id)) {
      hardErrors.push(`duplicate event id ${node.id} in ${file} and ${eventIds.get(node.id)}`);
    }
    eventIds.set(node.id, file);
    eventId = node.id;
    const seen = new Set();
    for (const c of node.choices ?? []) {
      if (seen.has(c.id)) duplicateChoiceIds.push(`${node.id}/${c.id}`);
      seen.add(c.id);
    }
  }
  const where = eventId ?? `${file}:${atPath}`;

  // Effects live in `effects` arrays; typed conditions in `conditions` arrays.
  if (Array.isArray(node.effects)) {
    for (const eff of node.effects) {
      if (eff && typeof eff.type === "string") bump(effectTypes, eff.type, where);
      if (eff?.type === "QUEUE_NPC_EVENT") noteEventRef(eff.eventId, where);
    }
  }
  if (Array.isArray(node.conditions)) {
    for (const cond of node.conditions) {
      if (cond && typeof cond.type === "string") bump(typedConditions, cond.type, where);
    }
  } else if (node.conditions && typeof node.conditions === "object") {
    for (const k of Object.keys(node.conditions)) bump(conditionKeys, k, where);
  }

  noteNpcRef(node.npcId, where);
  noteNpcRef(node.eventNpcId, where);
  noteNpcRef(node.conditionNpcId, where);
  noteNpcRef(node.requiredBodyAgentReader, where);
  for (const f of ["npcIds", "participants", "requiredIntroducedNpcIds",
    "requiredUnintroducedNpcIds", "requiredAvailableNpcIds"]) {
    if (Array.isArray(node[f])) node[f].forEach((id) => noteNpcRef(id, where));
  }
  if (node.requiredNpcRelationshipResults && typeof node.requiredNpcRelationshipResults === "object") {
    Object.keys(node.requiredNpcRelationshipResults).forEach((id) => noteNpcRef(id, where));
  }
  for (const f of ["requiredEvents", "excludedEvents", "requiredGlobalEvents", "requiredAnyGlobalEvents"]) {
    if (Array.isArray(node[f])) node[f].forEach((id) => noteEventRef(id, where));
  }
  if (typeof node.locationId === "string") bump(locationRefs, node.locationId, where);
  if (Array.isArray(node.locationIds)) node.locationIds.forEach((id) => bump(locationRefs, id, where));
  if (Array.isArray(node.homeLocations)) node.homeLocations.forEach((id) => bump(locationRefs, id, where));

  for (const [field, value] of Object.entries(node)) {
    if (LIST_LIKE_FIELDS.has(field) && value && typeof value === "object" &&
        !Array.isArray(value) && Object.keys(value).length === 0) {
      bump(emptyListLikeFields, field, where);
    }
    walk(value, file, `${atPath}.${field}`, eventId);
  }
}

for (const [file, data] of Object.entries(content)) walk(data, file, "$", null);

// Engine-authored copy (quiet-month fallback, jing_tai rescue) lives in
// TS string literals, not content JSON; count those keys as referenced.
for (const ENGINE_DIR of [
  path.join(H5_DIR, "src", "engine"),
  path.join(H5_DIR, "src", "domain"),
]) {
  if (!fs.existsSync(ENGINE_DIR)) continue;
  const scan = (dir) => {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, entry.name);
      if (entry.isDirectory()) scan(p);
      else if (entry.name.endsWith(".ts")) {
        const src = fs.readFileSync(p, "utf8");
        for (const m of src.matchAll(/"([a-zA-Z0-9_.]+)"/g)) {
          if (m[1] in zh) bump(referencedKeys, m[1], null);
        }
      }
    }
  };
  scan(ENGINE_DIR);
}

// --- i18n consistency ---
const orphanZhKeys = Object.keys(zh).filter((k) => !referencedKeys.has(k));
const enMissing = Object.keys(zh).filter((k) => !(k in en));
const enEmpty = Object.keys(en).filter((k) => en[k] === "");
const enStale = Object.keys(en).filter((k) => !(k in zh));
if (hanziLeftovers.length) hardErrors.push(`${hanziLeftovers.length} Chinese strings left in content`);
if (orphanZhKeys.length) hardErrors.push(`${orphanZhKeys.length} zh keys not referenced from content`);
if (enMissing.length) hardErrors.push(`${enMissing.length} zh keys missing from en.json`);
if (duplicateChoiceIds.length) hardErrors.push(`duplicate choice ids: ${duplicateChoiceIds.join(", ")}`);

// Placeholder audit: every {xxx} in locale copy must have a known
// interpolation path (relationRecord {value} via engine ResultTextLine
// params; endingComments {subject} via player name in endingScreen).
// UI strings placeholders must only be rendered through fmt().
const KNOWN_LOCALE_PLACEHOLDERS = new Set(["value", "subject"]);
for (const [name, dict] of [["zh", zh], ["en", en]]) {
  for (const [k, v] of Object.entries(dict)) {
    for (const m of String(v).matchAll(/\{(\w+)(?::\d+)?\}/g)) {
      if (!KNOWN_LOCALE_PLACEHOLDERS.has(m[1])) {
        hardErrors.push(`unknown placeholder {${m[1]}} in ${name}.json ${k}`);
      }
    }
    if (/%[sd]|\{\d+\}/.test(String(v))) {
      hardErrors.push(`unsupported placeholder style in ${name}.json ${k}`);
    }
  }
}
const stringsSrc = fs.readFileSync(path.join(H5_DIR, "src", "ui", "strings.ts"), "utf8");
const appSrc = fs.readFileSync(path.join(H5_DIR, "src", "ui", "app.ts"), "utf8");
const placeholderUiKeys = new Set(
  [...stringsSrc.matchAll(/(\w+):\s*"[^"]*\{\w+/g)].map((m) => m[1]));
for (const k of placeholderUiKeys) {
  for (const m of appSrc.matchAll(new RegExp(`.{0,20}u\\("${k}"\\)`, "g"))) {
    if (!m[0].includes("fmt(")) {
      hardErrors.push(`UI string ${k} has placeholders but is rendered without fmt()`);
    }
  }
}

for (const [name] of effectTypes) {
  if (tierOf(EFFECT_TIERS, name) === "unclassified") {
    hardErrors.push(`unclassified effect type ${name} (not implemented)`);
  }
}
for (const [name] of conditionKeys) {
  if (tierOf(CONDITION_KEY_TIERS, name) === "unclassified") {
    hardErrors.push(`unclassified condition key ${name} (not implemented)`);
  }
}
for (const [name] of typedConditions) {
  if (!TYPED_CONDITIONS.includes(name)) {
    hardErrors.push(`unknown typed condition ${name}`);
  }
}
const missingNpcRefs = [...npcRefs.entries()].filter(([id]) => !JAM_NPCS.includes(id));
const missingEventRefs = [...eventRefs.entries()].filter(([id]) => !eventIds.has(id));

// ---------------------------------------------------------------------------
// Report
// ---------------------------------------------------------------------------

const table = (headers, rows) =>
  [`| ${headers.join(" | ")} |`, `| ${headers.map(() => "---").join(" | ")} |`,
   ...rows.map((r) => `| ${r.join(" | ")} |`)].join("\n");

const tierRows = (map, tiers) =>
  [...map.entries()]
    .sort((a, b) => b[1].count - a[1].count)
    .map(([name, e]) => [name, tierOf(tiers, name), e.count, e.examples.join(", ")]);

const lines = [];
lines.push("# Full-port content validation report", "");
lines.push(`Generated by \`node tools/validate.mjs\` from \`src/content/*.json\` + \`src/locales/*.json\`.`, "");
lines.push(`- Content files: ${contentFiles.join(", ")}`);
lines.push(`- Events: ${eventIds.size}`);
lines.push(`- i18n keys: zh ${Object.keys(zh).length}, en ${Object.keys(en).length}, ` +
  `en empty placeholders ${enEmpty.length}, en missing ${enMissing.length}, en stale ${enStale.length}`);
lines.push(`- Hard errors: ${hardErrors.length ? hardErrors.join("; ") : "none"}`, "");

lines.push("## Effect types in extracted data", "");
lines.push("Tier: `core` = implemented in domain/effects.ts or the engine " +
  "guarded layer, `review` = documented degradation until its phase lands, " +
  "`unclassified` = hard error.", "");
lines.push(table(["effect type", "tier", "count", "example events"], tierRows(effectTypes, EFFECT_TIERS)), "");

lines.push("## Condition fields (dict-style `conditions`)", "");
lines.push(table(["condition key", "tier", "count", "example events"], tierRows(conditionKeys, CONDITION_KEY_TIERS)), "");

lines.push("## Typed conditions (ConditionEvaluator)", "");
lines.push(typedConditions.size
  ? table(["type", "known", "count", "examples"],
      [...typedConditions.entries()].map(([t, e]) =>
        [t, TYPED_CONDITIONS.includes(t) ? "yes" : "NO", e.count, e.examples.join(", ")]))
  : "None in the extracted subset (all conditions are dict-style).", "");

lines.push("## npcId references outside the 19-NPC cast", "");
lines.push(missingNpcRefs.length
  ? table(["npcId", "refs", "referenced from"],
      missingNpcRefs.sort((a, b) => b[1].count - a[1].count)
        .map(([id, e]) => [id, e.count, e.examples.join(", ")]))
  : "None.", "");

lines.push("## eventId references not in the extracted subset", "");
lines.push("Includes global-event ids owned by cut NPCs; events gated on them " +
  "can never fire unless the engine treats missing globals specially.", "");
lines.push(missingEventRefs.length
  ? table(["eventId", "refs", "referenced from"],
      missingEventRefs.sort((a, b) => b[1].count - a[1].count)
        .map(([id, e]) => [id, e.count, e.examples.join(", ")]))
  : "None.", "");

lines.push("## Location ids referenced", "");
lines.push(table(["locationId", "refs", "examples"],
  [...locationRefs.entries()].sort((a, b) => b[1].count - a[1].count)
    .map(([id, e]) => [id, e.count, e.examples.join(", ")])), "");

lines.push("## i18n consistency", "");
lines.push(`- zh keys referenced from content: ${referencedKeys.size} / ${Object.keys(zh).length}`);
lines.push(`- orphan zh keys: ${orphanZhKeys.length}${orphanZhKeys.length ? " — " + orphanZhKeys.slice(0, 20).join(", ") : ""}`);
lines.push(`- en missing keys: ${enMissing.length}, en empty placeholders: ${enEmpty.length}, en stale keys: ${enStale.length}`);
lines.push(`- Chinese strings left in content: ${hanziLeftovers.length}` +
  (hanziLeftovers.length ? "\n" + hanziLeftovers.map((h) => `  - ${h.file} ${h.atPath}: ${h.text}`).join("\n") : ""));
lines.push(`- Non-Chinese strings containing CJK punctuation (kept as-is): ${cjkPunctOnly.size}` +
  (cjkPunctOnly.size ? " — " + [...cjkPunctOnly.keys()].slice(0, 20).join(" / ") : ""));

lines.push("", "## Empty Lua tables serialized as {} in list-like fields", "");
lines.push("Lua cannot distinguish [] from {}; the domain layer must normalize " +
  "these fields (treat {} as empty list / empty condition set).", "");
lines.push(emptyListLikeFields.size
  ? table(["field", "occurrences", "examples"],
      [...emptyListLikeFields.entries()].map(([f, e]) => [f, e.count, e.examples.join(", ")]))
  : "None.", "");

fs.writeFileSync(path.join(TOOLS_DIR, "validation-report.md"), lines.join("\n") + "\n");

console.log(JSON.stringify({
  events: eventIds.size,
  effectTypes: Object.fromEntries([...effectTypes.entries()].map(([t, e]) =>
    [t, { tier: tierOf(EFFECT_TIERS, t), count: e.count }])),
  conditionKeys: Object.fromEntries([...conditionKeys.entries()].map(([t, e]) =>
    [t, { tier: tierOf(CONDITION_KEY_TIERS, t), count: e.count }])),
  typedConditions: Object.fromEntries([...typedConditions.entries()].map(([t, e]) => [t, e.count])),
  npcRefsOutsideSubset: Object.fromEntries(missingNpcRefs.map(([id, e]) => [id, e.count])),
  eventRefsMissing: Object.fromEntries(missingEventRefs.map(([id, e]) => [id, e.count])),
  locationRefs: Object.fromEntries([...locationRefs.entries()].map(([id, e]) => [id, e.count])),
  i18n: {
    zhKeys: Object.keys(zh).length,
    referencedFromContent: referencedKeys.size,
    orphanZhKeys: orphanZhKeys.length,
    enMissing: enMissing.length,
    enEmptyPlaceholders: enEmpty.length,
    enStale: enStale.length,
    hanziLeftInContent: hanziLeftovers.length,
  },
  hardErrors,
}, null, 2));

if (hardErrors.length) process.exitCode = 1;
