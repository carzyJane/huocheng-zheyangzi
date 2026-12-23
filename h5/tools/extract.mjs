// Data extraction pipeline for the Live Like This H5 jam build.
//
// Executes the original Lua data files (scripts/data/*.lua) in fengari
// (pure-JS Lua VM), selects the jam subset (core-inventory §4), replaces
// every Chinese string with an i18n key, and writes:
//   src/content/*.json   structure + keys, no Chinese copy
//   src/locales/zh.json  key -> original Chinese text
//   src/locales/en.json  key -> English text ("" placeholder; existing
//                        translations are preserved across re-runs)
//
// Usage: node tools/extract.mjs   (from h5/)
// Output is deterministic: object keys sorted, arrays keep source order.

import { createRequire } from "node:module";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const require = createRequire(import.meta.url);
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require("fengari");

const TOOLS_DIR = path.dirname(fileURLToPath(import.meta.url));
const H5_DIR = path.resolve(TOOLS_DIR, "..");
const REPO_DIR = path.resolve(H5_DIR, "..");
const SCRIPTS_DIR = path.join(REPO_DIR, "scripts");
const CONTENT_DIR = path.join(H5_DIR, "src", "content");
const LOCALES_DIR = path.join(H5_DIR, "src", "locales");

// Full port (2026-12-23): all 19 NPCs in original NpcData.Order.
const ALL_NPCS = [
  "jing_tai", "tang_bo", "levi", "lu_si", "hao_tiantian", "kun_kun", "bi_yi",
  "lin_wen", "a_ruo", "zhou_kai_dan", "zhou_xu", "qiao_mian", "dai_quan",
  "zhen_ziran", "chi_zhou", "he_zu", "chang_xie", "gu_huan", "yue_zhen",
];

// ---------------------------------------------------------------------------
// Lua execution
// ---------------------------------------------------------------------------

const stats = {
  requiredModules: new Set(),
  stubbedModules: new Set(),
  functionsSkipped: [], // {file, path}
  emptyTables: 0,
  mixedTables: [], // {file, path, keys}
  arrayHoles: 0,
};

// Run one Lua file in a fresh VM. `require("a.b")` resolves to
// scripts/a/b.lua and executes it for real; only if the file does not
// exist do we hand back an empty-table stub (recorded in stats).
function runLuaFile(relPath) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);

  const loadAndRun = (absPath, label) => {
    const src = fs.readFileSync(absPath, "utf8");
    let st = lauxlib.luaL_loadstring(L, to_luastring(src));
    if (st !== lua.LUA_OK) throw new Error(`load ${label}: ${to_jsstring(lua.lua_tostring(L, -1))}`);
    st = lua.lua_pcall(L, 0, 1, 0);
    if (st !== lua.LUA_OK) throw new Error(`run ${label}: ${to_jsstring(lua.lua_tostring(L, -1))}`);
  };

  lua.lua_pushjsfunction(L, (L2) => {
    const mod = to_jsstring(lua.lua_tostring(L2, 1));
    stats.requiredModules.add(mod);
    const abs = path.join(SCRIPTS_DIR, mod.replace(/\./g, "/") + ".lua");
    if (!fs.existsSync(abs)) {
      stats.stubbedModules.add(mod);
      lua.lua_newtable(L2);
      return 1;
    }
    loadAndRun(abs, mod);
    return 1;
  });
  lua.lua_setglobal(L, to_luastring("require"));

  loadAndRun(path.join(SCRIPTS_DIR, relPath), relPath);
  const value = luaToJs(L, -1, relPath, "$");
  lua.lua_close(L);
  return value;
}

