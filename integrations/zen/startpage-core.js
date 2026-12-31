"use strict";
// Shared helpers for the start page scripts (core -> search -> widgets -> startpage). Everything hangs off window.SP.
// Bridge: startpage-bridge.sys.mjs over the "chameleon-startpage" WebChannel; outside Zen nothing answers and every
// widget falls back to what it has cached.
const SP = window.SP = {};
SP.$ = selector => document.querySelector(selector);
SP.state = { topSites: [], essentials: [] };
SP.icons = {};   // host -> icon of an open tab

const channelId = "chameleon-startpage";
const handlers = {};
SP.send = message => window.dispatchEvent(new CustomEvent("WebChannelMessageToChrome", {
  detail: JSON.stringify({ id: channelId, message }),
}));
SP.on = (type, fn) => { (handlers[type] ??= []).push(fn); };
window.addEventListener("WebChannelMessageToContent", event => {
  const { id, message } = event.detail ?? {};
  if (id !== channelId || !message?.type) return;
  for (const fn of handlers[message.type] ?? []) {
    try { fn(message); } catch (error) { console.warn("Start page " + message.type + ":", error); }
  }
});
SP.on("navigate", message => { if (/^https?:\/\//.test(message.url)) location.href = message.url; });

SP.load = (key, fallback) => {
  try { const value = JSON.parse(localStorage.getItem(key)); return value ?? fallback; } catch { return fallback; }
};
SP.save = (key, value) => { try { localStorage.setItem(key, JSON.stringify(value)); } catch {} };

SP.address = value => {
  const text = value.trim();
  if (!text || /\s/.test(text)) return null;
  const explicit = /^https?:\/\//i.test(text);
  const local = /^(?:localhost|\d+\.\d+\.\d+\.\d+|\[[\da-f:]+\])(?:[:/?#]|$)/i.test(text);
  const domain = /^[\p{L}\d-]+(?:\.[\p{L}\d-]+)*\.[\p{L}]{2,}(?:[:/?#]|$)/u.test(text);
  if (!explicit && !local && !domain) return null;
  try { return new URL(explicit ? text : (local ? "http://" : "https://") + text); } catch { return null; }
};
SP.hostOf = url => { try { return new URL(url).host; } catch { return ""; } };
SP.bareHost = url => { try { return new URL(url).host.replace(/^www\./, ""); } catch { return ""; } };

// "Figma: The collaborative canvas…" -> "Figma"; "(5) Pinterest" -> "Pinterest"; else the domain name
SP.siteName = (title, host) => {
  const label = host.split(".").slice(-2, -1)[0] || host;
  const squash = s => s.toLowerCase().replace(/[^\p{L}\d]/gu, "");
  const parts = (title || "").replace(/^\(\d+\)\s*/, "").split(/\s[-|–—·•/]\s|:\s/).map(s => s.trim()).filter(Boolean);
  const named = parts.find(p => squash(p).includes(squash(label)) && p.length <= 28);
  if (named) return named;
  if (parts[0] && parts[0].length <= 18) return parts[0];
  return label.charAt(0).toUpperCase() + label.slice(1);
};

SP.icon = (src, name, className = "icon") => {
  const box = document.createElement("span");
  box.className = className;
  box.setAttribute("aria-hidden", "true");
  const letter = () => { box.textContent = (name || "?").charAt(0); };
  if (src) {
    const img = document.createElement("img");
    img.alt = ""; img.decoding = "async";
    img.onerror = () => { img.remove(); letter(); };
    img.src = src;
    box.append(img);
  } else letter();
  return box;
};

// ---- drawing: h`<b>${text}</b>` escapes every value that is not itself h`…`. The page's CSP refuses style attributes,
// so data-css="--v:12%" is applied by put(), which also leaves an unchanged panel (and the focus inside it) alone.
class Html { constructor(text) { this.text = text; } toString() { return this.text; } }
const escaped = value => value instanceof Html ? value.text : Array.isArray(value) ? value.map(escaped).join("")
  : value === null || value === undefined || value === false ? "" : String(value).replace(/[&<>"']/g, c => "&#" + c.charCodeAt(0) + ";");
const h = SP.h = (parts, ...values) => new Html(parts.map((part, i) => part + (i < values.length ? escaped(values[i]) : "")).join(""));
const drawn = new WeakMap();
const nameOf = el => el.id ? "#" + CSS.escape(el.id) : el.tagName + Object.entries(el.dataset).filter(([k]) => k !== "css").map(([k, v]) =>
  `[data-${k.replace(/[A-Z]/g, c => "-" + c.toLowerCase())}="${CSS.escape(v)}"]`).join("");
let pressing = false;
addEventListener("pointerdown", () => { pressing = true; }, true);
addEventListener("click", () => { pressing = false; }, true);
for (const end of ["pointerup", "pointercancel", "blur"]) addEventListener(end, () => setTimeout(() => { pressing = false; }), true);
SP.put = (box, html, force) => {
  const text = String(html), focus = box.contains(document.activeElement) ? document.activeElement : null;
  if (drawn.get(box) === text || !force && (pressing || focus?.matches("textarea") ||
    focus?.matches("input:not([type=checkbox], [type=range], [type=radio])") && focus.value)) return;
  drawn.set(box, text);
  const name = focus && nameOf(focus);
  box.innerHTML = text;
  for (const el of box.querySelectorAll("[data-css]")) {
    for (const rule of el.dataset.css.split(";")) { const at = rule.indexOf(":"); el.style.setProperty(rule.slice(0, at), rule.slice(at + 1)); }
  }
  if (name) box.querySelector(name)?.focus({ preventScroll: true });
};
// a picture that cannot be loaded gives way to the first letter
document.addEventListener("error", event => {
  const img = event.target;
  if (img.tagName === "IMG" && img.dataset.or !== undefined) img.replaceWith(img.dataset.or);
}, true);
SP.fav = (icon, name, size) => {
  const letter = [...(name || "?")][0].toUpperCase();
  return h`<span class="fav" aria-hidden="true" data-css="--z:${size ?? 20}px">${icon ? h`<img alt="" src="${icon}" data-or="${letter}">` : letter}</span>`;
};

const shapes = {
  play: "M7 4.5v15l12-7.5z", pause: "M8 5v14M16 5v14", next: "M6 5v14l10-7zM19 5v14", previous: "M18 5v14L8 12zM5 5v14", close: "M6 6l12 12M18 6 6 18",
  moon: "M20 14.5A8.5 8.5 0 0 1 9.5 4 8.5 8.5 0 1 0 20 14.5z", sound: "M4 9.5v5h4l5 4v-13l-5 4zM17 9a4 4 0 0 1 0 6", mute: "M4 9.5v5h4l5 4v-13l-5 4zM17 10l4 4M21 10l-4 4",
  wifi: "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M12 17.5v.1", bt: "M7 8l10 8-5 4V4l5 4-10 8", bell: "M6 17V11a6 6 0 0 1 12 0v6zM10.5 20h3",
  cup: "M5 9h11v6a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4zM16 10h2a2 2 0 0 1 0 5h-2", mic: "M12 4a2.5 2.5 0 0 1 2.5 2.5V11a2.5 2.5 0 0 1-5 0V6.5A2.5 2.5 0 0 1 12 4zM6 11a6 6 0 0 0 12 0M12 17v3",
  sun: "M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM12 3v1.5M12 19.5V21M3 12h1.5M19.5 12H21", open: "M8 5l7 7-7 7", back: "M16 5l-7 7 7 7", up: "M5 15l7-7 7 7", down: "M5 9l7 7 7-7",
  note: "M9 18V6l10-2v12M9 18a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0zM19 16a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0z", folder: "M4 7h6l2 2h8v9H4z",
};
const ic = SP.ic = name => h`<svg class="i" viewBox="0 0 24 24" aria-hidden="true"><path d="${shapes[name]}"/></svg>`;
// ib("close", "Close tab", h`data-do="close" data-value="3"`)
SP.ib = (shape, label, attributes, more) => h`<button type="button" class="ic ${more}" aria-label="${label}" title="${label}" ${attributes}>${ic(shape)}</button>`;
// something that cannot be taken back asks first: one more press on the same button, within five seconds
SP.asked = { key: "", until: 0 };
SP.sure = (label, question, action, value) => {
  const now = SP.asked.key === action + " " + value && SP.asked.until > Date.now();
  return h`<button type="button" class="bt ${now && "sure"}" data-do="${action}" data-value="${value}" data-sure>${now ? question : label}</button>`;
};

// ---- charts: the pointer asks SP.labels[chart](index) for its words
SP.labels = {};
SP.line = (name, values, low, high, label) => {
  SP.labels[name] = Object.assign(label, { count: values.length });
  if (values.length < 2) return h`<div class="ch"></div>`;
  const points = values.map((v, i) => (i / (values.length - 1) * 100).toFixed(1) + " " + (40 - Math.max(0, Math.min(1, (v - low) / (high - low || 1))) * 38).toFixed(1)).join("L");
  return h`<div class="ch" data-line="${name}"><svg viewBox="0 0 100 40" preserveAspectRatio="none" aria-hidden="true"><path class="ar" d="M0 40L${points}L100 40z"/><path class="ln" d="M${points}"/></svg></div>`;
};
SP.bars = (name, values, height, label, later) => {
  const most = Math.max(...values) || 1;
  SP.labels[name] = label;
  return h`<div class="bars" data-css="--h:${height}px">${values.map((v, i) => h`<span data-bar="${name},${i}"><i class="${later?.(i) && "later"}" data-css="--v:${(v / most * 100).toFixed(1)}%"></i></span>`)}</div>`;
};
SP.share = (list, wide) => {   // [[name, n, words]] -> rows with a bar each
  const most = Math.max(...list.map(row => row[1]), 0) || 1;
  return list.map(([name, n, words]) => h`<div class="hb" data-css="--n:${wide ?? 86}px"><span class="tx">${name}</span><span><i data-css="--v:${(n / most * 100).toFixed(1)}%"></i></span><span class="so">${words}</span></div>`);
};
SP.facts = list => list.map(([name, value]) => h`<div class="row t"><span class="tx so">${name}</span><span>${value}</span></div>`);

// ---- words for numbers
const number = new Intl.NumberFormat(), small = new Intl.NumberFormat(undefined, { maximumFractionDigits: 1 });
SP.num = n => number.format(Math.round(n));
SP.size = bytes => { let n = bytes / 1048576, unit = "MB"; if (n >= 1000) { n /= 1024; unit = "GB"; } return (n >= 10 && unit === "MB" ? number.format(Math.round(n)) : small.format(n)) + " " + unit; };
SP.span = minutes => { const m = Math.round(minutes); return m > 59 ? Math.floor(m / 60) + " h " + String(m % 60).padStart(2, "0") : m + " min"; };
SP.clock = seconds => { const s = Math.max(0, Math.floor(seconds)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); };
SP.ago = at => {
  const m = (Date.now() - at) / 60000;
  if (!at) return "Not yet";
  return m < 1.5 ? "Just now" : m < 60 ? Math.round(m) + " min ago" : m < 1440 ? Math.round(m / 60) + " h ago" : m < 2880 ? "Yesterday" : Math.round(m / 1440) + " days ago";
};
SP.day = (key, options) => new Date(key + "T12:00").toLocaleDateString(undefined, options);
