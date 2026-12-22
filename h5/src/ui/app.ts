/**
 * Live Like This — H5 UI (phase 3).
 * Original art + original flow (StartPage -> SetupView -> MONTH/PROFILE),
 * slim engine underneath. Pixel phone case is a desktop-only outer frame;
 * inside is the original portrait game. Old toy slice UI is discarded.
 */
import { createNewGame, type GameState } from "../domain/index.js";
import {
  MonthEngine,
  JAM_NPC_IDS,
  type PreparedMonth,
  type MonthResult,
  type Ending,
} from "../engine/index.js";
import { loadDefaultContent } from "../engine/content-default.js";
import registration from "../content/registration.json";
import definitions from "../content/definitions.json";
import npcsData from "../content/npcs.json";
import enLocale from "../locales/en.json";
import zhLocale from "../locales/zh.json";
import { UI_STRINGS, type Lang, type UiKey } from "./strings.js";
import {
  PLACES, VENDING_ITEMS, STORE_ITEMS, doPlaceAction, placeActionsLeft,
  engineMeta, resolveTheatre, theatreMarkerVisible, markTheatreViewed,
  type TheatreHotspot,
} from "../engine/index.js";
import theatreContent from "../content/theatre.json";

const SAVE_KEY = "live-like-this-save-v1";
const LANG_KEY = "live-like-this-lang";
const SETTINGS_KEY = "live-like-this-settings-v1";
const asset = (p: string) => `${import.meta.env.BASE_URL}assets/${p}`;

type Screen = "title" | "setup" | "month" | "places" | "result" | "plan" | "people" | "profile" | "ending";

interface SaveFile {
  version: 1;
  savedAt: string;
  stage: "month-start" | "result" | "ending";
  state: GameState;
  result?: MonthResult;
}

const engine = new MonthEngine(loadDefaultContent());
const locales: Record<Lang, Record<string, string>> = {
  en: enLocale as Record<string, string>,
  zh: zhLocale as Record<string, string>,
};

let lang: Lang = (localStorage.getItem(LANG_KEY) as Lang) || "en";
let screen: Screen = "title";
let returnScreen: Screen = "month";
let state: GameState | null = null;
let prepared: PreparedMonth | null = null;
let result: MonthResult | null = null;
let ending: Ending | null = null;
let notice = "";
let setup = {
  name: "",
  gender: "female",
  identity: "office_worker",
  subtype: "technical_role",
  residence: "shared",
  wish: "GET_STRONGER",
  commitment: "KEEP_REGULAR",
};
let planChoice = "KEEP_REGULAR";
/* Settings (原版 StartPage/InGameInfoModals 设置): sound, music volume,
   language (luo: language lives in settings), tutorial replay, to-title. */
interface Settings { soundEnabled: boolean; musicVolume: number }
let settings: Settings = (() => {
  try {
    const raw = JSON.parse(localStorage.getItem(SETTINGS_KEY) ?? "{}") as Partial<Settings>;
    return {
      soundEnabled: raw.soundEnabled !== false,
      musicVolume: Math.max(0, Math.min(100, raw.musicVolume ?? 65)),
    };
  } catch { return { soundEnabled: true, musicVolume: 65 }; }
})();
let settingsOpen = false;
let tutorialStep = 0; // 0 = closed, 1..6 = MainPageTutorial steps
let theatreNarration: string | null = null; // locale key, null = default narration
let theatreNarrationMonth = -1;
function saveSettings() {
  try { localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings)); } catch { /* ignore */ }
}
/* Original audio: BGM loop (parts reassembled) + click sound. */
let bgm: HTMLAudioElement | null = null;
let clickAudio: HTMLAudioElement | null = null;
async function startBgm() {
  if (bgm) { bgm.volume = settings.musicVolume / 100; return; }
  try {
    const bufs: ArrayBuffer[] = [];
    for (let i = 0; ; i++) {
      const r = await fetch(asset(`audio/bgm.mp3.part${i}`));
      if (!r.ok) break;
      bufs.push(await r.arrayBuffer());
    }
    if (!bufs.length) return;
    bgm = new Audio(URL.createObjectURL(new Blob(bufs, { type: "audio/mpeg" })));
    bgm.loop = true;
    bgm.volume = settings.musicVolume / 100;
    await bgm.play();
  } catch { /* autoplay blocked until next gesture */ }
}
function playClick() {
  if (!settings.soundEnabled) return;
  clickAudio ??= new Audio(asset("audio/click.mp3"));
  clickAudio.volume = 0.65;
  clickAudio.currentTime = 0;
  void clickAudio.play().catch(() => {});
}

const t = (key: string): string => locales[lang][key] ?? locales.en[key] ?? key;
const u = (key: UiKey): string => UI_STRINGS[lang][key];
const esc = (s: string) =>
  s
    .replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!)
    // Locale text carries <br> / newlines as intended line breaks.
    .replace(/&lt;br\s*\/?&gt;/gi, "<br>")
    .replace(/\n/g, "<br>");

