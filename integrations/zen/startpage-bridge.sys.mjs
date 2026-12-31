import { AboutNewTab } from "resource:///modules/AboutNewTab.sys.mjs";
import { WebChannel } from "resource://gre/modules/WebChannel.sys.mjs";
import { SearchService } from "moz-src:///toolkit/components/search/SearchService.sys.mjs";
import { SearchSuggestionController } from "moz-src:///toolkit/components/search/SearchSuggestionController.sys.mjs";
import { PlacesUtils } from "resource://gre/modules/PlacesUtils.sys.mjs";
import * as Desk from "./startpage-desk.sys.mjs";
import * as Browser from "./startpage-browser.sys.mjs";

const chrome = PathUtils.join(PathUtils.profileDir, "chrome");
const source = PathUtils.join(chrome, "sine-mods", "chameleon-live-palette");
export const startPageURL = PathUtils.toFileURI(PathUtils.join(chrome, "startpage.html"));

export const startPageURLs = [...new Set([startPageURL, startPageURL.replaceAll("(", "%28").replaceAll(")", "%29")])];
export const startPageSelectors = [...new Set([
  ...startPageURLs.map(url => `url("${url}")`),
  ...startPageURLs.map(url => `url-prefix("${url}")`),
])];

const modePref = "chameleon.startpage.enabled";
const newTabPref = "zen.urlbar.replace-newtab";
const homePref = "browser.startup.homepage";

export function startPageEnabled() {
  return Services.prefs.getBoolPref(modePref, true);
}

function applyStartPageMode() {
  const { prefs } = Services;
  if (startPageEnabled()) {
    prefs.setBoolPref(newTabPref, false);
    prefs.setStringPref(homePref, startPageURL);
    AboutNewTab.newTabURL = startPageURL;
  } else {
    if (!prefs.getBoolPref(newTabPref, true)) prefs.clearUserPref(newTabPref);
    if (startPageURLs.includes(prefs.getStringPref(homePref, ""))) prefs.clearUserPref(homePref);
    if (startPageURLs.includes(AboutNewTab.newTabURL)) AboutNewTab.resetNewTabURL();
  }
}

export function toggleStartPage() {
  Services.prefs.setBoolPref(modePref, !startPageEnabled());
  applyStartPageMode();
}

