import { buildContentPack } from "./content.js";
import type { ContentPack } from "./types.js";

/**
 * Browser content loading, code-split (phase 2): every event JSON and
 * locale is a dynamic import, so the entry bundle carries only code.
 * The title screen needs one locale; event pools load in parallel
 * before mount. Node tests/sim use node-content.ts with the same
 * buildContentPack normalization.
 */

const NPC_FILES = [
  () => import("../content/events-npc-jing-tai.json"),
  () => import("../content/events-npc-tang-bo.json"),
  () => import("../content/events-npc-levi.json"),
  () => import("../content/events-npc-lu-si.json"),
  () => import("../content/events-npc-hao-tiantian.json"),
  () => import("../content/events-npc-kun-kun.json"),
  () => import("../content/events-npc-bi-yi.json"),
  () => import("../content/events-npc-lin-wen.json"),
  () => import("../content/events-npc-a-ruo.json"),
  () => import("../content/events-npc-zhou-kai-dan.json"),
  () => import("../content/events-npc-zhou-xu.json"),
  () => import("../content/events-npc-qiao-mian.json"),
  () => import("../content/events-npc-dai-quan.json"),
  () => import("../content/events-npc-zhen-ziran.json"),
  () => import("../content/events-npc-chi-zhou.json"),
  () => import("../content/events-npc-he-zu.json"),
  () => import("../content/events-npc-chang-xie.json"),
  () => import("../content/events-npc-gu-huan.json"),
  () => import("../content/events-npc-yue-zhen.json"),
];

export async function loadDefaultContent(): Promise<ContentPack> {
  const [npcModules, body, bodyCombo, career, careerMajor, lifeMajor, npcs, economy] =
    await Promise.all([
      Promise.all(NPC_FILES.map((load) => load())),
      import("../content/events-body.json"),
      import("../content/events-body-combo.json"),
      import("../content/events-career.json"),
      import("../content/events-career-major.json"),
      import("../content/events-life-status-major.json"),
      import("../content/npcs.json"),
      import("../content/economy.json"),
    ]);
  return buildContentPack({
    npcEvents: npcModules.flatMap((m) => m.default as unknown[]),
    body: body.default,
    bodyCombo: bodyCombo.default,
    career: career.default,
    careerMajor: careerMajor.default,
    lifeMajor: lifeMajor.default,
    npcs: npcs.default,
    economy: economy.default,
  });
}

/** Setup/profile data the UI reads directly (also code-split). */
export interface UiContent {
  registration: unknown;
  lifeBackground: unknown;
  rareTalents: unknown;
  occupational: unknown;
  economy: unknown;
  definitions: unknown;
  npcs: unknown;
  theatre: unknown;
}

export async function loadUiContent(): Promise<UiContent> {
  const [
    registration,
    lifeBackground,
    rareTalents,
    occupational,
    economy,
    definitions,
    npcs,
    theatre,
  ] = await Promise.all([
    import("../content/registration.json"),
    import("../content/life-background.json"),
    import("../content/rare-talents.json"),
    import("../content/occupational-conditions.json"),
    import("../content/economy.json"),
    import("../content/definitions.json"),
    import("../content/npcs.json"),
    import("../content/theatre.json"),
  ]);
  return {
    registration: registration.default,
    lifeBackground: lifeBackground.default,
    rareTalents: rareTalents.default,
    occupational: occupational.default,
    economy: economy.default,
    definitions: definitions.default,
    npcs: npcs.default,
    theatre: theatre.default,
  };
}

/** One locale at a time; the other loads on language switch. */
export async function loadLocale(
  lang: "en" | "zh",
): Promise<Record<string, string>> {
  const module =
    lang === "zh"
      ? await import("../locales/zh.json")
      : await import("../locales/en.json");
  return module.default as Record<string, string>;
}