// Serialize the Lua value at stack index `idx` to plain JS.
// - Pure 1..n integer-keyed tables -> arrays (0-based).
// - Other tables -> objects (numeric keys stringified; counted as mixed).
// - Empty tables -> {} (Lua cannot distinguish [] from {}; consumers
//   must normalize fields they know are lists, e.g. npcIds/conditions).
// - Functions -> dropped (undefined), recorded in stats.
// - nil fields simply do not exist in Lua tables, so they vanish.
function luaToJs(L, idx, file, atPath) {
  const t = lua.lua_type(L, idx);
  switch (t) {
    case lua.LUA_TNIL:
      return undefined;
    case lua.LUA_TBOOLEAN:
      return lua.lua_toboolean(L, idx) === true;
    case lua.LUA_TNUMBER:
      return lua.lua_tonumber(L, idx);
    case lua.LUA_TSTRING:
      return to_jsstring(lua.lua_tostring(L, idx));
    case lua.LUA_TFUNCTION:
      stats.functionsSkipped.push({ file, path: atPath });
      return undefined;
    case lua.LUA_TTABLE: {
      const abs = lua.lua_absindex(L, idx);
      const entries = [];
      lua.lua_pushnil(L);
      while (lua.lua_next(L, abs) !== 0) {
        const k = luaToJs(L, -2, file, atPath);
        const v = luaToJs(L, -1, file, `${atPath}.${String(k)}`);
        entries.push([k, v]);
        lua.lua_pop(L, 1);
      }
      if (entries.length === 0) {
        stats.emptyTables++;
        return {};
      }
      const isArray = entries.every(
        ([k]) => Number.isInteger(k) && k >= 1 && k <= entries.length,
      );
      if (isArray) {
        const arr = new Array(entries.length).fill(null);
        for (const [k, v] of entries) {
          if (v === undefined) stats.arrayHoles++;
          else arr[k - 1] = v;
        }
        return arr;
      }
      if (entries.some(([k]) => typeof k === "number")) {
        stats.mixedTables.push({ file, path: atPath, keys: entries.map(([k]) => String(k)) });
      }
      const obj = {};
      for (const [k, v] of entries) if (v !== undefined) obj[String(k)] = v;
      return obj;
    }
    default:
      stats.functionsSkipped.push({ file, path: `${atPath} (lua type ${t})` });
      return undefined;
  }
}

// ---------------------------------------------------------------------------
// Jam subset selection (core-inventory §4)
// ---------------------------------------------------------------------------