export async function installStartPage() {
  // Gecko resolves file symlinks before choosing a principal. Keep the page and
  // its assets together in the profile so wallpaper loads stay same-directory.
  const files = [
    ["startpage.html", "startpage.html"],
    ["startpage.css", "startpage.css"],
    ["startpage.js", "startpage.js"],
    ["startpage-core.js", "startpage-core.js"],
    ["startpage-search.js", "startpage-search.js"],
    ["startpage-widgets.js", "startpage-widgets.js"],
    ["startpage-panels.js", "startpage-panels.js"],
    ["startpage-stats.js", "startpage-stats.js"],
    ["matugen-colors.css", "startpage-palette.css"],
  ];
  await IOUtils.copy(PathUtils.join(source, "InstrumentSans.woff2"), PathUtils.join(chrome, "startpage-font.woff2"))
    .catch(error => console.warn("Chameleon start page font:", error));
  await Promise.all(files.map(async ([from, to]) => {
    const target = PathUtils.join(chrome, to);
    const contents = await IOUtils.readUTF8(PathUtils.join(source, from));
    await IOUtils.writeUTF8(target, contents, { tmpPath: target + ".next" });
  }));
  applyStartPageMode();
  void Browser.startRecording().catch(error => console.warn("Chameleon start page statistics:", error));
  const channel = new WebChannel("chameleon-startpage", Services.io.newURI(startPageURL));
  channel._originCheckCallback = principal => startPageURLs.includes(principal.URI?.spec);
  channel.listen((_id, message, { browser, browsingContext, principal }) => {
    if (browsingContext !== browsingContext.top || !browser || !message || typeof message !== "object") return;
    const reply = data => channel.send(data, { browsingContext, principal });
    const type = message.type ?? "search";
    const fail = what => error => console.warn(`Chameleon start page ${what}:`, error);
    if (type === "top") {
      void topSites().then(sites => reply({ type: "top", sites })).catch(fail("top sites"));
      return;
    }
    // the tab's chrome window: browser.ownerGlobal is empty for WebChannel senders on this Gecko, so fall back
    const win = [browser.ownerGlobal, browsingContext.topChromeWindow, Services.wm.getMostRecentWindow("navigator:browser")]
      .find(w => w?.gBrowser);
    // ---- the browser itself (startpage-browser.sys.mjs)
    if (type === "overview") {
      const known = new Set(Array.isArray(message.icons) ? message.icons : []);   // the page keeps the icons it was sent
      void Browser.overview(win, url => iconFor(url, originOf(url))).then(state => {
        for (const tab of state.tabs) { const { host } = new URL(tab.url); if (known.has(host)) delete tab.icon; else if (tab.icon) known.add(host); }
        reply({ type: "overview", state: { ...state, user: Services.dirsvc.get("Home", Ci.nsIFile).leafName } });
      }).catch(fail("overview"));
      return;
    }
    if (type === "act" && typeof message.name === "string") {
      void Browser.act(win, message.name, String(message.value ?? "")).catch(fail("tab or download")).then(() => reply({ type: "acted" }));
      return;
    }
    if (type === "statistics" && ["Today", "Week", "Month"].includes(message.period)) {
      void Browser.statistics(message.period, iconFor).then(state => reply({ type: "statistics", state })).catch(error => {
        fail("statistics")(error);
        reply({ type: "statistics", state: null });
      });
      return;
    }
    if (type === "site" && typeof message.site === "string") {
      void Browser.site(message.site, iconFor).then(state => reply({ type: "site", state })).catch(fail("site"));
      return;
    }
    if (type === "clearSite" && typeof message.site === "string") {
      void Browser.clearSite(message.site).then(() => reply({ type: "cleared", site: message.site })).catch(fail("clearing a site"));
      return;
    }
    if (type === "about") {
      void Browser.about(win).then(state => reply({ type: "about", state })).catch(fail("browser numbers"));
      return;
    }
    // ---- the computer, from the running shell (modules/ZenDesk.qml)
    if (type === "desk") {
      void Desk.shell(source, message).then(state => reply({ type: "desk", state })).catch(error => { fail("shell")(error); reply({ type: "desk", state: null }); });
      return;
    }
    if (type === "deskAct" && typeof message.name === "string") {
      void Desk.shellAct(source, message.name, String(message.value ?? "")).then(error => reply({ type: "deskActed", name: message.name, error })).catch(fail("shell"));
      return;
    }
    if (type === "player") {
      void Desk.player().then(state => reply({ type: "player", state })).catch(fail("player"));
      return;
    }
    if (type === "playerCommand" && typeof message.command === "string") {
      void Desk.playerCommand(message.command).then(() => Desk.player()).then(state => reply({ type: "player", state })).catch(fail("player"));
      return;
    }
    if (type === "essentials") {
      void Desk.essentials(win, url => iconFor(url, originOf(url))).then(list => reply({ type: "essentials", list })).catch(fail("essentials"));
      return;
    }
    if (type === "focusEssential" && typeof message.url === "string") {
      if (!Desk.focusEssential(win, message.url, message.index)) reply({ type: "navigate", url: message.url });
      return;
    }
    if (type === "aiUsage") {
      void Promise.all([Desk.aiUsage(source), webAIVisits(7)])
        .then(([usage, web]) => reply({ type: "aiUsage", usage, web })).catch(fail("ai usage"));
      return;
    }
    if (type === "pickBackground") {
      void Desk.pickBackground(win).then(url => reply({ type: "background", url })).catch(fail("background"));
      return;
    }
    if (type === "icons" && Array.isArray(message.urls)) {
      const urls = message.urls.filter(url => typeof url === "string" && /^https?:\/\//.test(url) && url.length <= 2048).slice(0, 48);
      void Promise.all(urls.map(async url => [url, await iconFor(url, originOf(url))]))
        .then(pairs => reply({ type: "icons", icons: Object.fromEntries(pairs.filter(([, icon]) => icon)) })).catch(fail("icons"));
      return;
    }
    if (typeof message.query !== "string" || message.query.length > 2048) return;
    const query = message.query.trim();
    if (type === "suggest") {
      void suggest(browser, principal, query, Number(message.seq) || 0, reply).catch(fail("suggestions"));
    } else if (type === "search" && query) {
      void search(browser, principal, query).catch(fail("search"));
    }
  });
}

// ---- most visited sites (Places origins, by frecency) and suggestions --------------------------------------------

const originOf = url => { try { return new URL(url).origin + "/"; } catch { return ""; } };
const iconCache = new Map();   // page url -> data: URI ("" = none)

const dataURI = Desk.dataURI;

async function iconFor(...urls) {
  if (iconCache.size > 600) iconCache.clear();
  for (const url of urls.filter(Boolean)) {
    if (iconCache.has(url)) { if (iconCache.get(url)) return iconCache.get(url); continue; }
    let icon = "";
    try {
      const favicon = await PlacesUtils.favicons.getFaviconForPage(Services.io.newURI(url), 64);
      icon = favicon ? dataURI(favicon.rawData, favicon.mimeType) : "";
    } catch {}
    iconCache.set(url, icon);
    if (icon) return icon;
  }
  return "";
}

async function topSites(limit = 12) {
  const db = await PlacesUtils.promiseDBConnection();
  const rows = await db.executeCached(`
    SELECT o.prefix || o.host AS origin, o.host AS host,
      (SELECT SUM(p.visit_count) FROM moz_places p WHERE p.origin_id = o.id) AS visits,
      (SELECT p.title FROM moz_places p WHERE p.origin_id = o.id AND p.title NOT NULL AND p.title <> ''
         ORDER BY (p.url IN (o.prefix || o.host || '/', o.prefix || o.host)) DESC, p.frecency DESC LIMIT 1) AS title,
      (SELECT p.url FROM moz_places p WHERE p.origin_id = o.id ORDER BY p.frecency DESC LIMIT 1) AS top
    FROM moz_origins o
    WHERE o.prefix IN ('https://', 'http://') AND o.frecency > 0
    ORDER BY o.frecency DESC LIMIT :max`, { max: limit * 2 });
  const seen = new Set();
  const sites = [];
  for (const row of rows) {
    const host = row.getResultByName("host");
    const key = host.replace(/^www\./, "");
    if (seen.has(key) || !row.getResultByName("visits")) continue;
    seen.add(key);
    const origin = row.getResultByName("origin");
    sites.push({
      url: origin + "/",
      host: key,
      title: row.getResultByName("title") || "",
      visits: row.getResultByName("visits") || 0,
      icon: await iconFor(origin + "/", row.getResultByName("top")),
    });
    if (sites.length >= limit) break;
  }
  return sites;
}

async function placesMatching(query, limit = 6) {
  const words = query.toLowerCase().split(/\s+/).filter(Boolean).slice(0, 4);
  if (!words.length) return [];
  const params = {};
  const where = words.map((word, i) => {
    params["w" + i] = "%" + word.replace(/[\/%_]/g, "/$&") + "%";
    return `(h.url LIKE :w${i} ESCAPE '/' OR h.title LIKE :w${i} ESCAPE '/')`;
  }).join(" AND ");
  const db = await PlacesUtils.promiseDBConnection();
  const rows = await db.executeCached(`
    SELECT h.url, h.title, h.frecency, EXISTS(SELECT 1 FROM moz_bookmarks b WHERE b.fk = h.id) AS bookmarked
    FROM moz_places h
    WHERE h.hidden = 0 AND h.frecency > 0 AND (h.url LIKE 'https://%' OR h.url LIKE 'http://%') AND ${where}
    ORDER BY h.frecency DESC LIMIT 40`, params);
  const first = words[0];
  const scored = rows.map(row => {
    const url = row.getResultByName("url");
    let host = "";
    try { host = new URL(url).host.replace(/^www\./, ""); } catch {}
    const path = url.replace(/^https?:\/\/(www\.)?/, "");
    const boost = host.startsWith(first) ? 4 : path.startsWith(first) ? 3 : 1;   // typed the site itself
    return { url, host, title: row.getResultByName("title") || "", bookmarked: !!row.getResultByName("bookmarked"),
      score: Math.log1p(Math.max(1, row.getResultByName("frecency"))) * boost };
  }).sort((a, b) => b.score - a.score);
  const out = [];
  const seen = new Set();
  for (const item of scored) {
    const key = item.url.replace(/[#?].*$/, "").replace(/\/$/, "");
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(item);
    if (out.length >= limit) break;
  }
  await Promise.all(out.map(async item => { item.icon = await iconFor(item.url); delete item.score; }));
  return out;
}

// visits to AI chat sites per local day (history only knows visits, not time spent)
const aiHosts = ["claude.ai", "chatgpt.com", "chat.openai.com", "gemini.google.com", "aistudio.google.com", "perplexity.ai",
  "www.perplexity.ai", "chat.deepseek.com", "grok.com", "copilot.microsoft.com", "chat.mistral.ai", "huggingface.co"];
async function webAIVisits(days) {
  const db = await PlacesUtils.promiseDBConnection();
  const since = (Date.now() - days * 86400000) * 1000;
  const rows = await db.executeCached(`
    SELECT date(v.visit_date / 1000000, 'unixepoch', 'localtime') AS day, COUNT(*) AS visits
    FROM moz_historyvisits v JOIN moz_places h ON h.id = v.place_id JOIN moz_origins o ON o.id = h.origin_id
    WHERE v.visit_date >= :since AND o.host IN (${aiHosts.map((_, i) => ":h" + i).join(",")})
    GROUP BY day`, Object.fromEntries([["since", since], ...aiHosts.map((h, i) => ["h" + i, h])]));
  return Object.fromEntries(rows.map(r => [r.getResultByName("day"), r.getResultByName("visits")]));
}

const controllers = new WeakMap();   // browser -> SearchSuggestionController (one in flight per tab)

async function suggest(browser, principal, query, seq, reply) {
  controllers.get(browser)?.stop();
  if (!query) { reply({ type: "suggest", seq, query, part: "places", places: [] }); return; }
  const isPrivate = !!principal.originAttributes.privateBrowsingId;
  const places = placesMatching(query).then(list => reply({ type: "suggest", seq, query, part: "places", places: list }));
  const remoteOn = Services.prefs.getBoolPref("browser.search.suggest.enabled", true) &&
    (!isPrivate || Services.prefs.getBoolPref("browser.search.suggest.enabled.private", false));
  const engine = await (isPrivate ? SearchService.getDefaultPrivate() : SearchService.getDefault());
  const controller = new SearchSuggestionController();
  controllers.set(browser, controller);
  const phrases = controller.fetch({
    searchString: query, inPrivateBrowsing: isPrivate, engine,
    maxLocalResults: 3, maxRemoteResults: remoteOn ? 6 : 0,
  }).then(result => {
    if (!result) return;
    const list = [...(result.local ?? []), ...(result.remote ?? [])].map(entry => entry.value)
      .filter((value, i, all) => value && value.toLowerCase() !== query.toLowerCase() && all.indexOf(value) === i).slice(0, 6);
    reply({ type: "suggest", seq, query, part: "phrases", phrases: list, engine: engine?.name ?? "" });
  });
  await Promise.all([places, phrases]);
}

async function search(browser, principal, query) {
  const engine = await (principal.originAttributes.privateBrowsingId
    ? SearchService.getDefaultPrivate() : SearchService.getDefault());
  const submission = engine?.getSubmission(query);
  if (!submission || !["http", "https"].includes(submission.uri.scheme) ||
      !startPageURLs.includes(browser.currentURI.spec)) return;

  browser.loadURI(submission.uri, {
    triggeringPrincipal: principal,
    postData: submission.postData,
  });
}
