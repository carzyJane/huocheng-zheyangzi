/**
 * Live Like This — H5 UI. Original art + original flow (StartPage ->
 * SetupView -> MONTH/PLACES/PROFILE, annual report/plan each year, no
 * month cap). Pixel phone case is a desktop-only outer frame; inside is
 * the original portrait game. Content JSON and locales are code-split
 * chunks injected by main.ts via mount deps (phase 2).
 */
import { createNewGame, monthlyIncomeFor, type GameState } from "../domain/index.js";
import {
  MonthEngine,
  JAM_NPC_IDS,
  type ContentPack,
  type PreparedMonth,
  type MonthResult,
  type Ending,
} from "../engine/index.js";
import type { UiContent } from "../engine/content-default.js";
import {
  buildInitialProfile, careOptions, drawRareTalent, estimatedMonthlyLivingCost,
  lifeBackgroundTags, normalizeLifeBackground, randomLifeBackground,
  relationshipOptions, residenceCost, residenceOptions, validateSetup,
  type GymObservationEntry,
  type LifeBackground, type OccupationalConditionContent,
  type RareTalentItem, type RegistrationContent,
} from "../engine/index.js";

/* Injected by mount() once the code-split chunks arrive. */
let registration: RegistrationContent;
let occupational: OccupationalConditionContent;
let lifeBgOptions: Record<string, Array<{ value: string; label: string }>>;
let rareTalents: { maxDraws: number; items: RareTalentItem[] };
let definitions: {
  annualCommitments: Array<{
    id: string;
    label: string;
    description: string;
    hiddenWeeklyTargetRange: { min: number; max: number };
  }>;
};
let npcsData: { npcs: Record<string, Record<string, unknown>>; order: string[] };
let economyJson: { monthlyIncome: Record<string, number> };
let theatreContent: { gymObservations: GymObservationEntry[] };
const ICON = {
  health: "image/ui/pixel-icons/streamline/Interface-Essential-Heart-Favorite--Streamline-Pixel.png",
  energy: "image/ui/pixel-icons/streamline/Interface-Essential-Flash--Streamline-Pixel.png",
  stress: "image/ui/pixel-icons/streamline/Health-Brain-2--Streamline-Pixel.png",
  clock: "image/ui/pixel-icons/streamline/Interface-Essential-Clock--Streamline-Pixel.png",
  calendar: "image/ui/pixel-icons/streamline/Interface-Essential-Calendar-Appointment--Streamline-Pixel.png",
  random: "image/ui/pixel-icons/streamline/Entertainment-Events-Hobbies-Board-Game-Dice--Streamline-Pixel.png",
  rareTalent: "image/ui/pixel-icons/streamline/Business-Prodect-Diamond--Streamline-Pixel.png",
  hospital: "image/ui/pixel-icons/streamline/Health-Drug-Medicine-Bag-Aid-1--Streamline-Pixel.png",
  massage: "image/ui/pixel-icons/streamline/Hand-Like--Streamline-Pixel.png",
  streetStall: "image/ui/pixel-icons/streamline/Food-Drink-Pizza--Streamline-Pixel.png",
  home: "image/ui/pixel-icons/streamline/Building-Real-Eastate-House-2--Streamline-Pixel.png",
  tree: "image/ui/pixel-icons/streamline/Ecology-Tree--Streamline-Pixel.png",
  healthScene: "image/ui/pixel-icons/streamline/Health-Monitor-Heart-Beat--Streamline-Pixel.png",
  gym: "image/ui/pixel-icons/generated/gym.png",
  bodyType: "image/ui/pixel-icons/generated/body-type.png",
  strength: "image/ui/pixel-icons/generated/strength.png",
} as const;
const icon = (path: string, size = 16) =>
  `<img class="px-icon" style="width:${size}px;height:${size}px" src="${asset(path)}" alt="">`;
import { UI_STRINGS, type Lang, type UiKey } from "./strings.js";
import {
  VENDING_ITEMS, STORE_ITEMS, doPlaceAction, placeActionsLeft,
  engineMeta, resolveTheatre, theatreMarkerVisible, markTheatreViewed,
  type TheatreHotspot,
} from "../engine/index.js";

const SAVE_KEY = "live-like-this-save-v1";
const LANG_KEY = "live-like-this-lang";
const SETTINGS_KEY = "live-like-this-settings-v1";
const asset = (p: string) => `${import.meta.env.BASE_URL}assets/${p}`;

type Screen = "title" | "setup" | "month" | "places" | "result" | "annual" | "plan" | "people" | "profile" | "ending";

interface SaveFile {
  version: 1;
  savedAt: string;
  stage: "month-start" | "result" | "annual" | "ending";
  state: GameState;
  result?: MonthResult;
}

let engine: MonthEngine;
const locales: Record<Lang, Record<string, string>> = { en: {}, zh: {} };
let loadLocaleFn: (lang: Lang) => Promise<Record<string, string>> =
  async () => ({});

let lang: Lang = (localStorage.getItem(LANG_KEY) as Lang) || "en";
let screen: Screen = "title";
let returnScreen: Screen = "month";
let state: GameState | null = null;
let prepared: PreparedMonth | null = null;
let result: MonthResult | null = null;
let ending: Ending | null = null;
let notice = "";
/* SetupView state: everything starts unselected (original). */
interface SetupState {
  name: string;
  gender: string | null;
  identity: string | null;
  subtype: string | null;
  lifeBackground: LifeBackground | null;
  entryReasonIndex: number;
  rareTalentId: string | null;
  rareDrawsRemaining: number;
}
const freshSetup = (): SetupState => ({
  name: "",
  gender: null,
  identity: null,
  subtype: null,
  lifeBackground: null,
  entryReasonIndex: 1,
  rareTalentId: null,
  rareDrawsRemaining: 10,
});
let setup: SetupState = freshSetup();
let lifeBgDraft: LifeBackground | null = null; // non-null = editor modal open
let talentOpen = false;
let planOpen = false;
let setupCommitment: string | null = null;
let selectedChoice: string | null = null;
let scrollSetupToBottom = false;
let scrollToResult = false; // after 提交处理意见: land on >> 处理结果 <<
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
let startModal: "new" | "load" | "help" | null = null; // StartPage modals
let fullscreenGuideOpen = false;
let profileTab: "overview" | "body" | "relations" | "records" = "overview";
let profileRelExpanded = false;
let careerMenuOpen = false;
let npcDetailId: string | null = null; // NpcRelationshipDetail open NPC
let vendingOpen = false; // EconomyPanel vending modal
let vendingMessage = "";
let endLifeOpen = false;
let reviewNpcId: string | null = null;
/* Fullscreen: element fullscreen where supported; iOS Safari needs
   Add-to-Home-Screen standalone (PWA manifest) instead. */
const isStandalone = () =>
  window.matchMedia("(display-mode: standalone)").matches ||
  (navigator as unknown as { standalone?: boolean }).standalone === true;
const isIOS = () =>
  /iPhone|iPad|iPod/.test(navigator.userAgent) ||
  (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
function toggleFullscreen() {
  if (isStandalone()) return; // already fullscreen via home-screen launch
  if (document.fullscreenElement) { void document.exitFullscreen().catch(() => {}); return; }
  if (document.fullscreenEnabled && !isIOS()) {
    void document.documentElement.requestFullscreen().catch(() => { fullscreenGuideOpen = true; });
  } else {
    fullscreenGuideOpen = true;
  }
}
function fullscreenModal(): string {
  if (!fullscreenGuideOpen) return "";
  return `<div class="modal-backdrop" data-act="close-fullscreen-guide">
    <div class="modal start-modal" role="dialog" aria-label="${u("fullscreenGuideTitle")}">
      <div class="modal-head"><b>${u("fullscreenGuideTitle")}</b><button class="btn small" data-act="close-fullscreen-guide">✕</button></div>
      <p class="start-modal-body">${esc(u("fullscreenGuideBody"))}</p>
    </div></div>`;
}
const startSceneLine = 1 + Math.floor(Math.random() * 5); // PickSceneLine
/* MainPageTutorial main_page_first_visit_v1 + ResultCoachMark NPC guide:
   spotlight overlay (dim cutout + outline + card), persisted in engineMeta. */
let loadingUntil = 0; // GameEntryLoadingPage brief overlay on new game
let endingAnimUntil = 0; // legacy demo ending teaser: black screen, vertical text
const TUT_TARGETS = ["scene", "response", "notice", "nav-month", "nav-places", "nav-profile"];
function tutorialActiveStep(): number {
  if (!state || screen !== "month") return 0;
  const tut = engineMeta(state).tutorial;
  return tut?.status === "active" ? Math.max(1, Math.min(6, tut.step)) : 0;
}
function coachActive(): { targetId: string; step: number } | null {
  if (!state) return null;
  const g = engineMeta(state).coachGuide;
  return g?.kind === "NPC" ? g : null;
}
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

/* Original NpcLinkedText (AppView.lua FirstNpcLinkedContent): only the
   FIRST occurrence of the earliest-matching NPC name becomes an accent
   underlined link that opens the NPC detail; player name never links.
   Escapes first, so placeholders/<br> already resolved by callers and
   esc() stay intact. */
function npcLinked(
  raw: string,
  candidateIds: readonly string[] = JAM_NPC_IDS,
): { html: string; linkedId: string | null } {
  const html = esc(raw);
  let best: { id: string; name: string; at: number } | null = null;
  for (const id of candidateIds) {
    const name = esc(t(`npc.${id}.name`));
    if (!name) continue;
    const at = html.indexOf(name);
    if (at >= 0 && (!best || at < best.at)) best = { id, name, at };
  }
  if (!best) return { html, linkedId: null };
  const link = `<button type="button" class="npc-name-link" data-act="npc-detail:${best.id}">${best.name}</button>`;
  return {
    html: html.slice(0, best.at) + link + html.slice(best.at + best.name.length),
    linkedId: best.id,
  };
}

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
  const introducedBefore = new Set(JAM_NPC_IDS.filter(
    (id) => state!.npcRelations[id]?.introducedMonth !== undefined));
  result = engine.resolveMonth(state, prepared, choiceId);
  const meta = engineMeta(state);
  const newlyMet = JAM_NPC_IDS.filter((id) =>
    !introducedBefore.has(id) && state!.npcRelations[id]?.introducedMonth !== undefined);
  if (newlyMet.length && !meta.npcGuideShown && !result.ending) {
    meta.npcGuideShown = true;
    meta.coachGuide = { kind: "NPC", targetId: newlyMet[0]!, step: 1 };
  }
  prepared = null;
  if (result.ending) {
    ending = result.ending;
    writeSave("ending");
    screen = "ending";
    // Legacy demo ending only: black-screen teaser before the report.
    // GameOver goes straight to the final report, as in the original.
    if (ending.kind === "COMPLETED_24") endingAnimUntil = Date.now() + 4600;
  } else {
    // Save point: after month settlement, before next month starts.
    writeSave("result");
    screen = "result";
    scrollToResult = true;
  }
}
function nextMonth() {
  if (!state) return;
  // Original flow: December result -> annual report -> next annual plan
  // -> January. The report reads the year that just finished.
  if (state.time.month === 12) {
    writeSave("annual");
    screen = "annual";
    return;
  }
  engine.nextMonth(state);
  writeSave("month-start");
  startMonth();
}
function confirmAnnual() {
  if (!state) return;
  engine.nextMonth(state);
  writeSave("month-start");
  planChoice = state.annualPlans[state.annualPlans.length - 1]?.commitment ?? "KEEP_REGULAR";
  screen = "plan";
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
  else if (save.stage === "annual") screen = "annual";
  else if (save.stage === "result" && result) screen = "result";
  else startMonth(); // month-start (or mid-month legacy): re-prepare
}
function identitySpecs(identityId: string | null) {
  const identity = registration.identities.find((i) => i.value === identityId);
  return Array.isArray(identity?.specializations) ? identity.specializations : [];
}
function currentProfile() {
  if (!setup.identity) return null;
  return buildInitialProfile(
    registration, occupational, setup.identity, setup.subtype, setup.entryReasonIndex,
  );
}
function fmt(template: string, values: Record<string, string | number>): string {
  return template.replace(/\{(\w+)(?::02)?\}/g, (_, k: string) => {
    const v = values[k] ?? "";
    return template.includes(`{${k}:02}`) ? String(v).padStart(2, "0") : String(v);
  });
}

function newGame() {
  const profile = currentProfile();
  if (!profile || !setup.identity || !setup.gender || !setup.lifeBackground || !setupCommitment) return;
  const def = definitions.annualCommitments.find((c) => c.id === setupCommitment);
  state = createNewGame({
    name: setup.name.trim(),
    identityId: setup.identity,
    // SetupView hard-codes the initial wish.
    wish: "JUST_TRY",
    commitment: setupCommitment,
    seed: Math.floor(Math.random() * 2 ** 31),
    subtype: setup.subtype ?? undefined,
    gender: setup.gender,
    lifeBackground: { ...setup.lifeBackground } as Record<string, string>,
    lifeTags: lifeBackgroundTags(setup.lifeBackground),
    weeklyTargetRange: def?.hiddenWeeklyTargetRange,
  });
  state.liveState = {
    ...state.liveState,
    health: profile.health,
    energy: profile.energy,
    stress: profile.stress,
  };
  const meta = engineMeta(state);
  meta.profile = {
    bodyType: profile.bodyType,
    strengthLabel: profile.strengthLabel,
    enduranceLabel: profile.enduranceLabel,
    occupationalConditionId: profile.occupationalConditionId,
    entryReasonKey: profile.entryReasonKey,
  };
  meta.tutorial = { status: "active", step: 1 };
  if (setup.rareTalentId) meta.rareTalentId = setup.rareTalentId;
  meta.rareTalentDrawsRemaining = setup.rareDrawsRemaining;
  planOpen = false;
  ending = null;
  writeSave("month-start");
  loadingUntil = Date.now() + 1600;
  startMonth();
}

/* ---------------- original chrome (LocationChrome.lua) ----------------
   MONTH: CoverHeader h112 + status cells minH36. Other pages: CompactHeader
   h40. Bottom navigation h62 (padding 6), buttons h48, labels [本月][地点]
   [本人] fontSize13, active bg header + borderTop 2 accent. */