/* ---------------- save ---------------- */
function readSave(): SaveFile | null {
  try {
    const raw = localStorage.getItem(SAVE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as SaveFile;
    return parsed?.state?.time ? parsed : null;
  } catch {
    return null;
  }
}
function writeSave(stage: SaveFile["stage"]) {
  if (!state) return;
  const save: SaveFile = {
    version: 1,
    savedAt: new Date().toISOString(),
    stage,
    state,
    ...(stage === "result" && result ? { result } : {}),
  };
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify(save));
  } catch {
    /* storage full/blocked: game continues unsaved */
  }
}

/* ---------------- flow ---------------- */
function startMonth() {
  if (!state) return;
  prepared = engine.prepareMonth(state);
  result = null;
  screen = "month";
}
function choose(choiceId: string) {
  if (!state || !prepared) return;
  result = engine.resolveMonth(state, prepared, choiceId);
  prepared = null;
  if (result.ending) {
    ending = result.ending;
    writeSave("ending");
    screen = "ending";
  } else {
    // Save point: after month settlement, before next month starts.
    writeSave("result");
    screen = "result";
  }
}
function nextMonth() {
  if (!state) return;
  const prevYear = state.time.year;
  engine.nextMonth(state);
  writeSave("month-start");
  if (state.time.year !== prevYear) {
    planChoice = state.annualPlans[state.annualPlans.length - 1]?.commitment ?? "KEEP_REGULAR";
    screen = "plan";
  } else {
    startMonth();
  }
}
function confirmPlan() {
  if (!state) return;
  const plan = state.annualPlans[state.annualPlans.length - 1];
  const def = definitions.annualCommitments.find((c) => c.id === planChoice);
  if (plan && def) {
    plan.commitment = def.id;
    plan.hiddenWeeklyTargetRange = { ...def.hiddenWeeklyTargetRange };
  }
  writeSave("month-start");
  startMonth();
}
function continueSave() {
  const save = readSave();
  if (!save) return;
  state = save.state;
  result = save.result ?? null;
  ending = engine.evaluateEnding(state) ?? null;
  if (save.stage === "ending" && ending) screen = "ending";
  else if (save.stage === "result" && result) screen = "result";
  else startMonth(); // month-start (or mid-month legacy): re-prepare
}
function newGame() {
  const name = setup.name.trim();
  if (!name) {
    notice = u("needName");
    return;
  }
  state = createNewGame({
    name,
    identityId: setup.identity,
    wish: setup.wish,
    commitment: setup.commitment,
    seed: Math.floor(Math.random() * 2 ** 31),
    subtype: setup.identity === "office_worker" ? setup.subtype : undefined,
    gender: setup.gender,
  });
  const base = (registration.baseStats as Record<string, { health: number; energy: number; stress: number }>)[
    setup.identity
  ];
  if (base) state.liveState = { ...state.liveState, ...base };
  state.lifeBackground = { residence: setup.residence };
  ending = null;
  writeSave("month-start");
  startMonth();
}

/* ---------------- shared bits ---------------- */
function statusBar(): string {
  if (!state) return "";
  const live = state.liveState;
  const bar = (label: string, value: number, cls: string) => `
    <div class="stat"><span>${label}</span>
      <div class="bar"><i class="${cls}" style="width:${Math.max(0, Math.min(100, value))}%"></i></div>
      <b>${Math.round(value)}</b></div>`;
  return `<header class="status">
    <div class="status-top">
      <span class="date">${u("year")} ${state.time.year} · ${u("month")} ${state.time.month}</span>
      <span class="month-count">${state.time.absoluteMonth}/24</span>
      <span class="money"><img src="${asset("image/ui/living-money-icon.png")}" alt="">¥${state.economy.balance}</span>
    </div>
    <div class="stats">
      ${bar(u("health"), live.health, "hp")}${bar(u("energy"), live.energy, "en")}${bar(u("stress"), live.stress, "st")}
    </div>
    <nav class="tabs">
      <button data-act="month" class="${screen === "month" ? "active" : ""}">${u("monthTab")}</button>
      <button data-act="places" class="${screen === "places" ? "active" : ""}">${u("places")}${prepared ? `(${placeActionsLeft(state)})` : ""}</button>
      <button data-act="people" class="${screen === "people" ? "active" : ""}">${u("people")}</button>
      <button data-act="profile" class="${screen === "profile" ? "active" : ""}">${u("profile")}</button>
      <button data-act="settings">⚙ ${u("settings")}</button>
    </nav>
  </header>`;
}

