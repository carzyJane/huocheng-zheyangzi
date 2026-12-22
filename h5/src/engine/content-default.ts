import biYiEvents from "../content/events-npc-bi-yi.json";
import jingTaiEvents from "../content/events-npc-jing-tai.json";
import kunKunEvents from "../content/events-npc-kun-kun.json";
import leviEvents from "../content/events-npc-levi.json";
import zhouEvents from "../content/events-npc-zhou-kai-dan.json";
import careerMajor from "../content/events-career-major.json";
import linWenEvents from "../content/events-npc-lin-wen.json";
import body from "../content/events-body.json";
import bodyCombo from "../content/events-body-combo.json";
import career from "../content/events-career.json";
import npcs from "../content/npcs.json";
import economy from "../content/economy.json";
import { buildContentPack } from "./content.js";
import type { ContentPack } from "./types.js";

/**
 * Default content pack for the browser build (vite JSON imports;
 * tsconfig already has resolveJsonModule). Kept out of engine/index.ts so
 * the Node test/sim compile never has to load JSON modules — those use
 * node-content.ts with the same buildContentPack normalization.
 *
 * UI usage:
 *   import { MonthEngine } from "./engine/index.js";
 *   import { loadDefaultContent } from "./engine/content-default.js";
 *   const engine = new MonthEngine(loadDefaultContent());
 */
export function loadDefaultContent(): ContentPack {
  return buildContentPack({
    npcEvents: [...jingTaiEvents, ...linWenEvents, ...biYiEvents, ...kunKunEvents, ...leviEvents, ...zhouEvents],
    body,
    bodyCombo,
    career,
    careerMajor,
    npcs,
    economy,
  });
}