function survivalText(): string {
  if (!state) return "";
  const abs = Math.max(1, state.time.absoluteMonth);
  const years = Math.floor(abs / 12);
  const months = abs % 12;
  if (years > 0 && months > 0) return fmt(u("survivalYM"), { y: years, m: months });
  if (years > 0) return fmt(u("survivalY"), { y: years });
  return fmt(u("survivalM"), { m: months });
}
function moneyHtml(fontSize: number, iconSize: number): string {
  if (!state) return "";
  return `<span class="money-amount" style="font-size:${fontSize}px"><img src="${asset("image/ui/living-money-icon.png")}" style="width:${iconSize}px;height:${iconSize}px" alt="">¥${state.economy.balance}</span><span class="money-label">${u("moneyLabel")}</span>`;
}
function coverHeader(): string {
  if (!state) return "";
  return `<header class="cover-header">
    <img class="cover-city" src="${asset("image/ui/header-city.webp")}" alt="">
    <div class="cover-main">
      <div class="cover-title">${u("title")}</div>
      <div class="cover-tagline">${u("coverTagline")}</div>
      <div class="cover-money">${moneyHtml(12, 15)}</div>
    </div>
    <div class="cover-actions">
      <button class="header-action" data-act="settings">${u("settingsBracket")}</button>
      <button class="header-action" data-act="help">${u("helpBracket")}</button>
    </div>
  </header>
  <div class="status-cells">
    <div class="status-cell">${icon(ICON.clock, 14)}<span class="cell-label">${u("livedFor")}</span><span>${survivalText()}</span></div>
    <div class="status-cell divider">${icon(ICON.calendar, 14)}<span>${fmt(u("yearMonth"), { y: state.time.year, m: state.time.month })}</span></div>
  </div>`;
}
function compactHeader(): string {
  if (!state) return "";
  return `<header class="compact-header">
    <span class="compact-title">${u("title")}</span>
    <span class="compact-money">${moneyHtml(10, 14)}</span>
    <button class="compact-action" data-act="settings">${u("settings")}</button>
    <button class="compact-action" data-act="help">${u("helpBracket").replace(/[\[\]]/g, "")}</button>
  </header>`;
}
/* BuildLiveStatus: panel padding 12/7 gap1, rows minH27 gap6, icon box
   22x20 (icon16), label w34 font10 muted, track h9 border1 line bg
   surfaceMuted, value w76 font9 right "v/100", badge 48x19 font8 bold. */
function liveStatus(): string {
  if (!state) return "";
  const live = state.liveState;
  const labelFor = (key: string, v: number): string => {
    if (key === "health") return u(v >= 80 ? "health_good" : v >= 60 ? "health_ok" : v >= 40 ? "health_unstable" : v >= 20 ? "health_poor" : "health_danger");
    if (key === "energy") return u(v >= 80 ? "energy_full" : v >= 60 ? "energy_ok" : v >= 40 ? "energy_mid" : v >= 20 ? "energy_low" : "energy_empty");
    return u(v >= 80 ? "stress_overload" : v >= 60 ? "stress_high" : v >= 40 ? "stress_mid" : v >= 20 ? "stress_calm" : "stress_easy");
  };
  const colors = (key: string, v: number): [string, string] => {
    if (key === "stress") {
      if (v >= 80) return ["var(--danger)", "#ebcfca"];
      if (v >= 60) return ["var(--accent-dark)", "var(--accent-soft)"];
      if (v >= 40) return ["var(--accent)", "#ebe0bf"];
      return ["var(--success)", "#d3e2d7"];
    }
    if (key === "energy" && v < 25) return ["var(--danger)", "#ebcfca"];
    return key === "health"
      ? ["var(--success)", "var(--raised)"]
      : ["var(--line-strong)", "var(--raised)"];
  };
  const row = (key: "health" | "energy" | "stress", label: string, iconPath: string) => {
    const v = Math.max(0, Math.min(100, live[key]));
    const [fg, bg] = colors(key, v);
    const max = key === "health" ? Math.round(live.maxHealth ?? 100) : 100;
    return `<div class="live-row">
      <span class="live-icon">${icon(iconPath, 16)}</span>
      <span class="live-label">${label}</span>
      <span class="live-track"><i style="width:${v}%;background:${fg}"></i></span>
      <span class="live-value">${Math.round(v)}/${max}</span>
      <span class="live-badge" style="color:${fg};background:${bg};border-color:${fg}">${labelFor(key, v)}</span>
    </div>`;
  };
  return `<section class="live-status" data-tutorial="notice">
    ${row("health", u("health"), ICON.health)}
    ${row("energy", u("energy"), ICON.energy)}
    ${row("stress", u("stress"), ICON.stress)}
  </section>`;
}
function bottomNav(): string {
  const tab = (act: string, label: string, active: boolean) =>
    `<button class="bottom-tab ${active ? "active" : ""}" data-act="${act}" data-tutorial="nav-${act}">${label}</button>`;
  return `<nav class="bottom-nav">
    ${tab("month", u("tabMonth"), screen === "month" || screen === "result")}
    ${tab("places", u("tabLocations"), screen === "places")}
    ${tab("profile", u("tabProfile"), screen === "profile" || screen === "people")}
  </nav>`;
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
  return `<div class="scene" data-tutorial="scene"><div class="scene-stage">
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
    <div class="scene-narration">${npcLinked(narration).html}</div>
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
      ${row("⛶", u("fullscreen"), document.fullscreenElement ? u("exitFullscreen") : u("enterFullscreen"), "fullscreen")}
      ${readSave() ? row("↺", u("replayTutorial"), u("replayTutorialHint"), "replay-tutorial") : ""}
      ${inGame ? row("←", u("returnToTitle"), u("returnToTitleHint"), "to-title") : ""}
      ${inGame ? row("▣", u("endLife"), "", "end-life") : ""}
    </div></div>`;
}

function spotlightOverlay(
  step: number, total: number, title: string, body: string,
  target: string, nextLabel: string, markers: boolean,
): string {
  return `<div class="coach-overlay" data-coach-target="${target}">
    <div class="coach-dim dim-top"></div><div class="coach-dim dim-left"></div>
    <div class="coach-dim dim-right"></div><div class="coach-dim dim-bottom"></div>
    <div class="coach-glow"></div><div class="coach-outline"></div>
    ${markers ? '<div class="coach-marker"></div><div class="coach-marker"></div><div class="coach-marker"></div>' : ""}
    <div class="coach-card" role="dialog" aria-label="${esc(title)}">
      <div class="coach-head"><span class="coach-count">${step} / ${total}</span><b>${esc(title)}</b></div>
      <p class="coach-body">${esc(body)}</p>
      <div class="coach-actions">
        <button class="coach-skip" data-act="coach-skip">${u("tutorialSkip")}</button>
        <button class="coach-next" data-act="coach-next">${nextLabel}</button>
      </div>
    </div>
  </div>`;
}
function tutorialModal(): string {
  const step = tutorialActiveStep();
  if (step) {
    return spotlightOverlay(step, 6, u(`tut${step}Title` as UiKey),
      u(`tut${step}Body` as UiKey), TUT_TARGETS[step - 1]!,
      step < 6 ? u("tutorialNextArrow") : u("tutorialStartLiving"), step === 1);
  }
  const coach = coachActive();
  if (coach) {
    const target = coach.step === 1 ? "nav-profile"
      : coach.step === 4 ? "profile-tab-records" : `npc-card-${coach.targetId}`;
    return spotlightOverlay(coach.step, 4, u(`coachNpc${coach.step}Title` as UiKey),
      u(`coachNpc${coach.step}Body` as UiKey), target,
      coach.step < 4 ? u("tutorialNextArrow") : u("tutorialDone"), false);
  }
  return "";
}
function loadingOverlay(): string {
  if (Date.now() >= loadingUntil) return "";
  const line = 1 + Math.floor(Math.random() * 8);
  return `<div class="loading-overlay"><div class="loading-title">${u("loadingTitle")}</div>
    <div class="loading-line">${u(`loadingLine${line}` as UiKey)}</div></div>`;
}
/* Legacy demo-ending teaser: black screen inside the phone, vertical
   pixel text fading in character by character, then the ending page.
   Click skips. */
function endingAnimOverlay(): string {
  if (Date.now() >= endingAnimUntil) return "";
  if (lang === "en") {
    // English teaser is horizontal: two centered lines fading in one by one.
    const line = (text: string, delay: number) =>
      `<div class="ending-teaser-line" style="animation-delay:${delay.toFixed(2)}s">${esc(text)}</div>`;
    return `<div class="ending-teaser horizontal" data-act="skip-ending-anim" role="button" aria-label="${esc(u("endingTeaser2"))}">
      ${line(u("endingTeaser1"), 0.5)}${line(u("endingTeaser2"), 1.9)}
    </div>`;
  }
  const col = (text: string, base: number) =>
    `<div class="ending-teaser-col">${[...text].map((ch, i) =>
      `<span style="animation-delay:${(base + i * 0.28).toFixed(2)}s">${esc(ch)}</span>`).join("")}</div>`;
  return `<div class="ending-teaser" data-act="skip-ending-anim" role="button" aria-label="${esc(u("endingTeaser2"))}">
    ${col(u("endingTeaser1"), 0.5)}${col(u("endingTeaser2"), 1.9)}
  </div>`;
}
/* Position dim cutout/outline/card around the target, original values:
   padding 6 (nav 3), card left16 width viewport-32, below target +12 or
   above, dim rgba(5,20,17,.7), outline accent 3px radius4. */
function layoutCoach(root: HTMLElement) {
  const overlay = root.querySelector<HTMLElement>(".coach-overlay");
  if (!overlay) return;
  const targetName = overlay.dataset.coachTarget ?? "";
  const target = root.querySelector<HTMLElement>(`[data-tutorial="${targetName}"]`);
  target?.scrollIntoView({ block: "center", behavior: "instant" as ScrollBehavior });
  const pr = overlay.getBoundingClientRect();
  const tr = target?.getBoundingClientRect();
  // Compact fit scales the stage with a transform; rects come back in
  // scaled px while style offsets are in design px — convert.
  const scale = overlay.offsetWidth ? pr.width / overlay.offsetWidth : 1;
  const prW = overlay.offsetWidth || pr.width;
  const prH = overlay.offsetHeight || pr.height;
  const pad = targetName.startsWith("nav-") ? 3 : 6;
  let x = 12, y = 180, w = prW - 24, h = 140;
  if (tr) {
    x = Math.max(0, (tr.left - pr.left) / scale - pad);
    y = Math.max(0, (tr.top - pr.top) / scale - pad);
    w = Math.min(prW - x, tr.width / scale + pad * 2);
    h = Math.min(prH - y, tr.height / scale + pad * 2);
    h = Math.min(h, Math.max(48, prH - y - 68));
  }
  const set = (sel: string, css: string) => {
    const el = overlay.querySelector<HTMLElement>(sel);
    if (el) el.style.cssText = css;
  };
  set(".dim-top", `left:0;top:0;width:${prW}px;height:${y}px`);
  set(".dim-left", `left:0;top:${y}px;width:${x}px;height:${h}px`);
  set(".dim-right", `left:${x + w}px;top:${y}px;width:${Math.max(0, prW - x - w)}px;height:${h}px`);
  set(".dim-bottom", `left:0;top:${y + h}px;width:${prW}px;height:${Math.max(0, prH - y - h)}px`);
  set(".coach-outline", `left:${x}px;top:${y}px;width:${w}px;height:${h}px`);
  set(".coach-glow", `left:${Math.max(0, x - 3)}px;top:${Math.max(0, y - 3)}px;width:${w + 6}px;height:${h + 6}px`);
  const card = overlay.querySelector<HTMLElement>(".coach-card");
  if (card) {
    card.style.width = `${Math.max(240, prW - 32)}px`;
    card.style.maxHeight = `${prH - 24}px`;
    const cardH = Math.min(card.offsetHeight || 164, prH - 24);
    const below = y + h + 12;
    const above = y - cardH - 12;
    let top: number;
    if (below + cardH <= prH - 12) top = below;
    else if (above >= 12) top = above;
    else top = Math.max(12, (prH - cardH) / 2);
    top = Math.min(Math.max(12, top), Math.max(12, prH - cardH - 12));
    card.style.top = `${top}px`;
  }
  const markers = overlay.querySelectorAll<HTMLElement>(".coach-marker");
  if (markers.length) {
    ["equipment", "window", "character"].forEach((id, i) => {
      const hs = root.querySelector<HTMLElement>(`[data-hotspot="${id}"]`);
      const el = markers[i];
      if (!hs || !el) return;
      const r = hs.getBoundingClientRect();
      el.style.cssText = `left:${(r.left - pr.left) / scale - 3}px;top:${(r.top - pr.top) / scale - 3}px;width:${r.width / scale + 6}px;height:${r.height / scale + 6}px;animation-delay:${i * 0.12}s`;
    });
  }
}

/* ---------------- screens ---------------- */
/* StartPage.lua: green900 + frame-outer-96 sliced frame, header
   (title 26.25 / subtitle 9.75 / VERSION 7.5, minH72), cover scene with
   caption gradient overlay (h48, caption 9), menu panel (primary h86 /
   secondary h68 / dividers), footer h42 设置 · 帮助. Small layout values
   (viewport <430) — the phone screen is 392 wide. */