function sceneHtml(): string {
  // 颅内剧场: original MonthlyScene layers/stickers + clickable hotspots
  // (equipment / window / body-agent character / cat / vending machine),
  // observation markers, narration bar. No NPC fullbody overlay.
  if (!state) return "";
  const scene = resolveTheatre(state, theatreContent.gymObservations);
  if (theatreNarrationMonth !== state.time.absoluteMonth) {
    theatreNarrationMonth = state.time.absoluteMonth;
    theatreNarration = null;
  }
  const narrationKey = theatreNarration ?? scene.narrationKey;
  const narration = theatreNarration?.startsWith("theatre.gym.") &&
      !theatreNarration.startsWith("theatre.gym.prefix")
    ? t("theatre.gym.prefix") + t(narrationKey)
    : t(narrationKey);
  const marker = (hotspot: TheatreHotspot, left: string, top: string) =>
    theatreMarkerVisible(state!, hotspot)
      ? `<img class="scene-marker" style="left:${left};top:${top}" src="${asset("image/ui/observation-icons/message.png")}" alt="">`
      : "";
  const hotspot = (id: string, label: string, style: string) =>
    `<button class="scene-hotspot" data-hotspot="${id}" style="${style}" aria-label="${esc(label)}" title="${esc(label)}"></button>`;
  return `<div class="scene"><div class="scene-stage">
    <img class="scene-layer" src="${asset(`image/ui/scene/${scene.windowArt}.webp`)}" alt="">
    <img class="scene-layer" src="${asset("image/ui/scene/scene-base.webp")}" alt="">
    <img class="scene-layer" src="${asset(`image/ui/scene/${scene.equipmentArt}.webp`)}" alt="">
    <img class="scene-cat" src="${asset("image/ui/scene/cat-fat-black.webp")}" alt="">
    <img class="scene-layer" src="${asset(`image/ui/scene/${scene.characterArt}.webp`)}" alt="">
    ${hotspot("window", u("hotspotWindow"), "left:31%;top:8%;width:57%;height:58%")}
    ${hotspot("equipment", u("hotspotEquipment"), "left:2%;top:10%;width:28%;height:64%")}
    ${hotspot("character", u("hotspotCharacter"), "left:43%;top:38%;width:15%;height:43%")}
    ${hotspot("cat", u("hotspotCat"), "left:60.5%;top:58%;width:21%;height:29%")}
    ${hotspot("vending", u("hotspotVending"), "left:89.5%;top:12%;width:10.5%;height:68%")}
    ${marker("equipment", "21%", "18%")}
    ${marker("window", "84%", "21%")}
    ${marker("character", "54%", "51%")}
    </div>
    <div class="scene-narration">${esc(narration)}</div>
  </div>`;
}

function settingsModal(): string {
  if (!settingsOpen) return "";
  const inGame = screen !== "title" && !!state;
  const row = (icon: string, label: string, value: string, act: string) =>
    `<button class="setting-row" data-act="${act}"><span class="setting-icon">${icon}</span><span class="setting-label">${esc(label)}</span><span class="setting-value">${esc(value)}</span></button>`;
  return `<div class="modal-backdrop" data-act="close-settings">
    <div class="modal" role="dialog" aria-label="${u("settings")}">
      <div class="modal-head"><b>${u("settings")}</b><button class="btn small" data-act="close-settings">✕</button></div>
      ${row("文", u("languageLabel"), lang === "en" ? "English" : "中文", "lang")}
      ${row("♪", u("sound"), settings.soundEnabled ? u("on") : u("off"), "toggle-sound")}
      <div class="setting-row static"><span class="setting-icon">♫</span>
        <span class="setting-label">${u("musicVolume")}<input type="range" min="0" max="100" step="1" value="${settings.musicVolume}" data-setting="music"></span>
        <span class="setting-value" id="music-value">${settings.musicVolume}%</span></div>
      ${readSave() ? row("↺", u("replayTutorial"), u("replayTutorialHint"), "replay-tutorial") : ""}
      ${inGame ? row("←", u("returnToTitle"), u("returnToTitleHint"), "to-title") : ""}
    </div></div>`;
}

function tutorialModal(): string {
  if (!tutorialStep) return "";
  const title = u(`tut${tutorialStep}Title` as UiKey);
  const body = u(`tut${tutorialStep}Body` as UiKey);
  return `<div class="modal-backdrop">
    <div class="modal" role="dialog" aria-label="${u("tutorialTitle")}">
      <div class="modal-head"><b>${u("tutorialTitle")} · ${tutorialStep}/6</b></div>
      <h3>${esc(title)}</h3><p>${esc(body)}</p>
      <button class="btn primary big" data-act="tutorial-next">${tutorialStep < 6 ? u("tutorialNext") : u("tutorialDone")}</button>
    </div></div>`;
}

/* ---------------- screens ---------------- */
function titleScreen(): string {
  const save = readSave();
  return `<section class="screen title-screen">
    <img class="cover" src="${asset("image/ui/start-page-cover.webp")}" alt="">
    <div class="title-block">
      <h1>${u("title")}</h1>
      <p class="subtitle">${u("subtitle")}</p>
      <p class="scene-line">「${u("sceneLine")}」</p>
      ${save ? `<button class="btn primary" data-act="continue">${u("continue")} · ${esc(save.state.playerName)} · ${u("year")} ${save.state.time.year} ${u("month")} ${save.state.time.month}</button>` : ""}
      <button class="btn ${save ? "" : "primary"}" data-act="new">${u("newLife")}</button>
      <div class="row">
        <button class="btn small" data-act="settings">⚙ ${u("settings")}</button>
        <button class="btn small" data-act="export" ${save ? "" : "disabled"}>${u("exportSave")}</button>
        <label class="btn small file-btn">${u("importSave")}<input type="file" accept="application/json" data-act-file="import" hidden></label>
      </div>
      <p class="fine">${u("jamNote")}<br>${u("saveNote")}</p>
    </div>
  </section>`;
}

