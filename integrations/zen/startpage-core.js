"use strict";
// Shared helpers for the start page scripts (core -> search -> widgets -> startpage). Everything hangs off window.SP.
// Bridge: startpage-bridge.sys.mjs over the "chameleon-startpage" WebChannel; outside Zen nothing answers and every
// widget falls back to what it has cached.
const SP = window.SP = {};
SP.$ = selector => document.querySelector(selector);
SP.state = { topSites: [], essentials: [] };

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

SP.tile = ({ href, name, host, icon, index, share }) => {
  const link = document.createElement("a");
  link.className = "tile"; link.href = href; link.title = name + " — " + host;
  const text = document.createElement("span");
  text.className = "text";
  const strong = document.createElement("strong"); strong.textContent = name;
  const small = document.createElement("small"); small.textContent = host;
  text.append(strong, small);
  link.append(SP.icon(icon, name), text);
  if (index !== undefined) {
    const tag = document.createElement("span"); tag.className = "index"; tag.textContent = String(index + 1).padStart(2, "0");
    const bar = document.createElement("span"); bar.className = "usage"; bar.style.setProperty("--share", share + "%");
    link.append(tag, bar);
  }
  return link;
};

// whether a widget is on the board (hidden widgets skip their polling)
SP.shown = name => !document.querySelector(`[data-widget="${name}"]`)?.hidden && !document.hidden;
SP.fmtDuration = minutes => {
  const m = Math.round(minutes);
  return m < 60 ? m + "m" : Math.floor(m / 60) + "h " + String(m % 60).padStart(2, "0") + "m";
};
SP.fmtCount = n => n >= 1e9 ? (n / 1e9).toFixed(1) + "B" : n >= 1e6 ? (n / 1e6).toFixed(1) + "M" : n >= 1e3 ? Math.round(n / 1e3) + "k" : String(n);