function saveTimeText(save: SaveFile): string | null {
  const d = new Date(save.savedAt);
  if (Number.isNaN(d.getTime())) return null;
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}
function titleScreen(): string {
  const save = readSave();
  const action = (
    act: string, icon: string, title: string, detail: string, primary: boolean,
  ) => `<button class="start-action ${primary ? "primary" : "secondary"}" data-act="${act}">
      ${primary ? `<span class="start-accent"></span>` : ""}
      <span class="start-action-inner">
        <span class="start-icon">${icon}</span>
        <span class="start-texts"><span class="start-title">${esc(title)}</span><span class="start-detail">${esc(detail)}</span></span>
        <span class="start-arrow">→</span>
      </span>
    </button>`;
  const divider = `<div class="start-divider"></div>`;
  let menu: string;
  if (save) {
    const t = saveTimeText(save);
    const detail = t
      ? fmt(u("continueSummary"), { y: save.state.time.year, m: String(save.state.time.month).padStart(2, "0"), t })
      : fmt(u("continueSummaryNoTime"), { y: save.state.time.year, m: String(save.state.time.month).padStart(2, "0") });
    menu = action("continue", "▶", u("continueGame"), detail, true)
      + divider + action("new", "＋", u("newGame"), u("newGameDetailSave"), false)
      + divider + action("load-save", "▣", u("loadSave"), u("loadSaveDetail"), false);
  } else {
    menu = action("new", "＋", u("newGame"), u("newGameDetailFresh"), true)
      + divider + `<div class="start-action disabled" aria-disabled="true">
          <span class="start-action-inner">
            <span class="start-icon">▶</span>
            <span class="start-texts"><span class="start-title">${u("continueGame")}</span><span class="start-detail">${u("noContinueDetail")}</span></span>
          </span>
        </div>`
      + divider + action("load-save", "▣", u("loadSave"), u("loadSaveDetail"), false);
  }
  return `<section class="screen title-screen">
    <div class="start-frame" style="border-image-source:url('${asset("image/ui/frame-outer-96.png")}')">
      <div class="start-page">
        <header class="start-header">
          <div class="start-heading">
            <div class="start-game-name">${u("title")}</div>
            <div class="start-subtitle">${u("subtitle")}</div>
          </div>
          <div class="start-version">${u("version")}</div>
        </header>
        <div class="start-scene-wrap"><div class="start-scene">
          <img src="${asset("image/ui/start-page-cover.webp")}" alt="">
          <div class="start-caption"><span>${u(`sceneLine${startSceneLine}` as UiKey)}</span></div>
        </div></div>
        <nav class="start-menu">${menu}</nav>
        <footer class="start-footer">
          <button class="start-footer-link" data-act="settings">${u("settings")}</button>
          <span class="start-footer-dot">·</span>
          <button class="start-footer-link" data-act="help-start">${u("help")}</button>
          <span class="start-footer-dot">·</span>
          <button class="start-footer-link" data-act="fullscreen">${document.fullscreenElement ? u("exitFullscreen") : u("fullscreen")}</button>
        </footer>
      </div>
    </div>
  </section>`;
}
function startModals(): string {
  if (!startModal) return "";
  const save = readSave();
  const head = (title: string) =>
    `<div class="modal-head"><b>${esc(title)}</b><button class="btn small" data-act="close-start-modal">✕</button></div>`;
  if (startModal === "help") {
    const topics = [1, 2, 3, 4, 5, 6, 7];
    return `<div class="modal-backdrop" data-act="close-start-modal">
      <div class="modal start-modal help-modal" role="dialog" aria-label="${u("help")}">
        ${head(u("help"))}
        <div class="help-topics">${topics.map((n) => `
          <div class="help-topic"><b>${u(`helpTopic${n}Title` as UiKey)}</b>
          <p>${esc(u(`helpTopic${n}Body` as UiKey))}</p></div>`).join("")}</div>
      </div></div>`;
  }
  if (startModal === "new") {
    // BuildNewGameModal, single H5 slot presented as 存档 01.
    return `<div class="modal-backdrop">
      <div class="modal start-modal" role="dialog" aria-label="${u("newGameModalTitle")}">
        ${head(u("newGameModalTitle"))}
        <p class="start-modal-body">${u("newGameModalBody")}</p>
        <button class="start-slot sel">${fmt(u("slotLabel"), { n: "01" })}　${save ? esc(fmt(u("slotSummary"), { name: save.state.playerName, y: save.state.time.year, m: String(save.state.time.month).padStart(2, "0") })) : u("emptySlot")}</button>
        <p class="start-modal-status">${u("overwriteStatus")}</p>
        <div class="start-modal-actions">
          <button class="btn start-cancel" data-act="close-start-modal">${u("cancel")}</button>
          <button class="btn start-confirm" data-act="new-confirm">${u("overwriteStart")}</button>
        </div>
      </div></div>`;
  }
  // BuildLoadSaveModal: slot card + real export/import (H5 single slot).
  const t = save ? saveTimeText(save) : null;
  const abs = save ? Math.max(1, save.state.time.absoluteMonth) : 0;
  const lived = abs >= 12
    ? fmt(u(abs % 12 ? "survivalYM" : "survivalY"), { y: Math.floor(abs / 12), m: abs % 12 })
    : fmt(u("survivalM"), { m: abs });
  const card = save
    ? `<button class="start-load-card" data-act="continue">
        <span class="start-load-name">${fmt(u("slotLabel"), { n: "01" })}</span>
        <span class="start-load-meta">${esc(fmt(u("loadCardMeta"), { name: save.state.playerName, s: lived, y: save.state.time.year, m: String(save.state.time.month).padStart(2, "0") }))}</span>
        <span class="start-load-time">${t ? fmt(u("savedAtLine"), { t }) : u("savedAtNone")}</span>
      </button>`
    : `<div class="start-load-card empty"><span class="start-load-meta">${fmt(u("slotLabel"), { n: "01" })}　${u("emptySlot")}</span></div>`;
  return `<div class="modal-backdrop" data-act="close-start-modal">
    <div class="modal start-modal" role="dialog" aria-label="${u("loadSave")}">
      ${head(u("loadSave"))}
      ${card}
      <div class="row">
        <button class="btn small" data-act="export" ${save ? "" : "disabled"}>${u("exportSave")}</button>
        <label class="btn small file-btn">${u("importSave")}<input type="file" accept="application/json" data-act-file="import" hidden></label>
      </div>
    </div></div>`;
}

/* ---------------- SetupView (original structure) ---------------- */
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
function dropdown(
  group: string,
  placeholder: string,
  options: Array<{ value: string; label: string; cost?: string }>,
  selected: string | null,
): string {
  return `<select class="dropdown" data-select="${group}" aria-label="${esc(placeholder)}">
    <option value="" ${selected ? "" : "selected"}>${esc(placeholder)}</option>
    ${options.map((o) => `<option value="${esc(o.value)}" ${o.value === selected ? "selected" : ""}>${esc(o.label)}${o.cost ? `　${esc(o.cost)}` : ""}</option>`).join("")}
  </select>`;
}
function lifeBgLabel(group: string, value: string): string {
  const opt = (lifeBgOptions[group] ?? []).find((o) => o.value === value);
  return opt ? t(opt.label) : value;
}
function lifeBgSummary(bg: LifeBackground): string {
  return [
    lifeBgLabel("relationships", bg.relationship),
    lifeBgLabel("residences", bg.residence),
    lifeBgLabel("careResponsibilities", bg.care),
    lifeBgLabel("pets", bg.pet),
  ].join(" · ");
}
function bodyTypeLabel(profile: { bodyType: string } | null, gender: string | null): string {
  if (!profile) return u("notGenerated");
  if (profile.bodyType === "slim") {
    return u(`bodyType_slim_${gender ?? "nonbinary"}` as UiKey);
  }
  return u(`bodyType_${profile.bodyType}` as UiKey);
}

function setupScreen(): string {
  const profile = currentProfile();
  const specs = identitySpecs(setup.identity);
  const validation = validateSetup({
    name: setup.name,
    gender: setup.gender,
    identity: setup.identity,
    specialization: setup.subtype,
    hasSpecializations: specs.length > 0,
    lifeBackground: setup.lifeBackground,
  });
  const statusText = u(`status${validation === "ready" ? "Ready" : validation[0]!.toUpperCase() + validation.slice(1)}` as UiKey);
  const occ = setup.identity ? occupational[setup.identity] : undefined;
  const talent = rareTalents.items.find((i) => i.id === setup.rareTalentId);
  const statRow = (label: string, iconPath: string, value: number | null, cls: string) => `
    <div class="setup-stat-row">${icon(iconPath, 16)}<span class="setup-stat-label">${label}</span>
      <span class="setup-stat-value">${value ?? "--"}</span>
      <span class="setup-stat-track"><i class="${cls}" style="width:${value ?? 0}%"></i></span></div>`;
  const impression = (label: string, iconPath: string, value: string) => `
    <div class="impression-cell"><div class="impression-head">${icon(iconPath, 16)}<span>${label}</span></div>
      <div class="impression-value">${esc(value)}</div></div>`;
  const paragraphs = profile ? t(profile.entryReasonKey).split(/<br><br>/) : [];
  return `<section class="screen scroll setup-screen" id="setup-scroll">
    <div class="setup-title-row">
      <h2 class="setup-title">${u("setupTitle")}</h2>
      <button class="random-all" data-act="random-all">${icon(ICON.random, 16)}<span>${u("randomAll")}</span></button>
    </div>
    <div class="setup-card">
      <div class="setup-sec">${u("secIdentity")}</div>
      <label class="field"><span>${u("name")}</span>
        <input id="setup-name" maxlength="12" placeholder="${u("namePlaceholder")}" value="${esc(setup.name)}"></label>
      <label class="field"><span>${u("gender")}</span></label>
      <div class="gender-row">${registration.genders.map((g) => `
        <button class="gender-btn ${setup.gender === g.value ? "sel" : ""}" data-set="gender:${g.value}">${esc(t(g.label))}</button>`).join("")}</div>
      <label class="field"><span>${u("identity")}</span></label>
      ${dropdown("identity", u("identityPlaceholder"),
        registration.identities.map((i) => ({ value: i.value, label: t(i.label) })), setup.identity)}
      ${specs.length ? `<label class="field"><span>${u("specialization")}</span></label>
        ${dropdown("subtype", u("specializationPlaceholder"),
          specs.map((s) => ({ value: s.value, label: t(s.label) })), setup.subtype)}` : ""}
      <div class="lifebg-section">
        <div class="lifebg-title">${u("lifeBackground")}</div>
        <p class="lifebg-hint">${u("lifeBackgroundHint")}</p>
        ${setup.lifeBackground ? `
          <div class="lifebg-summary">${esc(lifeBgSummary(setup.lifeBackground))}</div>
          <div class="lifebg-cost">${fmt(u("monthlyCostAbout"), { n: estimatedMonthlyLivingCost(setup.lifeBackground) })}</div>
          <div class="row">
            <button class="btn small lifebg-btn" data-act="lifebg-reroll">${u("lifeBackgroundReroll")}<span class="reroll-icon">${icon(ICON.random, 11)}</span></button>
            <button class="btn small lifebg-btn" data-act="lifebg-adjust">${u("lifeBackgroundAdjust")}</button>
          </div>`
        : `<button class="btn small lifebg-btn" data-act="lifebg-random">${u("lifeBackgroundRandom")}</button>`}
      </div>
    </div>
    <div class="setup-card">
      <div class="setup-sec">${u("secBody")}</div>
      <div class="setup-stats">
        ${statRow(u("health"), ICON.health, profile?.health ?? null, "hp")}
        ${statRow(u("energy"), ICON.energy, profile?.energy ?? null, "en")}
        ${statRow(u("stress"), ICON.stress, profile?.stress ?? null, "st")}
      </div>
      <div class="impression-row">
        ${impression(u("bodyType"), ICON.bodyType, bodyTypeLabel(profile, setup.gender))}
        ${impression(u("strength"), ICON.strength, profile ? u(`strength_${profile.strengthLabel}` as UiKey) : u("notGenerated"))}
        ${impression(u("endurance"), ICON.healthScene, profile ? u(`endurance_${profile.enduranceLabel}` as UiKey) : u("notGenerated"))}
      </div>
      <div class="body-notes">
        <div class="setup-sec small">${u("bodyNotes")}</div>
        <div class="condition-card">
          <div class="condition-head"><b>${occ ? esc(t(occ.conditionName)) : u("notGenerated")}</b>
            <span class="condition-level">Lv.1</span></div>
          <p>${occ ? esc(t(occ.summary)) : u("notGenerated")}</p>
        </div>
        <div class="remark-row">
          <div class="remark-tags">
            ${(occ?.remarks ?? [u("notGenerated"), u("notGenerated")]).map((r) => `<span class="remark-tag">${esc(occ ? t(r) : r)}</span>`).join("")}
          </div>
          <button class="talent-entry" data-act="talent-open">${icon(ICON.rareTalent, 16)}<span>${talent ? `${u("rareTalentTitle")} · ${esc(t(talent.name))}` : u("rareTalentGet")}</span></button>
        </div>
      </div>
    </div>
    <div class="entry-card">
      <div class="entry-head">${icon(ICON.healthScene, 18)}<span>${u("entryReasonTitle")}</span></div>
      <div class="entry-label">${u("entryTrigger")}</div>
      <p class="entry-body">${profile ? esc(paragraphs[0] ?? "") : u("entryPlaceholder")}</p>
      <div class="entry-label">${u("entryDecision")}</div>
      <p class="entry-decision">${profile ? esc(paragraphs[1] ?? "") : u("entryNoDecision")}</p>
      <div class="entry-result">
        <div class="entry-label">${u("entryResult")}</div>
        <p class="entry-body">${profile ? esc(paragraphs[2] ?? "") : u("entryNoResult")}</p>
        <div class="entry-conclusion">${profile && paragraphs[2] ? u("entryCardDone") : u("entryWaiting")}</div>
      </div>
    </div>
    <div class="setup-actions">
      <div class="setup-status">${u("statusPrefix")}${statusText}</div>
      <button class="btn primary big setup-submit" data-act="start-plan" ${validation === "ready" ? "" : "disabled"}>${u("startPlan")}</button>
      <button class="btn" data-act="to-title">${u("back")}</button>
    </div>
  </section>`;
}