function optionCards(
  group: string,
  options: Array<{ value: string; label: string; hint?: string }>,
  selected: string,
): string {
  return `<div class="cards">${options
    .map(
      (o) => `<button class="card ${o.value === selected ? "sel" : ""}" data-set="${group}:${o.value}">
        <b>${esc(o.label)}</b>${o.hint ? `<small>${esc(o.hint)}</small>` : ""}</button>`,
    )
    .join("")}</div>`;
}

function setupScreen(): string {
  const identities = registration.identities.map((i) => ({ value: i.value, label: t(i.label) }));
  const office = registration.identities.find((i) => i.value === "office_worker");
  const specs = (Array.isArray(office?.specializations) ? office.specializations : []).map((s) => ({
    value: s.value,
    label: t(s.label),
  }));
  const entryReasons =
    (registration.entryReasons as Record<string, string[]>)[setup.identity] ?? [];
  return `<section class="screen scroll">
    <img class="header-city" src="${asset("image/ui/header-city.webp")}" alt="">
    <h2>${u("setupTitle")}</h2>
    <h3>${u("secIdentity")}</h3>
    <label class="field"><span>${u("name")}</span>
      <span class="name-row"><input id="setup-name" maxlength="24" placeholder="${u("namePlaceholder")}" value="${esc(setup.name)}">
      <button class="btn small" data-act="random-name">${u("randomName")}</button></span></label>
    <label class="field"><span>${u("gender")}</span></label>
    ${optionCards("gender", registration.genders.map((g) => ({ value: g.value, label: t(g.label) })), setup.gender)}
    <label class="field"><span>${u("identity")}</span></label>
    ${optionCards("identity", identities, setup.identity)}
    ${setup.identity === "office_worker" ? `<label class="field"><span>${u("specialization")}</span></label>${optionCards("subtype", specs, setup.subtype)}` : ""}
    <label class="field"><span>${u("residence")}</span></label>
    ${optionCards("residence", [
      { value: "alone", label: u("residenceAlone"), hint: u("residenceAloneHint") },
      { value: "shared", label: u("residenceShared"), hint: u("residenceSharedHint") },
    ], setup.residence)}
    <h3>${u("secEntry")}</h3>
    <div class="panel">${entryReasons.map((k) => `<p>${esc(t(k))}</p>`).join("")}</div>
    <h3>${u("secWish")}</h3>
    ${optionCards("wish", definitions.wishes.map((w) => ({ value: w.id, label: t(w.label) })), setup.wish)}
    <h3>${u("secPlan")}</h3>
    <p class="hint">${u("planHint")}</p>
    ${optionCards("commitment", definitions.annualCommitments.map((c) => ({ value: c.id, label: t(c.label), hint: t(c.description) })), setup.commitment)}
    <button class="btn primary big" data-act="start">${u("start")}</button>
    <button class="btn" data-act="to-title">${u("back")}</button>
  </section>`;
}

function monthScreen(): string {
  if (!state || !prepared) return "";
  const ev = prepared.event;
  const npcId = ev.eventNpcId && (JAM_NPC_IDS as readonly string[]).includes(ev.eventNpcId)
    ? ev.eventNpcId
    : undefined;
  return `<section class="screen scroll">
    ${statusBar()}
    ${sceneHtml()}
    <button class="btn places-cta" data-act="places">${u("placesTitle")} · ${placeActionsLeft(state)} ${u("actionsLeft")} →</button>
    <div class="month-meta">
      <span>${u("planned")} ${prepared.plannedSessions}</span>
      <span>${u("trainingPreview")} ${prepared.trainingPreview.minimum}–${prepared.trainingPreview.maximum}</span>
      ${prepared.trainingBlocked ? `<span class="warn">${u("trainingBlocked")}</span>` : ""}
    </div>
    ${prepared.careerEvent ? `<div class="panel career"><small>${u("careerNote")}</small><b>${esc(t(prepared.careerEvent.title))}</b><p>${esc(t(prepared.careerEvent.body))}</p></div>` : ""}
    <article class="panel event">
      ${npcId ? `<div class="event-npc"><img src="${asset(`image/npc_${npcId}_avatar.webp`)}" alt=""><span>${esc(t(`npc.${npcId}.name`))}</span></div>` : ""}
      <h2>${esc(t(ev.title))}</h2>
      <p class="event-body">${esc(t(ev.body))}</p>
    </article>
    <div class="choices">
      ${ev.choices.map((c) => `<button class="btn choice" data-choice="${esc(c.id)}">${esc(t(c.text))}${typeof c.cost === "number" && c.cost > 0 ? `<small>${u("cost")} ¥${c.cost}</small>` : ""}</button>`).join("")}
    </div>
  </section>`;
}

