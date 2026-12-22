import "./style.css";
import { mount } from "./ui/app.js";

const root = document.querySelector<HTMLElement>("#app");
if (!root) throw new Error("Missing #app root");
mount(root);