function lifeBgModal(): string {
  if (!lifeBgDraft) return "";
  const draft = lifeBgDraft;
  const cost = (n: string) => fmt(u("costLabel"), { n });
  const opts = (group: string, values: string[], costFor: (v: string) => string) =>
    values.map((v) => ({ value: v, label: lifeBgLabel(group, v), cost: costFor(v) }));
  return `<div class="modal-backdrop" data-act="lifebg-cancel">
    <div class="modal setup-modal" role="dialog" aria-label="${u("lifeBackgroundEditTitle")}">
      <div class="modal-head"><b>${u("lifeBackgroundEditTitle")}</b>
        <button class="btn small" data-act="lifebg-cancel">✕</button></div>
      <label class="field"><span>${u("relationshipStatus")}</span></label>
      ${dropdown("bg-relationship", "", opts("relationships", relationshipOptions(setup.subtype), () => ""), draft.relationship)}
      <label class="field"><span>${u("residenceStatus")}</span></label>
      ${dropdown("bg-residence", "", opts("residences", residenceOptions(draft.relationship, setup.subtype),
        (v) => cost(String(residenceCost(v, draft.relationship)))), draft.residence)}
      <label class="field"><span>${u("careStatus")}</span></label>
      ${dropdown("bg-care", "", opts("careResponsibilities", careOptions(setup.identity, setup.subtype),
        (v) => cost(v === "none" ? "0" : "10～30")), draft.care)}
      <label class="field"><span>${u("petStatus")}</span></label>
      ${dropdown("bg-pet", "", opts("pets", ["none", "has_pet"], (v) => cost(v === "has_pet" ? "5" : "0")), draft.pet)}
      <div class="lifebg-cost">${fmt(u("livingCostPerMonth"), { n: estimatedMonthlyLivingCost(draft) })}</div>
      <div class="row">
        <button class="btn small" data-act="lifebg-cancel">${u("cancel")}</button>
        <button class="btn primary" data-act="lifebg-save">${u("saveAdjust")}</button>
      </div>
    </div></div>`;
}

function talentModal(): string {
  if (!talentOpen) return "";
  const talent = rareTalents.items.find((i) => i.id === setup.rareTalentId);
  const remaining = setup.rareDrawsRemaining;
  return `<div class="modal-backdrop" data-act="talent-close">
    <div class="modal setup-modal" role="dialog" aria-label="${u("rareTalentTitle")}">
      <div class="modal-head"><b>${u("rareTalentTitle")}</b>
        <button class="btn small" data-act="talent-close">✕</button></div>
      ${talent ? `
        <div class="talent-rarity">${esc(t(talent.rarity))}</div>
        <div class="talent-name">${fmt(u("rareTalentGot"), { name: t(talent.name) })}</div>
        <p>${esc(t(talent.description))}</p>
        <div class="talent-effect">${esc(t(talent.effect))}</div>`
      : `<p class="talent-intro">${u("rareTalentIntro1")}</p>
         <p class="hint">${u("rareTalentIntro2")}</p>
         <p class="hint">${u("rareTalentIntro3")}</p>`}
      <div class="talent-remaining">${fmt(u("rareTalentRemaining"), { n: remaining, max: rareTalents.maxDraws })}</div>
      <button class="btn primary big" data-act="talent-draw" ${remaining <= 0 ? "disabled" : ""}>
        ${remaining <= 0 ? u("rareTalentExhausted") : fmt(u(talent ? "rareTalentDrawAgain" : "rareTalentDraw"), { n: remaining })}</button>
      <div class="row"><span style="flex:1"></span>
        <button class="btn small" data-act="talent-close">${u("rareTalentKeep")}</button></div>
    </div></div>`;
}

function annualPlanModal(): string {
  if (!planOpen) return "";
  return `<div class="modal-backdrop" data-act="plan-close">
    <div class="modal setup-modal" role="dialog" aria-label="${u("annualPlanModalTitle")}">
      <div class="modal-head"><b>${u("annualPlanModalTitle")}</b>
        <button class="btn small" data-act="plan-close">✕</button></div>
      <div class="plan-question">${icon(ICON.calendar, 22)}<span>${u("annualPlanQuestion")}</span></div>
      <p class="hint">${u("annualPlanHint2")}</p>
      ${definitions.annualCommitments.map((c, i) => `
        <button class="plan-row ${setupCommitment === c.id ? "sel" : ""}" data-set="commitment:${c.id}">
          <span class="plan-marker">${setupCommitment === c.id ? "▣" : "□"} ${String(i + 1).padStart(2, "0")}</span>
          <span class="plan-text"><b>${esc(t(c.label))}</b><small>${esc(t(c.description))}</small></span>
        </button>`).join("")}
      <button class="btn primary big" data-act="start" ${setupCommitment ? "" : "disabled"}>${u("registerPlan")}</button>
    </div></div>`;
}