function placeLabel(id: string): string {
  if (id.startsWith("npc_visit:")) return `${u("place_npc_visit")} ${t(`npc.${id.slice(10)}.name`)}`;
  const key = `place_${id}` as UiKey;
  const itemKey = `item_${id}` as UiKey;
  if (id === "cat") return u("catBtn");
  return (UI_STRINGS[lang][key] as string) ?? (UI_STRINGS[lang][itemKey] as string) ?? id;
}
function placesScreen(): string {
  if (!state) return "";
  const meta = engineMeta(state);
  const left = placeActionsLeft(state);
  const now = state.time.absoluteMonth;
  const owned = new Set(meta.ownedItems ?? []);
  const btn = (id: string, label: string, hint: string, disabled: boolean) =>
    `<button class="btn choice" data-place="${esc(id)}" ${disabled ? "disabled" : ""}><b>${esc(label)}</b><small>${esc(hint)}</small></button>`;
  const metNpcs = JAM_NPC_IDS.filter((id) => {
    const rel = state!.npcRelations[id];
    return rel && rel.introducedMonth !== undefined;
  });
  return `<section class="screen scroll">
    ${statusBar()}
    ${sceneHtml()}
    <h2>${u("placesTitle")}</h2>
    <p class="hint">${u("placesHint")} <b>${left} ${u("actionsLeft")}</b></p>
    <div class="choices">
      ${PLACES.map((pl) => btn(pl.id, placeLabel(pl.id), u(`place_${pl.id}_hint` as UiKey), left <= 0 || state!.economy.balance < pl.cost)).join("")}
      ${metNpcs.map((id) => btn(`npc_visit:${id}`, placeLabel(`npc_visit:${id}`), u("place_npc_visit_hint"), left <= 0)).join("")}
      ${btn("cat", u("catBtn"), meta.catMonth === now ? u("doneThisMonth") : u("catHint"), meta.catMonth === now)}
    </div>
    <h3>${u("vendingTitle")}</h3>
    <p class="hint">${u("vendingHint")}</p>
    <div class="choices">
      ${VENDING_ITEMS.map((it) => btn(it.id, placeLabel(it.id), meta.vendingMonth === now ? u("doneThisMonth") : "", meta.vendingMonth === now || state!.economy.balance < it.cost)).join("")}
    </div>
    <h3>${u("storeTitle")}</h3>
    <p class="hint">${u("storeHint")}</p>
    <div class="choices">
      ${STORE_ITEMS.map((it) => btn(it.id, placeLabel(it.id), owned.has(it.id) ? u("owned") : u(`item_${it.id}_hint` as UiKey), owned.has(it.id) || state!.economy.balance < it.cost)).join("")}
    </div>
    <button class="btn primary big" data-act="month">${u("monthTab")} →</button>
  </section>`;
}

function resultScreen(): string {
  if (!state || !result) return "";
  const agg = new Map<string, number>();
  for (const ch of result.ledger.statChanges) {
    agg.set(ch.target, (agg.get(ch.target) ?? 0) + ch.delta);
  }
  const labelFor = (target: string) => {
    const map: Record<string, string> = {
      "liveState.health": u("health"), "liveState.energy": u("energy"), "liveState.stress": u("stress"),
      "playerStats.weight": u("weight"), "playerStats.bodyFat": u("bodyFat"),
      "playerStats.muscleMass": u("muscle"), "playerStats.strength": u("strength"),
      "playerStats.endurance": u("endurance"),
    };
    return map[target] ?? target.split(".").pop() ?? target;
  };
  const changes = [...agg.entries()]
    .filter(([, v]) => Math.abs(v) >= 0.05)
    .map(([k, v]) => `<li><span>${esc(labelFor(k))}</span><b class="${v > 0 ? "up" : "down"}">${v > 0 ? "+" : ""}${Math.round(v * 10) / 10}</b></li>`)
    .join("");
  return `<section class="screen scroll">
    ${statusBar()}
    <h2>${u("resultTitle")} · ${u("year")} ${state.time.year} ${u("month")} ${state.time.month}</h2>
    ${result.rescued ? `<div class="panel rescue">${u("rescued")}</div>` : ""}
    <div class="panel feedback">${result.resultText.map((k) => `<p>${esc(t(k))}</p>`).join("")}</div>
    <div class="panel">
      <h3>${u("changes")}</h3>
      <ul class="changes">${changes || `<li>${u("none")}</li>`}</ul>
      <ul class="changes">
        <li><span>${u("training")}</span><b>${result.training.actualVisits} ${u("visits")}</b></li>
        <li><span>${u("income")}</span><b class="up">+¥${result.economy.income}</b></li>
        <li><span>${u("housing")}</span><b class="down">-¥${result.economy.housingCost}</b></li>
        <li><span>${u("balance")}</span><b>¥${result.economy.balance}</b></li>
      </ul>
    </div>
    <button class="btn primary big" data-act="next">${u("nextMonth")}</button>
  </section>`;
}