function selectSubsets() {
  const npcEventFiles = {
    jing_tai: "data/JingTaiEventData.lua",
    lin_wen: "data/LinWenEventData.lua",
    bi_yi: "data/BiYiEventData.lua",
    kun_kun: "data/KunKunEventData.lua",
    tang_bo: "data/TangBoEventData.lua",
    lu_si: "data/LuSiEventData.lua",
    hao_tiantian: "data/HaoTiantianEventData.lua",
    a_ruo: "data/ARuoEventData.lua",
    zhou_xu: "data/ZhouXuEventData.lua",
    zhou_kai_dan: "data/ZhouKaidanEventData.lua",
  };
  const out = {};
  const seenEventIds = new Set();
  const claim = (events) => (events ?? []).filter((e) => {
    if (!e || typeof e.id !== "string" || seenEventIds.has(e.id)) return false;
    seenEventIds.add(e.id);
    return true;
  });

  for (const [npcId, file] of Object.entries(npcEventFiles)) {
    out[`events-npc-${npcId.replace(/_/g, "-")}.json`] = {
      rootKey: null, // events key themselves by id
      data: claim(runLuaFile(file).Events),
    };
  }

  // NpcEventData.lua is the master aggregate (588 events): Levi's chain,
  // the remaining NPCs without dedicated files (qiao_mian, dai_quan,
  // zhen_ziran, chi_zhou, he_zu, chang_xie, gu_huan, yue_zhen), cross-NPC
  // and shared-pool events. Dedupe against dedicated files, split the rest
  // by eventNpcId; events with no owner go to the shared pool file.
  const aggregate = claim(runLuaFile("data/NpcEventData.lua").Events);
  const byNpc = new Map();
  const shared = [];
  for (const e of aggregate) {
    if (typeof e.eventNpcId === "string" && ALL_NPCS.includes(e.eventNpcId)) {
      if (!byNpc.has(e.eventNpcId)) byNpc.set(e.eventNpcId, []);
      byNpc.get(e.eventNpcId).push(e);
    } else shared.push(e);
  }
  for (const [npcId, events] of byNpc) {
    const file = `events-npc-${npcId.replace(/_/g, "-")}.json`;
    if (out[file]) out[file].data = [...out[file].data, ...events];
    else out[file] = { rootKey: null, data: events };
  }
  out["events-shared.json"] = { rootKey: null, data: shared };

  // Shared / system event pools (full port phase 1: extracted + translated;
  // dedicated system services wire them in later phases).
  const pools = {
    "events-venue-short.json": "data/VenueShortNpcEventData.lua",
    "events-special-location.json": "data/SpecialLocationNpcEventData.lua",
    "events-new-special-location.json": "data/NewSpecialLocationNpcEventData.lua",
    "events-relationship-post.json": "data/RelationshipPostEventData.lua",
    "events-former-lover.json": "data/FormerLoverEventData.lua",
    "events-body-echo.json": "data/BodyEchoEventData.lua",
    "events-small-accident.json": "data/SmallBodyAccidentData.lua",
    "events-injury-compensation.json": "data/InjuryCompensationEventData.lua",
  };
  for (const [file, lua] of Object.entries(pools)) {
    out[file] = { rootKey: null, data: claim(runLuaFile(lua).Events) };
  }

  const trainingLoc = runLuaFile("data/TrainingLocationEventData.lua");
  out["events-training-location.json"] = {
    rootKey: "trainingLocation",
    data: {
      normalEvents: claim(Object.values(trainingLoc.NormalEvents ?? {}).flat()),
      unlockEvents: claim(Object.values(trainingLoc.UnlockEvents ?? {}).flat()),
    },
  };

  out["gym-observations.json"] = {
    rootKey: "gymObservation",
    data: { entries: runLuaFile("data/GymObservationData.lua").Entries },
  };

  // Career major events: full set (jam kept only minCareerMonths<=12).
  out["events-career-major.json"] = {
    rootKey: "careerMajor",
    data: { events: claim(runLuaFile("data/CareerMajorEventData.lua").Events) },
  };
  out["events-life-status-major.json"] = {
    rootKey: "lifeStatusMajor",
    data: { events: claim(runLuaFile("data/LifeStatusMajorEventData.lua").Events) },
  };

  const body = runLuaFile("data/BodyEventData.lua");
  out["events-body.json"] = {
    rootKey: "body",
    data: {
      events: claim(body.Events),
      followupEvents: claim(body.FollowupEvents),
      waistBlockEvent: body.WaistBlockEvent,
      partLabels: body.PartLabels,
    },
  };
  if (body.WaistBlockEvent?.id) seenEventIds.add(body.WaistBlockEvent.id);

  const combo = runLuaFile("data/BodyComboEventData.lua");
  out["events-body-combo.json"] = {
    rootKey: "bodyCombo",
    data: { events: claim(combo.Events), waistLevelFourEmergency: combo.WaistLevelFourEmergency },
  };

  const career = runLuaFile("data/CareerEventData.lua");
  out["events-career.json"] = {
    rootKey: "career",
    data: { groups: career.Groups },
  };

  const npcData = runLuaFile("data/NpcData.lua");
  const npcs = {};
  for (const id of ALL_NPCS) npcs[id] = npcData.Npcs[id];
  out["npcs.json"] = {
    rootKey: "npc",
    data: npcs,
    wrap: (transformed) => ({ order: [...ALL_NPCS], npcs: transformed }),
  };

  const reg = runLuaFile("data/RegistrationData.lua");
  out["registration.json"] = {
    rootKey: "registration",
    data: {
      genders: reg.Genders,
      randomNames: reg.RandomNames,
      identities: reg.Identities,
      baseStats: reg.BaseStats,
      specializationAdjustments: reg.SpecializationAdjustments,
      entryReasons: reg.EntryReasons,
      specializationEntryReasons: reg.SpecializationEntryReasons,
    },
  };

  const lifeBg = runLuaFile("data/LifeBackgroundData.lua");
  out["life-background.json"] = {
    rootKey: "lifeBackground",
    data: {
      relationships: lifeBg.Relationships,
      residences: lifeBg.Residences,
      careResponsibilities: lifeBg.CareResponsibilities,
      pets: lifeBg.Pets,
    },
  };

  const talents = runLuaFile("data/RareTalentData.lua");
  out["rare-talents.json"] = {
    rootKey: "rareTalent",
    data: { maxDraws: talents.MaxFreeDraws, items: talents.Items },
  };

  const occ = runLuaFile("data/OccupationalConditionData.lua");
  const occupationalConditions = {};
  for (const [identity, cfg] of Object.entries(occ.Configs)) {
    occupationalConditions[identity] = {
      conditionId: cfg.conditionId,
      conditionName: cfg.conditionName,
      summary: cfg.summary,
      remarks: cfg.remarks,
    };
  }
  out["occupational-conditions.json"] = {
    rootKey: "occupationalCondition",
    data: occupationalConditions,
  };

  const defs = runLuaFile("data/Definitions.lua");
  out["definitions.json"] = {
    rootKey: "definitions",
    data: {
      wishes: defs.Wishes,
      annualCommitments: defs.AnnualCommitments.map((c) => ({
        ...c,
        hiddenWeeklyTargetRange: {
          min: c.hiddenWeeklyTargetRange[0],
          max: c.hiddenWeeklyTargetRange[1],
        },
      })),
      aftermathEvents: claim(defs.AftermathEvents),
      responseEvents: claim(Object.values(defs.ResponseEvents ?? {}).flat()),
    },
  };

  // Full economy data incl. shop/vending item tables (phase 4 wires shop).
  const eco = runLuaFile("data/EconomyData.lua");
  out["economy.json"] = {
    rootKey: "economy",
    data: {
      currencyName: eco.CurrencyName,
      currencyIcon: eco.CurrencyIcon,
      initialBalance: eco.InitialBalance,
      consumerPriceMultiplier: eco.ConsumerPriceMultiplier,
      gymJournalPurchaseMultiplier: eco.GymJournalPurchaseMultiplier,
      housing: eco.Housing,
      livingCosts: eco.LivingCosts,
      monthlyIncome: eco.MonthlyIncome,
      shopItems: eco.ShopItems,
      vendingItems: eco.VendingItems,
      storeItems: eco.StoreItems,
    },
  };

  return out;
}

