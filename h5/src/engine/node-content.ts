import { readFileSync } from "node:fs";
import { join } from "node:path";
import { buildContentPack } from "./content.js";
import type { ContentPack } from "./types.js";

/**
 * Disk loader for tests and the sim harness (Node only; not exported from
 * engine/index.ts and never imported by the browser entry). Reads the same
 * extracted JSON the vite build bundles via content-default.ts.
 */
export function loadContentFromDisk(contentDir?: string): ContentPack {
  const dir = contentDir ?? join(process.cwd(), "src", "content");
  const read = (name: string): unknown =>
    JSON.parse(readFileSync(join(dir, name), "utf8")) as unknown;
  const npcEvents = [
    ...(read("events-npc-jing-tai.json") as unknown[]),
    ...(read("events-npc-lin-wen.json") as unknown[]),
    ...(read("events-npc-bi-yi.json") as unknown[]),
    ...(read("events-npc-kun-kun.json") as unknown[]),
    ...(read("events-npc-levi.json") as unknown[]),
    ...(read("events-npc-zhou-kai-dan.json") as unknown[]),
  ];
  return buildContentPack({
    npcEvents,
    body: read("events-body.json"),
    bodyCombo: read("events-body-combo.json"),
    career: read("events-career.json"),
    careerMajor: read("events-career-major.json"),
    npcs: read("npcs.json"),
    economy: read("economy.json"),
  });
}