function planScreen(): string {
  return `<section class="screen scroll">
    ${statusBar()}
    <img class="header-city" src="${asset("image/ui/header-city.webp")}" alt="">
    <h2>${u("annualPlanTitle")} · ${u("year")} ${state?.time.year}</h2>
    <p class="hint">${u("annualPlanBody")}</p>
    ${optionCards("plan", definitions.annualCommitments.map((c) => ({ value: c.id, label: t(c.label), hint: t(c.description) })), planChoice)}
    <button class="btn primary big" data-act="confirm-plan">${u("confirmPlan")}</button>
  </section>`;
}

function peopleScreen(): string {
  if (!state) return "";
  const cards = JAM_NPC_IDS.map((id) => {
    const rel = state!.npcRelations[id];
    const met = !!rel && (rel.introducedMonth !== undefined || rel.discovered);
    const stageLabel = rel ? t(`npc.${id}.relationshipStages.${rel.stage}.label`) : "";
    return `<article class="panel person">
      <img src="${asset(`image/npc_${id}_avatar.webp`)}" alt="">
      <div>
        <b>${met ? esc(t(`npc.${id}.name`)) : "???"}</b>
        ${met ? `<small>${esc(t(`npc.${id}.subtitle`))}</small>
        <div class="stat"><span>${u("trust")}</span><div class="bar"><i class="trust" style="width:${Math.max(0, Math.min(100, rel!.trust))}%"></i></div><b>${Math.round(rel!.trust)}</b></div>
        <small>${esc(stageLabel.startsWith("npc.") ? rel!.stage : stageLabel)} · ${u("interactions")} ${rel!.interactionCount}</small>
        <p>${esc(t(`npc.${id}.description`))}</p>
        <p class="quote">「${esc(t(`npc.${id}.catchphrases.1`))}」</p>`
        : `<p>${u("notMet")}</p>`}
      </div></article>`;
  }).join("");
  return `<section class="screen scroll">${statusBar()}<h2>${u("people")}</h2>${cards}
    <button class="btn" data-act="back">${u("back")}</button></section>`;
}

function profileScreen(): string {
  if (!state) return "";
  const s = state.playerStats;
  const anomalies = Object.values(state.activeAnomalies).filter((a) => a.level > 0);
  const rows: Array<[string, string]> = [
    [u("weight"), `${s.weight} kg`], [u("bodyFat"), `${s.bodyFat}%`],
    [u("muscle"), `${s.muscleMass} kg`], [u("strength"), `${Math.round(s.strength)}`],
    [u("endurance"), `${Math.round(s.endurance)}`],
    [u("wish"), t(`definitions.wishes.${state.initialWish}.label`)],
    [u("plan"), t(`definitions.annualCommitments.${state.annualPlans[state.annualPlans.length - 1]?.commitment}.label`)],
  ];
  return `<section class="screen scroll">${statusBar()}
    <h2>${esc(state.playerName)} · ${u("profile")}</h2>
    ${sceneHtml()}
    <div class="panel"><h3>${u("bodyData")}</h3>
      <ul class="changes">${rows.map(([k, v]) => `<li><span>${esc(k)}</span><b>${esc(v)}</b></li>`).join("")}</ul>
      <h3>${u("gear")}</h3>
      <ul class="changes">${(engineMeta(state).ownedItems ?? []).length
        ? (engineMeta(state).ownedItems ?? []).map((id) => `<li><span>${esc(placeLabel(id))}</span><b>✓</b></li>`).join("")
        : `<li>${u("none")}</li>`}</ul>
      <h3>${u("records")}</h3>
      <ul class="changes">${(engineMeta(state).placeLog ?? []).slice(-8).reverse().map((r) => `<li><span>${u("month")} ${r.month}</span><b>${esc(placeLabel(r.id))}</b></li>`).join("") || `<li>${u("none")}</li>`}</ul>
      <h3>${u("anomalies")}</h3>
      <ul class="changes">${anomalies.length
        ? anomalies.map((a) => `<li><span>${esc(t(`body.partLabels.${a.part}`))}</span><b>${u("level")}${a.level}</b></li>`).join("")
        : `<li>${u("none")}</li>`}</ul>
    </div>
    <button class="btn" data-act="back">${u("back")}</button></section>`;
}