// ---------------------------------------------------------------------------
// i18n transform: Chinese string -> key, original text -> zh locale
// ---------------------------------------------------------------------------

const HAS_HANZI = /[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]/;
// Builder-generated relation line, e.g. "林稳关系 +3" / "静态记录 -1".
// The numeric value also lives in the choice's ADD_RELATION effect, so the
// copy becomes a shared template with a {value} placeholder.
const RELATION_RECORD = /^(.+?(?:关系|记录)) ([+-]?\d+)$/;

// Repeated builder-injected strings that should share one key instead of
// one key per occurrence.
const SHARED_KEYS = new Map([
  ["♟ 人物事件", "event.badge.npc"],
  ["◈ 异常事件", "event.badge.systemAnomaly"],
  ["正面", "career.polarity.positive"],
  ["负面", "career.polarity.negative"],
  ["已发生", "career.status.occurred"],
  // BodyEventData.Choice builder defaults.
  ["身体留下了一点不舒服。", "event.body.defaultFeedback.anomaly"],
  ["你在身体把话说完以前调整了安排。", "event.body.defaultFeedback.adjusted"],
  // KunKunEventData.IntroChoice builder line.
  ["解锁人物：昆坤", "event.kun_kun.unlockNotice"],
]);

const zh = new Map(); // key -> Chinese text
const keyConflicts = [];
const zhByText = new Map(); // text -> Set of keys (duplicate-copy stats)

