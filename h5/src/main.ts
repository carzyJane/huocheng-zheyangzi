import "./style.css";
import {
  loadDefaultContent,
  loadLocale,
  loadUiContent,
} from "./engine/content-default.js";
import { mount } from "./ui/app.js";
import type { Lang } from "./ui/strings.js";

const root = document.querySelector<HTMLElement>("#app");
if (!root) throw new Error("Missing #app root");
root.innerHTML =
  '<div style="padding:24px;font-family:monospace">Live Like This — loading receipts…</div>';

const stored = localStorage.getItem("live-like-this-lang");
const lang: Lang = stored === "zh" ? "zh" : "en";

void (async () => {
  const [content, uiContent, locale] = await Promise.all([
    loadDefaultContent(),
    loadUiContent(),
    loadLocale(lang),
  ]);
  mount(root, { content, uiContent, locale, lang, loadLocale });
})();