function endingScreen(): string {
  if (!state || !ending) return "";
  const sum = ending.summary;
  const comments = JAM_NPC_IDS.map((id) => {
    const rel = state!.npcRelations[id];
    if (!rel || rel.introducedMonth === undefined) return "";
    const list = (npcsData.npcs as Record<string, { endingComments?: Array<Record<string, unknown>> }>)[id]
      ?.endingComments ?? [];
    const pick =
      list.find((c) => rel.relationshipResult === "LOVER" && c.relationship === "lover") ??
      list.find((c) => rel.relationshipResult === "BEST_FRIEND" && c.relationship === "bestFriend") ??
      list.find((c) => typeof c.maxRelationship === "number" && rel.trust <= (c.maxRelationship as number)) ??
      list.find((c) => !c.relationship && !c.reason && !c.hasAnomaly && c.maxRelationship === undefined) ??
      list[0];
    if (!pick) return "";
    return `<article class="panel person"><img src="${asset(`image/npc_${id}_avatar.webp`)}" alt="">
      <div><b>${esc(t(`npc.${id}.name`))}</b><p>${esc(t(String(pick.text)))}</p></div></article>`;
  }).join("");
  return `<section class="screen scroll ending">
    <img class="cover dim" src="${asset("image/ui/start-page-cover.webp")}" alt="">
    <h2>${ending.kind === "COMPLETED_24" ? u("endingCompleted") : u("endingGameOver")}</h2>
    <div class="panel"><ul class="changes">
      <li><span>${u("monthsPlayed")}</span><b>${sum.monthsPlayed}</b></li>
      <li><span>${u("health")} / ${u("energy")} / ${u("stress")}</span><b>${Math.round(sum.health)} / ${Math.round(sum.energy)} / ${Math.round(sum.stress)}</b></li>
      <li><span>${u("weight")} / ${u("bodyFat")} / ${u("muscle")}</span><b>${sum.weight}kg / ${sum.bodyFat}% / ${sum.muscleMass}kg</b></li>
      <li><span>${u("balance")}</span><b>¥${sum.balance}</b></li>
      <li><span>${u("totalEarned")} / ${u("totalSpent")}</span><b>¥${sum.totalEarned} / ¥${sum.totalSpent}</b></li>
      <li><span>${u("eventsSeen")}</span><b>${sum.eventsTriggered}</b></li>
      ${sum.jingTaiRescued ? `<li><span>${u("rescuedOnce")}</span><b>✓</b></li>` : ""}
    </ul></div>
    ${comments}
    <button class="btn primary big" data-act="new">${u("playAgain")}</button>
    <div class="row">
      <button class="btn small" data-act="export">${u("exportSave")}</button>
      <button class="btn small" data-act="to-title">${u("toTitle")}</button>
    </div>
  </section>`;
}

/* ---------------- render / events ---------------- */
export function mount(root: HTMLElement) {
  // Built-in pixel font via FontFace API (var() inside @font-face src is
  // not honoured by browsers). The Vercel preview loader may inject a blob
  // URL for the same font file via __PIXEL_FONT_BLOB_URL__.
  const fontUrl =
    (window as unknown as { __PIXEL_FONT_BLOB_URL__?: string }).__PIXEL_FONT_BLOB_URL__ ??
    asset("fonts/fusion-pixel-12px-monospaced-sc-latin-400-normal.woff2");
  const pixelFont = new FontFace("Fusion Pixel", `url("${fontUrl}") format("woff2")`);
  pixelFont.load().then((f) => document.fonts.add(f)).catch(() => {});
  const render = () => {
    const body =
      screen === "title" ? titleScreen()
      : screen === "setup" ? setupScreen()
      : screen === "month" ? monthScreen()
      : screen === "places" ? placesScreen()
      : screen === "result" ? resultScreen()
      : screen === "plan" ? planScreen()
      : screen === "people" ? peopleScreen()
      : screen === "profile" ? profileScreen()
      : endingScreen();
    const clock = state
      ? `${u("year")} ${state.time.year} · ${u("month")} ${state.time.month}`
      : "Live Like This";
    root.innerHTML = `<div class="desk">
      <div class="phone">
        <div class="case-ear left"></div><div class="case-ear right"></div>
        <div class="case-sticker s1">♥</div><div class="case-sticker s2">★</div>
        <div class="case-sticker s3">✿</div><div class="case-sticker s4">♥</div>
        <div class="case-sticker s5">★</div>
        <img class="case-cat-sticker" src="${asset("image/npc_jing_tai_avatar.webp")}" alt="">
        <div class="case-charm"><span class="charm-string"></span><span class="charm-heart">♥</span></div>
        <div class="phone-notch"></div>
        <div class="phone-status"><span>${esc(clock)}</span><span class="phone-icons">▂▄▆ ▰</span></div>
        <main class="game">${body}</main>
        ${settingsModal()}${tutorialModal()}
        ${notice ? `<div class="toast" role="status">${esc(notice)}</div>` : ""}
      </div>
    </div>`;
    notice = "";
    bind(root, render);
  };
  root.addEventListener("pointerdown", () => { void startBgm(); }, { once: true });
  render();
}