function registerKey(key, text) {
  if (zh.has(key) && zh.get(key) !== text) {
    keyConflicts.push({ key, a: zh.get(key), b: text });
  }
  zh.set(key, text);
  if (!zhByText.has(text)) zhByText.set(text, new Set());
  zhByText.get(text).add(key);
  return key;
}

const isEvent = (o) =>
  o && typeof o === "object" && !Array.isArray(o) &&
  typeof o.id === "string" && typeof o.title === "string" && typeof o.body === "string";

// ctx: { npcId } inherited from the enclosing event, for relation records.
function transform(node, keyPath, ctx) {
  if (typeof node === "string") {
    if (!HAS_HANZI.test(node)) return node;
    if (SHARED_KEYS.has(node)) return registerKey(SHARED_KEYS.get(node), node);
    const m = node.match(RELATION_RECORD);
    if (m && ctx.npcId) {
      return registerKey(`event.relationRecord.${ctx.npcId}`, `${m[1]} {value}`);
    }
    return registerKey(keyPath, node);
  }
  if (Array.isArray(node)) {
    return node.map((item, i) => {
      // Segment by id/value only when it is a slug (effect `value` fields
      // can be Chinese copy and must never leak into a key).
      const candidate =
        item && typeof item === "object" ? (item.id ?? item.value) : undefined;
      const seg =
        typeof candidate === "string" && /^[A-Za-z0-9][A-Za-z0-9_-]*$/.test(candidate)
          ? candidate
          : String(i + 1); // 1-based in keys, matching locale examples
      return transform(item, keyPath ? `${keyPath}.${seg}` : seg, ctx);
    });
  }
  if (node && typeof node === "object") {
    if (isEvent(node)) {
      const base = `event.${node.id}`;
      const evCtx = { npcId: node.eventNpcId ?? ctx.npcId };
      const out = {};
      for (const [field, value] of Object.entries(node)) {
        if (field === "choices" && Array.isArray(value)) {
          out.choices = value.map((choice) => transformChoice(choice, base, evCtx));
        } else {
          out[field] = transform(value, `${base}.${field}`, evCtx);
        }
      }
      return out;
    }
    const out = {};
    for (const [field, value] of Object.entries(node)) {
      // ABNORMAL_PART effect label duplicates body.partLabels[partId].
      if (node.type === "ABNORMAL_PART" && field === "label" && typeof value === "string") {
        out[field] = registerKey(`body.partLabels.${node.partId}`, value);
      } else {
        out[field] = transform(value, keyPath ? `${keyPath}.${field}` : field, ctx);
      }
    }
    return out;
  }
  return node; // number / boolean / null
}