function monthScreen(): string {
  if (!state || !prepared) return "";
  const ev = prepared.event;
  const npcId = ev.eventNpcId && (JAM_NPC_IDS as readonly string[]).includes(ev.eventNpcId)
    ? ev.eventNpcId
    : undefined;
  const badge = (ev as { eventBadge?: string }).eventBadge;
  const linkCandidate = ev.npcIds?.[0] ?? ev.eventNpcId;
  const linkedNpcId = linkCandidate
    && (JAM_NPC_IDS as readonly string[]).includes(linkCandidate)
    && state.npcRelations[linkCandidate]?.introducedMonth !== undefined
    ? linkCandidate : null;
  const titleLink = linkedNpcId
    ? npcLinked(t(ev.title), [linkedNpcId])
    : { html: esc(t(ev.title)), linkedId: null };
  const bodyHtml = linkedNpcId && !titleLink.linkedId
    ? npcLinked(t(ev.body), [linkedNpcId]).html
    : esc(t(ev.body));
  return `<section class="screen scroll month-screen">
    ${coverHeader()}
    <div class="month-body">
      ${sceneHtml()}
      ${liveStatus()}
      ${prepared.careerEvent ? `<div class="panel career" data-tutorial="notice"><small>${u("careerNote")}</small><b>${esc(t(prepared.careerEvent.title))}</b><p>${esc(t(prepared.careerEvent.body))}</p></div>` : ""}
      <article class="response-section" data-tutorial="response">
        <div class="response-titlebar">
          <span class="response-title">${u("responseTitle")}</span>
          ${badge ? `<span class="event-tag">${esc(t(badge))}</span>` : ""}
        </div>
        <div class="response-head">
          <div class="response-portrait">
            ${npcId ? `<img src="${asset(`image/npc_${npcId}_avatar.webp`)}" alt="">` : icon(ICON.healthScene, 24)}
          </div>
          <div class="response-text">
            <h2 class="event-title">${titleLink.html}</h2>
            <p class="event-body">${bodyHtml}</p>
          </div>
        </div>
        <div class="choices">
          ${ev.choices.map((c, i) => {
            const affordable = typeof c.cost !== "number" || c.cost <= 0 || state!.economy.balance >= c.cost;
            return `<button class="choice-row ${selectedChoice === c.id ? "sel" : ""}" data-choice="${esc(c.id)}" ${affordable ? "" : "disabled"}>
              <span class="choice-marker">${selectedChoice === c.id ? "▣" : "□"} ${String(i + 1).padStart(2, "0")}</span>
              <span class="choice-text">${esc(t(c.text))}</span>
              ${typeof c.cost === "number" && c.cost > 0 ? `<span class="choice-cost">¥${c.cost}</span>` : ""}
            </button>`;
          }).join("")}
        </div>
        <button class="primary-action" data-act="submit-choice" ${selectedChoice ? "" : "disabled"}>
          ${selectedChoice ? u("submitChoice") : u("chooseOne")}</button>
      </article>
      <div class="page-footer">${u("pageFooter")}</div>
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
/* LocationPage original structure: 地点22 + intro10 muted; 本月现场17 bold
   + 已处理 n/2 badge (accentSoft/accentDark, padding7/3 radius2) + hint9;
   HealthSceneCard minH132 padding12 radius3, left rail w42 header bg with
   number17 bold + icon box24, name16 bold, desc11 muted, signal tags,
   right status tag + action text8. PermanentServiceSection: 常驻服务16 +
   医院/按摩/路边摊8 disabled + 不消耗次数9 bold accentDark, 3-col grid
   gap7, cards minH114 padding8/9 radius3, icon box24, name11 bold, desc8. */
function placesScreen(): string {
  if (!state) return "";
  const meta = engineMeta(state);
  const left = placeActionsLeft(state);
  const used = 2 - left;
  const now = state.time.absoluteMonth;
  const owned = new Set(meta.ownedItems ?? []);
  const handledCount = (id: string) =>
    (meta.placeLog ?? []).filter((r) => r.month === now && r.id === id).length;
  const live = state.liveState;
  const poorRecovery = live.energy < 50 || live.stress >= 60;
  const scenes = [
    {
      id: "overtime", icon: ICON.stress, name: u("scene_load_name"),
      desc: u("scene_load_desc"),
      status: live.stress >= 65 ? u("scene_load_status_high")
        : live.energy < 45 ? u("scene_load_status_low") : u("scene_load_status_sit"),
      signals: live.stress >= 65
        ? [u("signal_stress_up"), u("signal_sitting")]
        : [u("signal_energy_down"), u("signal_sitting")],
      cost: 0,
    },
    {
      id: "gym_train", icon: ICON.gym, name: u("scene_gym_name"),
      desc: u("scene_gym_desc"), status: u("scene_gym_status"),
      signals: [u("signal_training_stable")], cost: 0,
    },
    {
      id: "rest_home", icon: ICON.home, name: u("scene_home_name"),
      desc: poorRecovery ? u("scene_home_desc_poor") : u("scene_home_desc_good"),
      status: poorRecovery ? u("scene_home_status_poor") : u("scene_home_status_good"),
      signals: poorRecovery
        ? [u("signal_sleep_bad"), u("signal_energy_down")]
        : [u("signal_sleep_good"), u("signal_recovery_good")],
      cost: 0,
    },
    {
      id: "city_walk", icon: ICON.tree, name: "City Walk",
      desc: u("place_city_walk_hint"), status: u("scene_gym_status"),
      signals: [], cost: 0,
    },
  ];
  const sceneCard = (scene: (typeof scenes)[number], index: number) => {
    const handled = handledCount(scene.id);
    const locked = left <= 0;
    const actionText = handled > 0 && !locked
      ? u("handleAgain")
      : handled > 0
        ? fmt(u("handledTimes"), { n: handled })
        : locked
          ? u("notHandledThisMonth")
          : u("enterHandle");
    return `<button class="scene-card ${locked ? "locked" : ""} ${handled ? "processed" : ""}"
        data-place="${scene.id}">
      <span class="scene-rail"><span class="scene-index">${String(index + 1).padStart(2, "0")}</span>
        <span class="scene-icon-box">${icon(scene.icon, 20)}</span></span>
      <span class="scene-info">
        <span class="scene-name">${esc(scene.name)}</span>
        <span class="scene-desc">${esc(scene.desc)}</span>
        <span class="signal-row">${scene.signals.map((s) => `<span class="signal-tag">${esc(s)}</span>`).join("")}</span>
      </span>
      <span class="scene-side">
        <span class="status-tag ${handled ? "processed" : ""}">${handled ? fmt(u("handledTimes"), { n: handled }) : esc(scene.status)}</span>
        <span class="scene-action">${actionText}</span>
      </span>
    </button>`;
  };
  const serviceCard = (
    id: string, iconPath: string, name: string, desc: string, disabled: boolean,
  ) => {
    const handled = handledCount(id);
    return `<button class="service-card ${handled ? "processed" : ""}" data-place="${esc(id)}" ${disabled ? "disabled" : ""}>
      <span class="service-head"><span class="service-icon-box">${icon(iconPath, 20)}</span>
        <span class="service-name">${esc(name)}</span></span>
      <span class="service-desc">${esc(desc)}</span>
      <span class="service-action">${handled ? fmt(u("handledTimes"), { n: handled }) : u("enterHandle")}</span>
    </button>`;
  };
  const metNpcs = JAM_NPC_IDS.filter((id) => {
    const rel = state!.npcRelations[id];
    return rel && rel.introducedMonth !== undefined;
  });
  return `<section class="screen scroll places-screen">
    ${compactHeader()}
    <div class="places-body">
      <div class="places-head">
        <div class="places-title">${u("placesHeadline")}</div>
        <p class="places-intro">${u("placesIntro")}</p>
      </div>
      <div class="monthly-scene-head">
        <div class="monthly-scene-row">
          <span class="monthly-scene-title">${u("monthlyScene")}</span>
          <span class="handled-badge">${fmt(u("handledCount"), { n: used, max: 2 })}</span>
        </div>
        <p class="monthly-scene-hint">${u("monthlySceneHint")}</p>
      </div>
      <div class="scene-cards">${scenes.map(sceneCard).join("")}</div>
      <div class="services-head">
        <span class="services-title">${u("permanentServices")}</span>
        <span class="services-list">${u("permanentServicesList")}</span>
        <span class="services-free">${u("noActionCost")}</span>
      </div>
      <div class="service-grid">
        ${serviceCard("hospital", ICON.hospital, u("place_hospital"), u("service_hospital_desc"), left <= 0 || state.economy.balance < 20)}
        ${serviceCard("massage", ICON.massage, u("place_massage"), u("service_massage_desc"), left <= 0 || state.economy.balance < 15)}
        ${serviceCard("street_stall", ICON.streetStall, u("place_street_stall"), u("service_stall_desc"), left <= 0 || state.economy.balance < 8)}
        ${metNpcs.map((id) => serviceCard(`npc_visit:${id}`, ICON.healthScene, `${u("npcVisitName")} · ${t(`npc.${id}.name`)}`, u("npcVisitDesc"), left <= 0)).join("")}
        ${serviceCard("cat", ICON.tree, u("catName"), u("catDesc"), meta.catMonth === now)}
      </div>
      <div class="services-head">
        <span class="services-title">${u("vendingName")}</span>
        <span class="services-list">${u("vendingHint")}</span>
      </div>
      <div class="service-grid">
        <button class="service-card" data-act="open-vending">
          <span class="service-head"><span class="service-icon-box">${icon(ICON.streetStall, 20)}</span>
            <span class="service-name">${u("vendingTitle")}</span></span>
          <span class="service-desc">${meta.vendingMonth === now ? u("vendingBought") : u("vendingHint")}</span>
          <span class="service-action">${u("enterHandle")}</span>
        </button>
      </div>
      <div class="services-head">
        <span class="services-title">${u("storeName")}</span>
        <span class="services-list">${u("storeHint")}</span>
      </div>
      <div class="service-grid">
        ${STORE_ITEMS.map((it) => serviceCard(it.id, ICON.gym, placeLabel(it.id), owned.has(it.id) ? u("owned") : u(`item_${it.id}_hint` as UiKey), owned.has(it.id) || state!.economy.balance < it.cost)).join("")}
      </div>
      <div class="places-footer">${u("placesFooter")}</div>
    </div>
  </section>`;
}

function resultScreen(): string {
  if (!state || !result) return "";
  /* Original MONTH_RESULT (AppView BuildMonthPage + BuildResponseResultSection):
     same month page — scene + live status, then ArchiveSection
     ">> 处理结果 <<": result lines (headline 15 bold, rest 12), change
     section grouped by category with up/down values, body-impression
     strip, money bill panel, PrimaryAction next-month label. */
  const agg = new Map<string, number>();
  for (const ch of result.ledger.statChanges) {
    agg.set(ch.target, (agg.get(ch.target) ?? 0) + ch.delta);
  }
  const catOf = (target: string): string =>
    target.startsWith("liveState.") ? "STATE"
    : target.startsWith("playerStats.") ? "BODY"
    : target.startsWith("npcRelations.") ? "RELATIONSHIP" : "OTHER";
  const labelFor = (target: string) => {
    const map: Record<string, string> = {
      "liveState.health": u("health"), "liveState.energy": u("energy"), "liveState.stress": u("stress"),
      "playerStats.weight": u("weight"), "playerStats.bodyFat": u("bodyFat"),
      "playerStats.muscleMass": u("muscle"), "playerStats.strength": u("strength"),
      "playerStats.endurance": u("endurance"),
    };
    if (map[target]) return map[target];
    const npcId = target.split(".")[1];
    if (target.startsWith("npcRelations.") && npcId) return t(`npc.${npcId}.name`);
    return target.split(".").pop() ?? target;
  };
  const catLabel: Record<string, string> = {
    TRAINING: u("resultCatTraining"), BODY: u("resultCatBody"),
    STATE: u("resultCatState"), RELATIONSHIP: u("resultCatRelationship"),
    OTHER: u("resultCatOther"),
  };
  const changeRows: Array<{ cat: string; label: string; value: string }> = [];
  if (result.training.actualVisits > 0) {
    changeRows.push({ cat: "TRAINING", label: u("training"),
      value: `${result.training.actualVisits}${lang === "zh" ? "次" : " visits"}` });
  }
  for (const [k, v] of agg.entries()) {
    if (Math.abs(v) < 0.05) continue;
    const d = Math.round(v * 10) / 10;
    changeRows.push({ cat: catOf(k), label: labelFor(k),
      value: `${d > 0 ? "↑" : "↓"}${Math.abs(d)}` });
  }
  const changeSection = (title: string, rows: typeof changeRows) => {
    if (!rows.length) return "";
    let body = "";
    for (const cat of ["TRAINING", "BODY", "STATE", "RELATIONSHIP", "OTHER"]) {
      const inCat = rows.filter((r) => r.cat === cat);
      if (!inCat.length) continue;
      body += `<div class="result-cat">${catLabel[cat]}</div>` + inCat.map((r) =>
        `<div class="result-change"><span>${esc(r.label)}</span><b>${esc(r.value)}</b></div>`).join("");
    }
    return `<div class="result-divider"></div><div class="result-sec-title">${title}</div>${body}`;
  };
  const lines = result.resultText.map((l, i) => {
    const text = typeof l === "string"
      ? t(l).replace(/\s*\{\w+\}/g, "") : fmt(t(l.key), l.params);
    return `<p class="result-line ${i === 0 ? "headline" : ""}">${npcLinked(text).html}</p>`;
  }).join("");
  const bodyChanged = changeRows.some((r) => r.cat === "BODY");
  const eco = result.economy;
  const cat = state.identity.category;
  const incomeLine = eco.income <= 0 ? u("resultIncomeNone")
    : fmt(u(cat === "freelancer" ? "resultIncomeFreelance"
      : cat === "student" ? "resultIncomeStudent"
      : cat === "family_caregiver" ? "resultIncomeCaregiver" : "resultIncomeSalary"),
      { n: eco.income });
  const bg = state.lifeBackground;
  const housingKey = bg.residence === "alone" ? "resultHousingAlone"
    : bg.residence === "shared" ? "resultHousingShared"
    : bg.residence === "with_partner"
      ? (bg.relationship === "married" ? "resultHousingMarried" : "resultHousingPartner")
      : "resultHousingOther";
  const opening = eco.balance - eco.income + eco.housingCost + eco.careCost + eco.petCost;
  const totalChange = eco.balance - opening;
  const bill = `<div class="result-bill ${totalChange >= 0 ? "" : "neg"}">
    <div>${esc(incomeLine)}</div>
    ${eco.housingCost > 0 ? `<div>${esc(fmt(u(housingKey), { n: eco.housingCost }))}</div>` : ""}
    ${eco.careCost > 0 ? `<div>${esc(fmt(u("resultCare"), { n: eco.careCost }))}</div>` : ""}
    ${eco.petCost > 0 ? `<div>${esc(fmt(u("resultPet"), { n: eco.petCost }))}</div>` : ""}
    <div class="result-balance">${esc(fmt(u("resultBalanceLine"),
      { from: opening, to: eco.balance }))}</div>
  </div>`;
  const nextLabel = state.time.month === 12 ? u("resultAnnualSummary")
    : fmt(u("resultNextMonth"), { m: String(state.time.month + 1).padStart(2, "0") });
  return `<section class="screen scroll month-screen">
    ${coverHeader()}
    <div class="month-body">
      ${sceneHtml()}
      ${liveStatus()}
      <article class="response-section" id="result-section">
        <div class="response-titlebar">
          <span class="response-title">${u("resultSectionTitle")}</span>
        </div>
        ${result.rescued ? `<p class="result-line headline">${u("rescued")}</p>` : ""}
        ${lines}
        ${changeSection(u("resultThisAction"), changeRows)}
        ${bodyChanged ? `<button class="result-body-strip" data-act="profile">${u("resultBodyImpression")}</button>` : ""}
        ${bill}
        <button class="primary-action" data-act="next">${nextLabel}</button>
      </article>
      <div class="page-footer">${u("pageFooter")}</div>
    </div>
  </section>`;
}

/* BuildAnnualReportPage: wish / commitment / actual / body / life state /
   important person / annual result, then next year's plan or archive. */
function annualScreen(): string {
  if (!state) return "";
  const report = engine.annualReport(state);
  const entry = (label: string, primary: string, secondary = "") => `
    <div class="annual-entry">
      <div class="annual-label">${esc(label)}</div>
      <div class="annual-primary">${esc(primary)}</div>
      ${secondary ? `<div class="annual-secondary">${esc(secondary)}</div>` : ""}
    </div>`;
  const important = report.importantNpcId
    ? entry(
        u("annualImportant"),
        t(`npc.${report.importantNpcId}.name`),
        report.importantNpcStateText
          ? t(report.importantNpcStateText)
          : u("annualImportantNoneBody"),
      )
    : entry(u("annualImportant"), u("annualImportantNone"), u("annualImportantNoneBody"));
  const actualSecondary =
    report.disappearedMonths >= 3
      ? fmt(u("annualDisappeared"), { n: report.disappearedMonths })
      : "";
  const bodySecondary = report.hasAnomaly ? u("annualBodyAnomaly") : "";
  return `<section class="screen scroll">
    ${compactHeader()}
    <img class="header-city" src="${asset("image/ui/header-city.webp")}" alt="">
    <h2>${u("annualReportTitle")} · ${esc(fmt(u("annualReportHeading"), { name: state.playerName, y: report.year }))}</h2>
    <p class="hint">${esc(fmt(u("annualStats"), { planned: report.plannedSessions, visits: report.gymVisits, effective: report.effectiveSessions }))}</p>
    <div class="panel">
      ${entry(u("annualWish"), t(`definitions.wishes.${report.initialWish}.label`))}
      ${entry(u("annualCommitment"), t(`definitions.annualCommitments.${report.commitment}.label`))}
      ${entry(u("annualActual"), u(report.actualTextKey as UiKey), actualSecondary)}
      ${entry(u("annualBody"), u(report.bodyTextKey as UiKey), bodySecondary)}
      ${entry(u("annualLifeState"), u(report.lifeStateKey as UiKey))}
      ${important}
      ${entry(u("annualResult"), u(report.endingTitleKey as UiKey), `${u(report.endingTextKey as UiKey)}\n${u(report.identificationKey as UiKey)}`)}
    </div>
    <button class="btn primary big" data-act="confirm-annual">${u("annualNextPlan")}</button>
    <button class="btn danger-btn big" data-act="end-life">${u("endLife")}</button>
  </section>`;
}

function planScreen(): string {
  return `<section class="screen scroll">
    ${compactHeader()}
    <img class="header-city" src="${asset("image/ui/header-city.webp")}" alt="">
    <h2>${u("annualPlanTitle")} · ${u("year")} ${state?.time.year}</h2>
    <p class="hint">${u("annualPlanBody")}</p>
    ${optionCards("plan", definitions.annualCommitments.map((c) => ({ value: c.id, label: t(c.label), hint: t(c.description) })), planChoice)}
    <button class="btn primary big" data-act="confirm-plan">${u("confirmPlan")}</button>
  </section>`;
}

/* Profile page original structure (ProfileComponents/ProfileOverview/
   ProfileBody/ProfileHistory): hero header, tabs 总览/身体/关系/记录 h32,
   overview card with IdentityHeader + 角色画像 + 人物关系 + 当前状态 +
   负债情况 + 本月; body tab ModuleCards; records timeline. */
const profileIcon = (name: string, size: number) =>
  `<img class="px-icon" src="${asset(`image/ui/profile-icons/${name}.webp`)}" style="width:${size}px;height:${size}px" alt="">`;
function moduleCard(title: string, right: string, body: string, accent = ""): string {
  return `<section class="module-card" ${accent ? `style="border-left:3px solid ${accent}"` : ""}>
    <div class="module-head"><span>${esc(title)}</span>${right ? `<span class="module-right">${esc(right)}</span>` : ""}</div>
    ${body}</section>`;
}
function knownNpcIds(): string[] {
  if (!state) return [];
  return JAM_NPC_IDS.filter((id) => {
    const rel = state!.npcRelations[id];
    return !!rel && rel.introducedMonth !== undefined;
  });
}
function profileOverview(): string {
  if (!state) return "";
  const meta = engineMeta(state);
  const scene = resolveTheatre(state, theatreContent.gymObservations);
  const portraitArt = scene.characterArt.includes("empty")
    ? "character-neutral" : scene.characterArt;
  const category = state.identity.category;
  const careerStatus = category === "freelancer" ? u("careerFreelance")
    : category === "family_caregiver" ? u("careerCaregiver") : u("careerEmployed");
  const income = monthlyIncomeFor(state, economyJson.monthlyIncome);
  const identityDisplay = t(`registration.identities.${category}.label`)
    + (state.identity.subtype
      ? ` · ${t(`registration.identities.${category}.specializations.${state.identity.subtype}.label`)}`
      : "");
  const wish = t(`definitions.wishes.${state.initialWish}.label`);
  const portraitItem = (label: string, value: string, iconName: string, divider: boolean) =>
    `<div class="portrait-item ${divider ? "divider" : ""}">${profileIcon(iconName, 21)}
      <div><div class="portrait-label">${esc(label)}</div><div class="portrait-value">${esc(value)}</div></div></div>`;
  const bodyType = meta.profile
    ? bodyTypeLabel(meta.profile, state.gender ?? null) : u("notGenerated");
  const strengthLabel = meta.profile?.strengthLabel
    ? u(`strength_${meta.profile.strengthLabel}` as UiKey) : `${Math.round(state.playerStats.strength)}`;
  // 人物关系 (expandable, life background + recent interactions)
  const known = knownNpcIds();
  const bg = state.lifeBackground as LifeBackground | undefined;
  const bgRows: Array<[string, string]> = bg ? [
    [u("relationshipStatus"), lifeBgLabel("relationships", bg.relationship)],
    [u("residenceStatus"), lifeBgLabel("residences", bg.residence)],
    [u("careStatus"), lifeBgLabel("careResponsibilities", bg.care)],
    [u("petStatus"), lifeBgLabel("pets", bg.pet)],
  ] : [];
  const recent = known.slice(0, 2).map((id) => {
    const rel = state!.npcRelations[id]!;
    const stage = t(`npc.${id}.relationshipStages.${rel.stage}.label`);
    return `<div class="recent-row">
      <img src="${asset(`image/npc_${id}_avatar.webp`)}" alt="">
      <div><div class="recent-name">${esc(t(`npc.${id}.name`))}</div>
      <div class="recent-stage">${esc(stage.startsWith("npc.") ? rel.stage : stage)}</div></div></div>`;
  }).join("");
  const relBody = profileRelExpanded ? `<div class="rel-body">
      <div class="rel-body-title">${u("profileLifeBackground")}</div>
      ${bgRows.map(([k, v]) => `<div class="rel-bg-row"><span class="rel-bg-label">${esc(k)}</span><span class="rel-bg-value">${esc(v)}</span></div>`).join("")}
      ${recent ? `<div class="rel-body-title recent">${u("recentInteractions")}</div>${recent}` : ""}
      <div class="rel-more"><button class="text-action" data-act="profile-tab-relations">${u("viewAllRelations")}</button></div>
    </div>` : "";
  const anomalies = Object.values(state.activeAnomalies).filter((a) => a.level > 0);
  const statusRows = anomalies.length
    ? anomalies.map((a) => `<div class="status-item">
        <div class="status-item-head"><span>${esc(t(`body.partLabels.${a.part}`))}</span>
        <span class="kind-tag">${u("level")}${a.level}</span></div>
        <div class="status-impact">${fmt(u("anomalyImpact"), { n: a.level })}</div></div>`).join("")
    : `<div class="profile-empty">${u("noPriorityStatus")}</div>`;
  const sectionTitle = (title: string, right: string, iconName: string) =>
    `<div class="profile-section-title">${profileIcon(iconName, 18)}<span>${esc(title)}</span>${right ? `<span class="module-right">${esc(right)}</span>` : ""}</div>`;
  return `<div class="overview-card">
    <div class="identity-header">
      <div class="identity-row">
        <div class="identity-portrait"><img src="${asset(`image/ui/scene/${portraitArt}.webp`)}" alt=""></div>
        <div class="identity-main">
          <div class="identity-name-row"><span class="identity-name">${esc(state.playerName)}</span>
            <button class="career-menu-btn" data-act="career-menu" aria-label="…">${careerMenuOpen ? "×" : "…"}</button></div>
          <div class="identity-display">${esc(identityDisplay)}</div>
          <div class="identity-wish"><div class="portrait-label">${u("initialWish")}</div><div>${esc(wish)}</div></div>
          <span class="career-chip">${careerStatus}</span>
        </div>
      </div>
      ${careerMenuOpen ? `<div class="career-actions">${fmt(u("careerLine"), { status: careerStatus, income, next: "MAX" })}</div>` : ""}
    </div>
    <div class="profile-section">
      ${sectionTitle(u("characterPortrait"), "", "person")}
      <div class="portrait-row">
        ${portraitItem(u("bodyType"), bodyType, "body-shape", false)}
        ${portraitItem(u("strength"), strengthLabel, "strength", true)}
      </div>
    </div>
    <div class="profile-section">
      <button class="rel-heading" data-act="profile-rel-toggle">
        ${profileIcon("relationship", 18)}<span class="rel-title">${u("relationshipsTitle")}</span>
        <span class="module-right">${fmt(u("knownCount"), { n: known.length })}</span>
        <span class="rel-arrow">${profileRelExpanded ? "^" : "v"}</span>
      </button>
      ${bg ? `<div class="rel-summary">${esc(lifeBgSummary(bg))}</div>` : ""}
      ${relBody}
    </div>
    <div class="profile-section">
      ${sectionTitle(u("currentStatus"), fmt(u("itemsCount"), { n: anomalies.length }), "health")}
      ${statusRows}
      <div class="rel-more"><button class="text-action" data-act="profile-tab-body">${u("viewBodyDetail")}</button></div>
    </div>
    <div class="profile-section">
      ${sectionTitle(u("debtTitle"), "", "money")}
      <div class="profile-empty">${u("noDebt")}</div>
    </div>
    <div class="profile-section last">
      ${sectionTitle(u("thisMonth"), "", "calendar")}
      <div class="month-row"><span>${u("monthSummaryDefault")}</span>
        <button class="text-action" data-act="month">${u("viewMonth")}</button></div>
    </div>
  </div>`;
}
function profileBody(): string {
  if (!state) return "";
  const s = state.playerStats;
  const meta = engineMeta(state);
  const anomalies = Object.values(state.activeAnomalies).filter((a) => a.level > 0);
  const stateRow = (name: string, impact: string, kind: string) =>
    `<div class="state-row">${profileIcon("health", 18)}
      <div class="state-main"><div class="state-name">${esc(name)}</div>
      <div class="state-impact">${esc(impact)}</div></div>
      <span class="state-kind">${esc(kind)}</span></div>`;
  const anomalyRows = (list: typeof anomalies) => list.map((a) =>
    stateRow(t(`body.partLabels.${a.part}`), fmt(u("anomalyImpact"), { n: a.level }),
      `${u("level")}${a.level}`)).join("");
  const temp = anomalies.filter((a) => a.level <= 1);
  const longTerm = anomalies.filter((a) => a.level >= 2);
  const gear = meta.ownedItems ?? [];
  const evalRow = (label: string, value: string, iconName: string) =>
    `<div class="eval-row"><span class="eval-icon">${profileIcon(iconName, 20)}</span>
      <span class="eval-label">${esc(label)}</span><span class="eval-value">${esc(value)}</span></div>`;
  const dataRow = (label: string, value: string) =>
    `<div class="eval-row"><span class="eval-label wide">${esc(label)}</span>
      <span class="eval-value">${esc(value)}</span></div>`;
  const talentId = meta.rareTalentId;
  return `<div class="profile-tab-body">
    ${moduleCard(u("anomalyPanel"), anomalies.length ? fmt(u("itemsCount"), { n: anomalies.length }) : u("noneYet"),
      anomalies.length
        ? anomalyRows(anomalies)
          + `<button class="btn small" data-act="places">${u("anomalyHospital")} →</button>`
        : `<div class="profile-empty dim">${u("anomalyNone")}</div>`, "var(--danger)")}
    ${moduleCard(u("tempStatus"), temp.length ? fmt(u("itemsCount"), { n: temp.length }) : u("noneYet"),
      temp.length ? anomalyRows(temp) : `<div class="profile-empty dim">${u("noTempStatus")}</div>`, "var(--accent-dark)")}
    ${moduleCard(u("longTermStatus"), longTerm.length ? fmt(u("itemsCount"), { n: longTerm.length }) : u("noneYet"),
      longTerm.length ? anomalyRows(longTerm) : `<div class="profile-empty dim">${u("noLongTermStatus")}</div>`, "var(--accent-dark)")}
    ${moduleCard(u("permanentStatus"), u("noneYet"),
      `<div class="profile-empty dim">${u("noPermanentStatus")}</div>`, "var(--danger)")}
    ${moduleCard(u("maintenanceStatus"), gear.length ? fmt(u("itemsCount"), { n: gear.length }) : u("noneYet"),
      gear.length ? gear.map((id) => stateRow(placeLabel(id), u(`item_${id}_hint` as UiKey), u("gear"))).join("")
        : `<div class="profile-empty dim">${u("noMaintenance")}</div>`, "var(--success)")}
    ${moduleCard(u("bodyEvaluation"), u("tapForExplanation"),
      evalRow(u("bodyType"), meta.profile ? bodyTypeLabel(meta.profile, state.gender ?? null) : u("notGenerated"), "body-shape")
      + evalRow(u("strength"), meta.profile?.strengthLabel ? u(`strength_${meta.profile.strengthLabel}` as UiKey) : `${Math.round(s.strength)}`, "strength")
      + evalRow(u("endurance"), meta.profile?.enduranceLabel ? u(`endurance_${meta.profile.enduranceLabel}` as UiKey) : `${Math.round(s.endurance)}`, "health"))}
    ${moduleCard(u("bodyData"), "",
      dataRow(u("weight"), `${s.weight} kg`) + dataRow(u("bodyFat"), `${s.bodyFat}%`)
      + dataRow(u("muscle"), `${s.muscleMass} kg`) + dataRow(u("strength"), `${Math.round(s.strength)}`)
      + dataRow(u("endurance"), `${Math.round(s.endurance)}`)
      + dataRow(u("plan"), t(`definitions.annualCommitments.${state.annualPlans[state.annualPlans.length - 1]?.commitment}.label`)))}
    ${moduleCard(u("talentFile"), talentId ? "" : u("noneYet"),
      talentId
        ? `<div class="talent-name">${esc(t(`rareTalent.items.${talentId}.name`))}</div>
           <div class="talent-desc">${esc(t(`rareTalent.items.${talentId}.description`))}</div>
           <div class="talent-effect">${esc(t(`rareTalent.items.${talentId}.effect`))}</div>`
        : `<div class="profile-empty dim">${u("noTalent")}</div>`, "var(--accent-dark)")}
  </div>`;
}


/* EndLifeModal.lua: 归档本局 confirm (danger header stripe). */
function endLifeModal(): string {
  if (!endLifeOpen) return "";
  return `<div class="modal-backdrop" data-act="end-life-cancel">
    <div class="modal end-life-modal" role="dialog" aria-label="${u("endLifeTitle")}">
      <div class="modal-head danger"><b>${u("endLifeTitle")}</b></div>
      <p class="end-life-q">${u("endLifeQuestion")}</p>
      <p class="hint">${u("endLifeBody")}</p>
      <div class="row">
        <button class="btn" data-act="end-life-cancel">${u("endLifeContinue")}</button>
        <button class="btn danger-btn" data-act="end-life-confirm">${u("endLifeConfirm")}</button>
      </div>
    </div></div>`;
}
/* NpcEventReviewModal.lua: archived story events with the player's choice. */
function reviewModal(): string {
  if (!reviewNpcId || !state) return "";
  const rel = state.npcRelations[reviewNpcId];
  const records = rel?.completedEvents ?? [];
  const body = records.length ? records.map((eventId) => {
    const title = t(`event.${eventId}.title`);
    const choiceId = state!.triggeredEvents[eventId]?.lastChoiceId;
    const choice = choiceId ? t(`event.${eventId}.choice.${choiceId}.label`) : "";
    return `<div class="review-record"><b>${npcLinked(title.startsWith("event.") ? eventId : title).html}</b>
      ${choice && !choice.startsWith("event.")
        ? `<small>${u("reviewYourChoice")}：${npcLinked(choice).html}</small>` : ""}</div>`;
  }).join("") : `<div class="review-empty"><b>${u("reviewEmpty")}</b>
      <p class="hint">${u("reviewEmptyBody")}</p></div>`;
  return `<div class="modal-backdrop" data-act="close-review">
    <div class="modal" role="dialog" aria-label="${u("reviewTitle")}">
      <div class="modal-head"><b>${u("reviewTitle")} · ${esc(t(`npc.${reviewNpcId}.name`))}</b>
        <button class="btn small" data-act="close-review">✕</button></div>
      <div class="review-list">${body}</div>
      <p class="npc-detail-footer">${u("reviewFooter")}</p>
    </div></div>`;
}

/* EconomyPanel vending modal: title 自动贩卖机, 今天怎么办 + balance,
   message line, product cards (name/price/effect/“description”/buy). */
function vendingModal(): string {
  if (!vendingOpen || !state) return "";
  const meta = engineMeta(state);
  const purchased = meta.vendingMonth === state.time.absoluteMonth;
  const cards = VENDING_ITEMS.map((it) => {
    const affordable = state!.economy.balance >= it.cost;
    const enabled = !purchased && affordable;
    const btn = purchased ? u("vendingBought") : affordable ? u("vendingBuy") : u("vendingNoMoney");
    return `<div class="vending-card">
      <div class="vending-card-head"><b>${esc(placeLabel(it.id))}</b>
        <span class="vending-price">¥${it.cost}</span></div>
      <div class="vending-effect">${esc(u(`item_${it.id}_effect` as UiKey))}</div>
      <div class="vending-desc">“${esc(u(`item_${it.id}_desc` as UiKey))}”</div>
      <button class="vending-buy" data-act="vending-buy:${it.id}" ${enabled ? "" : "disabled"}>${btn}</button>
    </div>`;
  }).join("");
  return `<div class="modal-backdrop" data-act="close-vending">
    <div class="modal vending-modal" role="dialog" aria-label="${u("vendingTitle")}">
      <div class="modal-head"><b>${u("vendingTitle")}</b>
        <button class="btn small" data-act="close-vending">✕</button></div>
      <div class="vending-top"><span>${u("vendingToday")}</span>
        <span class="vending-balance">¥${state.economy.balance} ${u("moneyLabel")}</span></div>
      <p class="vending-message">${esc(vendingMessage || u("vendingHint"))}</p>
      <div class="vending-list">${cards}</div>
    </div></div>`;
}

/* NpcRelationshipDetail.Build: unknown card, or info column + full-body
   portrait column, event-review entry on top, footer note. */
const AWARENESS_ORDER: Record<string, number> = {
  UNKNOWN: 0, HEARD_ABOUT: 1, SEEN: 2, INTRODUCED: 3, FAMILIAR: 4, TRUSTED: 5, CLOSE: 6,
};
function npcDetail(id: string): string {
  if (!state) return "";
  const rel = state.npcRelations[id];
  const met = !!rel && rel.introCompleted;
  const back = `<button class="npc-detail-back" data-act="npc-back">${u("npcBackToList")}${
    met ? "" : `<span class="spacer"></span><span class="dim">${u("npcNotMetYet")}</span>`}</button>`;
  if (!met) {
    return moduleCard(u("relationshipsTitle"), u("npcOnlyHeard"), `${back}
      <div class="npc-unknown-head"><span class="npc-unknown-mark">?</span>
        <span class="npc-unknown-name">${esc(t(`npc.${id}.name`))}</span></div>
      <p class="npc-unknown-desc">${esc(t(`npc.${id}.unknownDescription`))}</p>`);
  }
  const r = rel!;
  const npc = (npcsData.npcs as Record<string, Record<string, unknown>>)[id] ?? {};
  const showCode = (AWARENESS_ORDER[r.awarenessStage] ?? 0) >= AWARENESS_ORDER.FAMILIAR!;
  const valueRow = (k: string, v: string, good = false) =>
    `<div class="npc-value-row"><span class="k">${esc(k)}</span>
       <span class="v ${good ? "good" : ""}">${esc(v || u("npcNotRecorded"))}</span></div>`;
  const section = (title: string) => `<div class="npc-section">${esc(title)}</div>`;
  // NpcProfileService.UnlockedFields gating (awareness / flag / event).
  const fields = (npc.profileFields ?? {}) as Record<string, {
    value: string; requiredAwareness?: string; requiredFlag?: string; requiredEvent?: string;
  }>;
  const unlocked = (f?: { requiredAwareness?: string; requiredFlag?: string; requiredEvent?: string }) =>
    !!f && (!f.requiredAwareness ||
      (AWARENESS_ORDER[r.awarenessStage] ?? 0) >= (AWARENESS_ORDER[f.requiredAwareness] ?? 99)) &&
    (!f.requiredFlag || !!r.flags[f.requiredFlag]) &&
    (!f.requiredEvent || r.completedEvents.includes(f.requiredEvent));
  const fieldRow = (label: string, key: string, good = false) =>
    unlocked(fields[key]) ? valueRow(label, t(fields[key]!.value), good) : "";
  const tags = ((npc.personalityTags as string[]) ?? []).slice(0, 4)
    .map((k) => `<span class="npc-tag">${esc(t(k))}</span>`).join("");
  const stageLabel = t(`npc.${id}.relationshipStages.${r.stage}.label`);
  const resultLabel = r.relationshipResult
    ? t(`npc.${id}.relationshipStages.${r.relationshipResult}.label`) : "";
  const availability = r.temporarilyUnavailable ? u("npcRecentlyAbsent") : u("npcStillMeetable");
  const shared = [...r.sharedExperiences].reverse();
  const latestEvent = r.completedEvents[r.completedEvents.length - 1];
  const latestTitle = latestEvent ? t(`event.${latestEvent}.title`) : "";
  const review = `<div class="npc-review" data-act="npc-review:${id}" role="button">
      <div class="npc-review-main"><b>${u("npcEventReview")}</b>
        <small>${latestTitle && !latestTitle.startsWith("event.")
          ? esc(fmt(u("npcEventReviewLatest"), { title: latestTitle }))
          : u("npcEventReviewEmpty")}</small></div>
      <div class="npc-review-side">
        <span class="count">${fmt(u("npcEventReviewCount"), {
          n: String(r.completedEvents.length).padStart(2, "0") })}</span>
        <span class="view">${u("npcViewAll")}</span></div></div>`;
  const info = `<div class="npc-info">
    <div class="npc-info-head">
      <img src="${asset(`image/npc_${id}_avatar.webp`)}" alt="">
      <div class="who"><b>${esc(t(`npc.${id}.name`))}</b>
        <small>${esc(t(`npc.${id}.identity`))}</small></div>
    </div>
    <p class="npc-short">${esc(t(`npc.${id}.shortDescription`))}</p>
    ${tags ? `<div class="npc-tags">${tags}</div>` : ""}
    ${fieldRow(u("npcKnownIdentity"), "publicIdentity") || fieldRow(u("npcKnownIdentity"), "occupation")}
    ${fieldRow(u("npcIdentityNote"), "trainingIdentity")}
    ${fieldRow(u("npcUsuallyAppears"), "schedule")}
    ${fieldRow(u("npcKnownExperience"), "competition")}
    ${fieldRow(u("npcImportantRecord"), "record", true)}
    <div class="npc-divider"></div>
    ${npc.hideRelationshipTrack ? "" : valueRow(u("npcCurrentRelation"),
      resultLabel && !resultLabel.startsWith("npc.") ? resultLabel : u("npcNotBranched"))}
    ${valueRow(u("npcRelationStage"),
      stageLabel.startsWith("npc.") ? r.stage : stageLabel)}
    ${valueRow(u("trust"), `${Math.round(r.trust)} / 100`)}
    ${valueRow(u("npcAvailability"), availability)}
    ${section(u("npcRecentObservation"))}
    <p class="npc-observation">${esc(r.currentState
      ? t(r.currentState) : t(`npc.${id}.defaultStateText`) || u("npcNoObservation"))}</p>
    ${section(u("npcSharedRecords"))}
    ${shared.length
      ? shared.map((e) => `<p class="npc-shared">· ${esc(t(e.text))}</p>`).join("")
      : `<p class="npc-shared empty">${u("npcNoShared")}</p>`}
    ${r.relationshipResult ? valueRow(u("npcRelationResult"),
      resultLabel.startsWith("npc.") ? r.relationshipResult : resultLabel, true) : ""}
  </div>`;
  const portrait = `<div class="npc-portrait">
    <div class="cap">${u("npcFullBody")}</div>
    <img src="${asset(`image/npc_${id}_fullbody.webp`)}" alt="">
    <div class="rule"></div>
    <p class="state">${esc(t(`npc.${id}.defaultStateText`))}</p>
  </div>`;
  return moduleCard(u("relationshipsTitle"),
    showCode ? String(npc.number ?? "") : u("npcJustMet"),
    `${back}${review}<div class="npc-detail-body">${info}${portrait}</div>
     <p class="npc-detail-footer">${u("npcDetailFooter")}</p>`);
}

function profileRelations(): string {
  if (!state) return "";
  if (npcDetailId) return `<div class="profile-tab-body">${npcDetail(npcDetailId)}</div>`;
  /* Original list card (AppView BuildRelationsTab): avatar 68, name 15 +
     compact personality tags (limit 2), relation label right, subtitle /
     currentState (max 2 lines), recent icon+text, follow button, ">".
     No description / trust bar / quote on the list card; the long
     description is only a detail-page fallback (detail shows
     shortDescription, NpcRelationshipDetail.lua:178). */
  const cards = JAM_NPC_IDS.map((id) => {
    const rel = state!.npcRelations[id];
    const met = !!rel && rel.introducedMonth !== undefined;
    const heard = !met && !!rel?.discovered;
    const npc = (npcsData.npcs as Record<string, { personalityTags?: string[] }>)[id];
    const tags = met ? (npc?.personalityTags ?? []).slice(0, 2)
      .map((k) => `<span class="npc-tag compact">${esc(t(k))}</span>`).join("") : "";
    const stageLabel = rel ? t(`npc.${id}.relationshipStages.${rel.stage}.label`) : "";
    const relationText = heard ? u("npcHeardOnly")
      : met ? (stageLabel.startsWith("npc.") ? rel!.stage : stageLabel) : "";
    const sub = heard
      ? (t(`npc.${id}.unknownDescription`).startsWith("npc.")
        ? u("npcUnknownDesc") : t(`npc.${id}.unknownDescription`))
      : met ? (rel!.currentState ? t(rel!.currentState) : t(`npc.${id}.subtitle`))
      : u("notMet");
    const recent = heard ? u("npcNotMetYet")
      : met ? (rel!.temporarilyUnavailable ? u("npcRecentlyAbsent")
        : rel!.monthsSinceLastSeen === 0 ? u("npcThisMonthRecord")
        : fmt(u("npcMonthsUnseen"), { n: rel!.monthsSinceLastSeen })) : "";
    const following = engineMeta(state!).interestNpcId === id;
    return `<article class="panel person ${met ? "clickable" : ""}" data-tutorial="npc-card-${id}"
      ${met ? `data-act="npc-detail:${id}"` : ""}>
      ${met || heard
        ? `<img class="person-avatar ${heard ? "heard" : ""}" src="${asset(`image/npc_${id}_avatar.webp`)}" alt="">`
        : `<div class="person-avatar unknown">?</div>`}
      <div class="person-meta">
        <div class="person-name-row">
          <b>${met || heard ? esc(t(`npc.${id}.name`)) : "???"}</b>${tags}
          <span class="person-relation">${esc(relationText)}</span>
        </div>
        <small class="person-sub">${esc(sub)}</small>
        ${recent ? `<small class="person-recent">${icon(ICON.clock, 14)}<span>${esc(recent)}</span></small>` : ""}
      </div>${met ? `<button class="npc-follow ${following ? "on" : ""}"
        data-act="npc-follow:${id}" data-tutorial="npc-interest-${id}">${
        following ? u("npcFollowing") : u("npcFollow")}</button>
      <span class="person-chevron">&gt;</span>` : ""}
    </article>`;
  }).join("");
  return `<div class="profile-tab-body">${cards}</div>`;
}
function profileRecords(): string {
  if (!state) return "";
  const log = engineMeta(state).placeLog ?? [];
  if (!log.length) {
    return moduleCard(u("lifeRecords"), u("noneYet"),
      `<div class="records-empty">${u("noRecords")}</div>`);
  }
  const byMonth = new Map<number, string[]>();
  for (const r of log) byMonth.set(r.month, [...(byMonth.get(r.month) ?? []), r.id]);
  const months = [...byMonth.keys()].sort((a, b) => b - a);
  const body = months.map((m) => {
    const y = Math.floor((m - 1) / 12) + 1;
    const mo = ((m - 1) % 12) + 1;
    const entries = byMonth.get(m)!.map((id) =>
      `<div class="record-entry"><span class="record-type">${u("recordTypePlace")}</span>
        <span>${esc(fmt(u("recordPlace"), { place: placeLabel(id) }))}</span></div>`).join("");
    return `<div class="record-month">${profileIcon("calendar", 14)}
      <span>${u("year")} ${y} · ${u("month")} ${mo}</span><i></i></div>${entries}`;
  }).join("");
  return `<section class="module-card">
    <div class="module-head big"><span>${u("lifeRecords")}</span>
    <span class="module-right">${fmt(u("recordsCount"), { n: log.length })}</span></div>
    ${body}</section>`;
}
function profileScreen(): string {
  if (!state) return "";
  const tab = (id: typeof profileTab, label: string, iconName: string) =>
    `<button class="profile-tab ${profileTab === id ? "active" : ""}" data-act="profile-tab-${id}" data-tutorial="profile-tab-${id}">
      ${profileIcon(iconName, 15)}<span>${label}</span></button>`;
  const body = profileTab === "overview" ? profileOverview()
    : profileTab === "body" ? profileBody()
    : profileTab === "relations" ? profileRelations()
    : profileRecords();
  return `<section class="screen scroll profile-screen">${compactHeader()}
    <div class="profile-hero-wrap"><div class="profile-hero">
      <div class="profile-hero-title">${u("profile")}</div>
      <div class="profile-hero-sub">${u("profileHeroSub")}</div>
    </div>
    <nav class="profile-tabs">
      ${tab("overview", u("tabOverview"), "person")}
      ${tab("body", u("tabBody"), "body")}
      ${tab("relations", u("tabRelations"), "relationship")}
      ${tab("records", u("tabRecords"), "records")}
    </nav></div>
    ${body}
  </section>`;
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
    return `<article class="panel person"><div class="person-head">
      <img src="${asset(`image/npc_${id}_avatar.webp`)}" alt="">
      <div class="person-meta"><b>${esc(t(`npc.${id}.name`))}</b></div></div>
      <p class="person-desc">${esc(fmt(t(String(pick.text)),
        { subject: state!.playerName }))}</p></article>`;
  }).join("");
  const verdictReason =
    ending.kind === "GAME_OVER" && ending.reason ? ending.reason : null;
  const verdict = verdictReason
    ? `<div class="panel ending-verdict">
        <div class="annual-label">${esc(u(`endingVerdict_${verdictReason}_final` as UiKey))}</div>
        <div class="annual-primary">${esc(u(`endingVerdict_${verdictReason}_title` as UiKey))}</div>
        <p class="person-desc">${esc(u(`endingVerdict_${verdictReason}_body` as UiKey))}</p>
        <p class="person-desc">${esc(fmt(u(`endingVerdict_${verdictReason}_reason` as UiKey), { subject: state.playerName }))}</p>
      </div>`
    : "";
  return `<section class="screen scroll ending">
    <img class="cover dim" src="${asset("image/ui/start-page-cover.webp")}" alt="">
    <h2>${ending.kind === "COMPLETED_24" ? u("endingCompleted") : u("endingGameOver")}</h2>
    ${verdict}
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

/* ---------------- viewport fit ----------------
   Phones (direct or inside the itch.io embed): itch fixes the embed
   iframe at 480x900 even on a 390px-wide phone, so the game overflowed
   the device screen and the max-width media query never fired. Detect
   a coarse-pointer small screen, hide the case (.compact in CSS), and
   scale the 392px design stage to the *visible* width: inside an
   oversized iframe that is the device screen width, not innerWidth.
   Desktop embeds (fine pointer / large screen) keep the phone case. */
const DESIGN_W = 392;
function fitViewport() {
  const coarse = window.matchMedia("(pointer: coarse)").matches;
  const smallScreen = Math.min(window.screen.width, window.screen.height) <= 600;
  const compact = coarse && smallScreen;
  document.documentElement.classList.toggle("compact", compact);
  if (!compact) return;
  const targetW = Math.min(window.innerWidth, window.screen.width);
  const targetH = Math.min(window.innerHeight, window.screen.height);
  const scale = targetW / DESIGN_W;
  document.documentElement.style.setProperty("--fit-scale", String(scale));
  document.documentElement.style.setProperty(
    "--stage-h", `${Math.round(targetH / scale)}px`);
}

/* ---------------- render / events ---------------- */
export interface MountDeps {
  content: ContentPack;
  uiContent: UiContent;
  locale: Record<string, string>;
  lang: Lang;
  loadLocale: (lang: Lang) => Promise<Record<string, string>>;
}

export function mount(root: HTMLElement, deps: MountDeps) {
  engine = new MonthEngine(deps.content);
  registration = deps.uiContent.registration as RegistrationContent;
  occupational = deps.uiContent.occupational as OccupationalConditionContent;
  lifeBgOptions = deps.uiContent.lifeBackground as typeof lifeBgOptions;
  rareTalents = deps.uiContent.rareTalents as typeof rareTalents;
  definitions = deps.uiContent.definitions as typeof definitions;
  npcsData = deps.uiContent.npcs as typeof npcsData;
  economyJson = deps.uiContent.economy as typeof economyJson;
  theatreContent = deps.uiContent.theatre as typeof theatreContent;
  lang = deps.lang;
  locales[lang] = deps.locale;
  loadLocaleFn = deps.loadLocale;
  setup = freshSetup();
  setup.rareDrawsRemaining = rareTalents.maxDraws;
  fitViewport();
  // Built-in pixel font via FontFace API (var() inside @font-face src is
  // not honoured by browsers). The Vercel preview loader may inject a blob
  // URL for the same font file via __PIXEL_FONT_BLOB_URL__.
  const fontUrl =
    (window as unknown as { __PIXEL_FONT_BLOB_URL__?: string }).__PIXEL_FONT_BLOB_URL__ ??
    asset("fonts/fusion-pixel-12px-monospaced-sc-latin-400-normal.woff2");
  const pixelFont = new FontFace("Fusion Pixel", `url("${fontUrl}") format("woff2")`);
  pixelFont.load().then((f) => document.fonts.add(f)).catch(() => {});
  let lastViewKey = "";
  const render = () => {
    // Preserve scroll position across re-renders of the same view
    // (choice selection, modal open/close, toast); only a view
    // change (screen / profile tab / NPC detail) returns to top.
    const viewKey = `${screen}|${profileTab}|${npcDetailId ?? ""}`;
    const savedScroll = new Map<string, number>();
    if (viewKey === lastViewKey) {
      root.querySelectorAll<HTMLElement>(".screen.scroll, .modal, .help-body")
        .forEach((el) => {
          if (el.scrollTop > 0) savedScroll.set(el.className, el.scrollTop);
        });
    }
    lastViewKey = viewKey;
    const body =
      screen === "title" ? titleScreen()
      : screen === "setup" ? setupScreen()
      : screen === "month" ? monthScreen()
      : screen === "places" ? placesScreen()
      : screen === "result" ? resultScreen()
      : screen === "annual" ? annualScreen()
      : screen === "plan" ? planScreen()
      : screen === "people" ? profileScreen()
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
        <img class="case-charm" data-charm src="${asset("image/ui/charm-sticker.webp")}" alt="">
        <div class="phone-notch"></div>
        ${screen === "title" ? "" : `<div class="phone-status"><span>${esc(clock)}</span><span class="phone-icons">▂▄▆ ▰</span></div>`}
        <main class="game">${body}${state && screen !== "title" && screen !== "setup" && screen !== "ending" ? bottomNav() : ""}</main>
        ${settingsModal()}${startModals()}${fullscreenModal()}${vendingModal()}${endLifeModal()}${reviewModal()}${tutorialModal()}${loadingOverlay()}${lifeBgModal()}${talentModal()}${annualPlanModal()}${endingAnimOverlay()}
        ${notice ? `<div class="toast" role="status">${esc(notice)}</div>` : ""}
      </div>
    </div>`;
    notice = "";
    if (savedScroll.size) {
      root.querySelectorAll<HTMLElement>(".screen.scroll, .modal, .help-body")
        .forEach((el) => {
          const top = savedScroll.get(el.className);
          if (top !== undefined) el.scrollTop = top;
        });
    }
    bind(root, render);
    if (Date.now() < loadingUntil) setTimeout(render, 1650);
    if (Date.now() < endingAnimUntil) setTimeout(render, endingAnimUntil - Date.now() + 50);
    if (scrollSetupToBottom) {
      scrollSetupToBottom = false;
      const scroller = root.querySelector<HTMLElement>("#setup-scroll");
      if (scroller) scroller.scrollTop = scroller.scrollHeight;
    }
    if (scrollToResult) {
      scrollToResult = false;
      // Land on >> 处理结果 << (top-aligned, clear of the 28px status
      // strip on desktop; mobile hides the strip). Scroll only the
      // inner screen container so the desk/page itself never jumps.
      const scroller = root.querySelector<HTMLElement>(".screen.scroll");
      const section = root.querySelector<HTMLElement>("#result-section");
      if (scroller && section) {
        const offset = document.documentElement.classList.contains("compact") ? 8 : 36;
        const scale = scroller.offsetWidth
          ? scroller.getBoundingClientRect().width / scroller.offsetWidth : 1;
        scroller.scrollTop +=
          (section.getBoundingClientRect().top -
            scroller.getBoundingClientRect().top) / scale - offset;
      }
    }
    // After any programmatic scroll, so coach spotlight coords match.
    layoutCoach(root);
  };
  root.addEventListener("pointerdown", () => { void startBgm(); }, { once: true });
  document.addEventListener("fullscreenchange", () => render());
  const refit = () => { fitViewport(); layoutCoach(root); };
  window.addEventListener("resize", refit);
  window.addEventListener("orientationchange", refit);
  window.visualViewport?.addEventListener("resize", refit);
  render();
}

function bind(root: HTMLElement, render: () => void) {
  const charm = root.querySelector<HTMLElement>("[data-charm]");
  charm?.addEventListener("click", () => {
    charm.classList.remove("swinging");
    void charm.offsetWidth; // restart the swing animation
    charm.classList.add("swinging");
    charm.addEventListener("animationend",
      () => charm.classList.remove("swinging"), { once: true });
  });
  root.querySelectorAll<HTMLElement>("[data-hotspot]").forEach((el) => {
    el.addEventListener("click", () => {
      if (!state) return;
      playClick();
      const id = el.dataset.hotspot!;
      if (id === "vending") { vendingOpen = true; vendingMessage = ""; render(); return; }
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
      const nameInput = root.querySelector<HTMLInputElement>("#setup-name");
      if (nameInput) setup.name = nameInput.value;
      if (group === "plan") planChoice = value!;
      else if (group === "commitment") setupCommitment = value!;
      else if (group === "gender") setup.gender = value!;
      render();
    });
  });
  root.querySelectorAll<HTMLElement>("[data-choice]").forEach((el) => {
    el.addEventListener("click", () => {
      playClick();
      selectedChoice = el.dataset.choice!;
      render();
    });
  });
  // Setup dropdowns (identity / specialization / life-background draft).
  root.querySelectorAll<HTMLSelectElement>("[data-select]").forEach((el) => {
    el.addEventListener("change", () => {
      const group = el.dataset.select!;
      const value = el.value || null;
      const nameInput = root.querySelector<HTMLInputElement>("#setup-name");
      if (nameInput) setup.name = nameInput.value;
      if (group === "identity") {
        setup.identity = value;
        setup.subtype = null;
        setup.entryReasonIndex = 1 + Math.floor(Math.random() * 2);
        if (setup.lifeBackground && value) {
          setup.lifeBackground = normalizeLifeBackground(setup.lifeBackground, value, null);
        }
      } else if (group === "subtype") {
        setup.subtype = value;
        if (setup.lifeBackground) {
          setup.lifeBackground = normalizeLifeBackground(
            setup.lifeBackground, setup.identity, value);
        }
      } else if (lifeBgDraft && group.startsWith("bg-") && value) {
        const key = group.slice(3) as keyof LifeBackground;
        (lifeBgDraft as Record<string, string>)[key] = value;
        lifeBgDraft = normalizeLifeBackground(lifeBgDraft, setup.identity, setup.subtype);
      }
      render();
    });
  });
  const nameInputEl = root.querySelector<HTMLInputElement>("#setup-name");
  nameInputEl?.addEventListener("input", () => {
    setup.name = nameInputEl.value;
    // Update validation without re-rendering (keeps focus/caret).
    const specs = identitySpecs(setup.identity);
    const validation = validateSetup({
      name: setup.name, gender: setup.gender, identity: setup.identity,
      specialization: setup.subtype, hasSpecializations: specs.length > 0,
      lifeBackground: setup.lifeBackground,
    });
    const statusEl = root.querySelector<HTMLElement>(".setup-status");
    if (statusEl) {
      const key = `status${validation === "ready" ? "Ready" : validation[0]!.toUpperCase() + validation.slice(1)}` as UiKey;
      statusEl.textContent = u("statusPrefix") + u(key);
    }
    const submitEl = root.querySelector<HTMLButtonElement>(".setup-submit");
    if (submitEl) submitEl.disabled = validation !== "ready";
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
      startModal = null;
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
      else if (act === "replay-tutorial") {
        settingsOpen = false;
        if (state) {
          engineMeta(state).tutorial = { status: "active", step: 1 };
          if (prepared) screen = "month";
          writeSave(screen === "result" ? "result" : "month-start");
        }
      }
      else if (act === "coach-next" || act === "coach-skip") {
        if (state) {
          const meta = engineMeta(state);
          const step = tutorialActiveStep();
          if (step) {
            meta.tutorial = act === "coach-skip" || step >= 6
              ? { status: "completed", step: 6 }
              : { status: "active", step: step + 1 };
          } else if (meta.coachGuide) {
            const g = meta.coachGuide;
            if (act === "coach-skip" || g.step >= 4) meta.coachGuide = null;
            else {
              g.step += 1;
              if (g.step === 2 || g.step === 3) { screen = "profile"; profileTab = "relations"; }
              if (g.step === 4) { screen = "profile"; profileTab = "records"; }
            }
          }
          writeSave(screen === "result" ? "result" : "month-start");
        }
      }
      else if (act === "lang") {
        const next: Lang = lang === "en" ? "zh" : "en";
        void (async () => {
          if (Object.keys(locales[next]).length === 0) {
            locales[next] = await loadLocaleFn(next);
          }
          lang = next;
          localStorage.setItem(LANG_KEY, lang);
          document.documentElement.lang = lang === "en" ? "en" : "zh-CN";
          render();
        })();
      } else if (act === "continue") { startModal = null; continueSave(); }
      else if (act === "fullscreen") { settingsOpen = false; toggleFullscreen(); }
      else if (act === "close-fullscreen-guide") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        fullscreenGuideOpen = false;
      }
      else if (act === "profile-tab-overview" || act === "profile-tab-body" ||
               act === "profile-tab-relations" || act === "profile-tab-records") {
        profileTab = act.slice("profile-tab-".length) as typeof profileTab;
        npcDetailId = null;
        screen = "profile";
      }
      else if (act === "profile-rel-toggle") profileRelExpanded = !profileRelExpanded;
      else if (act?.startsWith("npc-detail:")) {
        reviewNpcId = null;
        npcDetailId = act.slice("npc-detail:".length);
        profileTab = "relations"; screen = "profile";
      }
      else if (act === "npc-back") npcDetailId = null;
      else if (act?.startsWith("npc-follow:") && state) {
        ev.stopPropagation();
        const meta = engineMeta(state);
        const id = act.slice("npc-follow:".length);
        if (meta.interestNpcId === id) {
          meta.interestNpcId = undefined;
          meta.interestGuaranteePending = false;
          meta.interestGuaranteeEligibleMonth = undefined;
          meta.interestSelectedAtMonth = undefined;
        } else {
          // NpcInterestService.Toggle: guarantee due next month.
          meta.interestNpcId = id;
          meta.interestSelectedAtMonth = state.time.absoluteMonth;
          meta.interestGuaranteeEligibleMonth = state.time.absoluteMonth + 1;
          meta.interestGuaranteePending = true;
        }
        writeSave(screen === "result" ? "result" : "month-start");
      }
      else if (act === "skip-ending-anim") endingAnimUntil = 0;
      else if (act === "end-life") { settingsOpen = false; endLifeOpen = true; }
      else if (act === "end-life-cancel") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        endLifeOpen = false;
      }
      else if (act === "end-life-confirm" && state) {
        endLifeOpen = false;
        ending = engine.archiveEnding(state);
        screen = "ending";
        writeSave("ending");
      }
      else if (act?.startsWith("npc-review:")) reviewNpcId = act.slice("npc-review:".length);
      else if (act === "close-review") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        reviewNpcId = null;
      }
      else if (act === "open-vending") { vendingOpen = true; vendingMessage = ""; }
      else if (act === "close-vending") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        vendingOpen = false;
      }
      else if (act?.startsWith("vending-buy:") && state) {
        const id = act.slice("vending-buy:".length);
        const r = doPlaceAction(state, id);
        if (r.ok) {
          const labels: Record<string, string> = {
            health: u("health"), energy: u("energy"), stress: u("stress"),
            money: u("moneyLabel"),
          };
          const parts = Object.entries(r.deltas).filter(([, v]) => v !== 0)
            .map(([k, v]) => `${labels[k] ?? k} ${v > 0 ? "+" : ""}${v}`);
          vendingMessage = `${placeLabel(id)}${parts.length ? " · " + parts.join(" · ") : ""}`;
          writeSave(screen === "result" ? "result" : "month-start");
        } else {
          vendingMessage = r.reason === "noMoney" ? u("vendingNoMoney")
            : r.reason === "already" ? u("vendingBought") : u("vendingNoResponse");
        }
      }
      else if (act === "career-menu") careerMenuOpen = !careerMenuOpen;
      else if (act === "load-save") startModal = "load";
      else if (act === "help-start") startModal = "help";
      else if (act === "close-start-modal") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        startModal = null;
      }
      else if (act === "new-confirm") {
        startModal = null;
        setup = freshSetup();
        setupCommitment = null;
        screen = "setup";
      }
      else if (act === "help") startModal = "help";
      else if (act === "new") {
        if (screen === "title" && readSave()) { startModal = "new"; }
        else {
          setup = freshSetup();
          setupCommitment = null;
          screen = "setup";
        }
      } else if (act === "random-all") {
        const pick = <T,>(arr: T[]) => arr[Math.floor(Math.random() * arr.length)]!;
        setup.name = t(pick(registration.randomNames));
        setup.gender = pick(registration.genders).value;
        setup.identity = pick(registration.identities).value;
        const specs = identitySpecs(setup.identity);
        setup.subtype = specs.length ? pick(specs).value : null;
        setup.entryReasonIndex = 1 + Math.floor(Math.random() * 2);
        setup.lifeBackground = randomLifeBackground(setup.identity, setup.subtype, Math.random);
        scrollSetupToBottom = true;
      } else if (act === "lifebg-random" || act === "lifebg-reroll") {
        const nameInput = root.querySelector<HTMLInputElement>("#setup-name");
        if (nameInput) setup.name = nameInput.value;
        setup.lifeBackground = randomLifeBackground(setup.identity, setup.subtype, Math.random);
      } else if (act === "lifebg-adjust") {
        lifeBgDraft = setup.lifeBackground
          ? { ...setup.lifeBackground }
          : randomLifeBackground(setup.identity, setup.subtype, Math.random);
      } else if (act === "lifebg-cancel") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        lifeBgDraft = null;
      } else if (act === "lifebg-save") {
        if (lifeBgDraft) {
          setup.lifeBackground = normalizeLifeBackground(lifeBgDraft, setup.identity, setup.subtype);
        }
        lifeBgDraft = null;
      } else if (act === "talent-open") talentOpen = true;
      else if (act === "talent-close") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        talentOpen = false;
      } else if (act === "talent-draw") {
        if (setup.rareDrawsRemaining > 0) {
          setup.rareDrawsRemaining -= 1;
          setup.rareTalentId = drawRareTalent(rareTalents.items, 1 + Math.floor(Math.random() * 100)).id;
        }
      } else if (act === "start-plan") {
        const nameInput = root.querySelector<HTMLInputElement>("#setup-name");
        if (nameInput) setup.name = nameInput.value;
        planOpen = true;
      } else if (act === "plan-close") {
        if (el.classList.contains("modal-backdrop") && ev.target !== el) return;
        planOpen = false;
      } else if (act === "start") {
        newGame();
      } else if (act === "submit-choice") {
        if (selectedChoice) {
          choose(selectedChoice);
          selectedChoice = null;
        }
      } else if (act === "next") nextMonth();
      else if (act === "confirm-plan") confirmPlan();
      else if (act === "confirm-annual") confirmAnnual();
      else if (act === "people") { profileTab = "relations"; screen = "profile"; }
      else if (act === "profile") {
        returnScreen = screen;
        screen = "profile";
      } else if (act === "places") screen = "places";
      else if (act === "month") { if (prepared) screen = "month"; else if (result) screen = "result"; }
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