function bind(root: HTMLElement, render: () => void) {
  root.querySelectorAll<HTMLElement>("[data-hotspot]").forEach((el) => {
    el.addEventListener("click", () => {
      if (!state) return;
      playClick();
      const id = el.dataset.hotspot!;
      if (id === "vending") { screen = "places"; render(); return; }
      const hotspot = id as TheatreHotspot;
      const scene = resolveTheatre(state, theatreContent.gymObservations);
      if (hotspot === "cat") {
        const r = doPlaceAction(state, "cat");
        theatreNarration = r.ok ? "theatre.cat.first" : "theatre.cat.repeat";
      } else {
        theatreNarration = scene.observationKeys[hotspot];
      }
      markTheatreViewed(state, hotspot);
      render();
    });
  });
  const musicSlider = root.querySelector<HTMLInputElement>("[data-setting='music']");
  musicSlider?.addEventListener("input", () => {
    settings.musicVolume = Number(musicSlider.value);
    saveSettings();
    const label = root.querySelector("#music-value");
    if (label) label.textContent = `${settings.musicVolume}%`;
    if (bgm) bgm.volume = settings.musicVolume / 100;
    else void startBgm();
  });
  root.querySelectorAll<HTMLElement>("[data-set]").forEach((el) => {
    el.addEventListener("click", () => {
      const [group, value] = el.dataset.set!.split(":");
      if (group === "plan") planChoice = value!;
      else (setup as Record<string, string>)[group!] = value!;
      const nameInput = root.querySelector<HTMLInputElement>("#setup-name");
      if (nameInput) setup.name = nameInput.value;
      render();
    });
  });
  root.querySelectorAll<HTMLElement>("[data-choice]").forEach((el) => {
    el.addEventListener("click", () => {
      choose(el.dataset.choice!);
      render();
    });
  });
  const fileInput = root.querySelector<HTMLInputElement>("[data-act-file='import']");
  fileInput?.addEventListener("change", async () => {
    const file = fileInput.files?.[0];
    if (!file) return;
    try {
      const parsed = JSON.parse(await file.text()) as SaveFile;
      if (!parsed?.state?.time) throw new Error("bad save");
      localStorage.setItem(SAVE_KEY, JSON.stringify(parsed));
      notice = u("importOk");
    } catch {
      notice = u("importFail");
    }
    render();
  });
  root.querySelectorAll<HTMLElement>("[data-place]").forEach((el) => {
    el.addEventListener("click", () => {
      if (!state) return;
      const id = el.dataset.place!;
      const r = doPlaceAction(state, id);
      if (!r.ok) {
        notice = r.reason === "noActions" ? u("noActions")
          : r.reason === "noMoney" ? u("noMoney") : u("alreadyDone");
      } else {
        const labels: Record<string, string> = {
          health: u("health"), energy: u("energy"), stress: u("stress"),
          strength: u("strength"), endurance: u("endurance"),
          money: u("moneyLabel"), trust: u("trust"), anomaly: u("anomalyDown"),
        };
        const parts = Object.entries(r.deltas)
          .filter(([, v]) => v !== 0)
          .map(([k, v]) => `${labels[k] ?? k} ${v > 0 ? "+" : ""}${v}`);
        notice = `${placeLabel(id)}${parts.length ? " · " + parts.join(" · ") : ""}`;
      }
      render();
    });
  });
  root.querySelectorAll<HTMLElement>("[data-act]").forEach((el) => {
    el.addEventListener("click", (ev) => {
      const act = el.dataset.act;
      playClick();
      if (act === "settings") settingsOpen = true;
      else if (act === "close-settings") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        settingsOpen = false;
      }
      else if (act === "toggle-sound") { settings.soundEnabled = !settings.soundEnabled; saveSettings(); }
      else if (act === "replay-tutorial") { settingsOpen = false; tutorialStep = 1; }
      else if (act === "tutorial-next") tutorialStep = tutorialStep >= 6 ? 0 : tutorialStep + 1;
      else if (act === "lang") {
        lang = lang === "en" ? "zh" : "en";
        localStorage.setItem(LANG_KEY, lang);
        document.documentElement.lang = lang === "en" ? "en" : "zh-CN";
      } else if (act === "continue") continueSave();
      else if (act === "new") {
        if (screen === "title" && readSave() && !confirm(u("confirmOverwrite"))) return;
        screen = "setup";
      } else if (act === "random-name") {
        const names = registration.randomNames;
        setup.name = t(names[Math.floor(Math.random() * names.length)]!);
      } else if (act === "start") {
        const nameInput = root.querySelector<HTMLInputElement>("#setup-name");
        if (nameInput) setup.name = nameInput.value;
        newGame();
      } else if (act === "next") nextMonth();
      else if (act === "confirm-plan") confirmPlan();
      else if (act === "people" || act === "profile") {
        returnScreen = screen;
        screen = act;
      } else if (act === "places") screen = "places";
      else if (act === "month") { if (prepared) screen = "month"; }
      else if (act === "back") screen = returnScreen;
      else if (act === "to-title") { settingsOpen = false; screen = "title"; }
      else if (act === "export") {
        const save = readSave();
        if (save) {
          const blob = new Blob([JSON.stringify(save, null, 2)], { type: "application/json" });
          const a = document.createElement("a");
          a.href = URL.createObjectURL(blob);
          a.download = "live-like-this-save.json";
          a.click();
          URL.revokeObjectURL(a.href);
          notice = u("exported");
        }
      }
      render();
    });
  });
}