function transformChoice(choice, eventBase, ctx) {
  const base = `${eventBase}.choice.${choice.id}`;
  const out = {};
  for (const [field, value] of Object.entries(choice)) {
    if (field === "text") {
      out[field] = transform(value, `${base}.label`, ctx);
    } else if (field === "resultText" && Array.isArray(value)) {
      // Shared/template lines (relation record, builder defaults) do not
      // consume a feedback number, so feedback.1 is the first real line.
      let n = 0;
      out[field] = value.map((line) => {
        const shared =
          typeof line === "string" &&
          (SHARED_KEYS.has(line) || (RELATION_RECORD.test(line) && ctx.npcId));
        return transform(line, `${base}.feedback.${shared ? 0 : ++n}`, ctx);
      });
    } else {
      out[field] = transform(value, `${base}.${field}`, ctx);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Deterministic JSON output
// ---------------------------------------------------------------------------

function sortDeep(value) {
  if (Array.isArray(value)) return value.map(sortDeep);
  if (value && typeof value === "object") {
    return Object.fromEntries(
      Object.keys(value).sort().map((k) => [k, sortDeep(value[k])]),
    );
  }
  return value;
}

function writeJson(absPath, value) {
  fs.mkdirSync(path.dirname(absPath), { recursive: true });
  fs.writeFileSync(absPath, JSON.stringify(sortDeep(value), null, 2) + "\n");
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

function main() {
  const subsets = selectSubsets();

  const fileSummaries = [];
  for (const [file, { rootKey, data, wrap }] of Object.entries(subsets)) {
    const transformed = wrap ? wrap(transform(data, rootKey, {})) : transform(data, rootKey, {});
    writeJson(path.join(CONTENT_DIR, file), transformed);
    fileSummaries.push(file);
  }

  if (keyConflicts.length > 0) {
    console.error("i18n key conflicts (same key, different text):", keyConflicts);
    process.exitCode = 1;
  }

  // theatre.* keys are a hand-maintained pack (content/theatre.json is not
  // generated here); preserve them across re-runs instead of dropping.
  const zhPath = path.join(LOCALES_DIR, "zh.json");
  const existingZh = fs.existsSync(zhPath) ? JSON.parse(fs.readFileSync(zhPath, "utf8")) : {};
  for (const [key, text] of Object.entries(existingZh)) {
    if (key.startsWith("theatre.") && !zh.has(key)) zh.set(key, text);
  }
  writeJson(zhPath, Object.fromEntries(zh));

  // en.json: keep existing translations, add "" placeholders for new keys.
  const enPath = path.join(LOCALES_DIR, "en.json");
  const existingEn = fs.existsSync(enPath) ? JSON.parse(fs.readFileSync(enPath, "utf8")) : {};
  const en = {};
  let preserved = 0;
  for (const key of zh.keys()) {
    en[key] = typeof existingEn[key] === "string" ? existingEn[key] : "";
    if (en[key] !== "") preserved++;
  }
  const droppedEn = Object.keys(existingEn).filter((k) => !zh.has(k)).length;
  writeJson(enPath, en);

  const hanziCount = [...zh.values()].join("").match(/[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]/g)?.length ?? 0;
  const duplicatedTexts = [...zhByText.entries()].filter(([, keys]) => keys.size > 1);

  const countEvents = (file) => {
    const d = JSON.parse(fs.readFileSync(path.join(CONTENT_DIR, file), "utf8"));
    if (Array.isArray(d)) return d.length;
    if (d.groups) return Object.values(d.groups).reduce((n, g) => n + g.length, 0);
    if (d.events) return d.events.length + (d.followupEvents?.length ?? 0) +
      (d.waistBlockEvent ? 1 : 0) + (d.waistLevelFourEmergency ? 1 : 0);
    return null;
  };

  console.log(JSON.stringify({
    contentFiles: fileSummaries.map((f) => ({ file: f, events: countEvents(f) })),
    totalEvents: fileSummaries.reduce((n, f) => n + (countEvents(f) ?? 0), 0),
    i18nKeys: zh.size,
    hanziInZh: hanziCount,
    enPreservedTranslations: preserved,
    enDroppedStaleKeys: droppedEn,
    duplicatedZhTexts: duplicatedTexts.length,
    topDuplicatedZh: duplicatedTexts
      .sort((a, b) => b[1].size - a[1].size)
      .slice(0, 10)
      .map(([text, keys]) => ({ text: text.slice(0, 40), keys: keys.size })),
    requiredModules: [...stats.requiredModules].sort(),
    stubbedModules: [...stats.stubbedModules],
    functionsSkipped: stats.functionsSkipped,
    emptyTablesAsObject: stats.emptyTables,
    mixedTables: stats.mixedTables,
    arrayHolesAsNull: stats.arrayHoles,
    keyConflicts: keyConflicts.length,
  }, null, 2));
}

main();
