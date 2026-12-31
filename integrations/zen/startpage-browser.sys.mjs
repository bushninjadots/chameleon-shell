// What the browser knows about itself, for the start page (startpage-bridge.sys.mjs calls these):
//   overview(win, icon)   tabs with their memory, downloads, closed tabs, pages per hour; act(win, name, value) works on them
//   statistics(period, icon)   time, pages, trackers and storage per site for "Today" | "Week" | "Month"; site(host) one site
// Sources: Places (history, and the time a page was looked at), the tracking protection database, the site data manager,
// process information. Everything stays in the profile. startRecording() keeps the two things Firefox does not: trackers
// per site and tabs opened or closed per day (chameleon-stats.json, 35 days; a site that leaves the history leaves it too).
// Sites are grouped by their domain: www.youtube.com and music.youtube.com are both youtube.com.
import { setInterval, setTimeout } from "resource://gre/modules/Timer.sys.mjs";
import { PlacesUtils } from "resource://gre/modules/PlacesUtils.sys.mjs";
import { AT_VISITS, dayKey, daysBack, domainOf, spanOf } from "./startpage-history.mjs";

// imported lazily and defensively: a failed import must cost one number, not the whole start page
function lazy(name, ...urls) {
  let found;
  return () => {
    for (const url of found === undefined ? urls : []) { try { found = ChromeUtils.importESModule(url)[name]; break; } catch {} }
    return found ??= null;
  };
}
const SessionStore = lazy("SessionStore", "moz-src:///browser/components/sessionstore/SessionStore.sys.mjs",
  "resource:///modules/sessionstore/SessionStore.sys.mjs");
const Downloads = lazy("Downloads", "resource://gre/modules/Downloads.sys.mjs");
const SiteData = lazy("SiteDataManager", "resource:///modules/SiteDataManager.sys.mjs", "moz-src:///browser/modules/SiteDataManager.sys.mjs");
const Search = lazy("SearchService", "moz-src:///toolkit/components/search/SearchService.sys.mjs");
const Addons = lazy("AddonManager", "resource://gre/modules/AddonManager.sys.mjs");
const blockedType = lazy("identifyType", "moz-src:///toolkit/components/antitracking/TrackingDBService.sys.mjs",
  "resource://gre/modules/TrackingDBService.sys.mjs");
const warn = what => error => { console.warn(`Chameleon start page ${what}:`, error); return null; };

const baseOf = host => domainOf(host, name => Services.eTLD.getBaseDomainFromHost(name));
const baseOfURI = uri => { try { return /^https?$/.test(uri.scheme) ? baseOf(uri.host) : ""; } catch { return ""; } };
async function rows(sql, params, names) {
  const db = await PlacesUtils.promiseDBConnection();
  return (await db.executeCached(sql, params)).map(row => Object.fromEntries(names.map(n => [n, row.getResultByName(n)])));
}
const hostsIn = (sql, from, to) => rows(sql, { from, to }, ["host", "n"]);
function perSite(list) {
  const out = {};
  for (const { host, n } of list) { const site = baseOf(host); if (site) out[site] = (out[site] ?? 0) + n; }
  return out;
}
// one answer for everyone who asks within `ms`
const kept = new Map();
function keep(key, ms, make) {
  const now = Date.now(), old = kept.get(key);
  if (old && now - old.at < ms) return old.value;
  const value = Promise.resolve().then(make);
  kept.set(key, { at: now, value });
  value.catch(() => kept.delete(key));
  return value;
}
const forget = (...keys) => { for (const key of kept.keys()) if (keys.some(k => key.startsWith(k))) kept.delete(key); };

// ---- tabs, downloads, closed tabs ---------------------------------------------------------------------------------
const ids = new WeakMap(), byId = new Map();
let nextId = 1;
function idOf(tab) {
  if (!ids.has(tab)) { ids.set(tab, nextId); byId.set(nextId++, new WeakRef(tab)); }
  return ids.get(tab);
}
const tabById = (win, id) => {
  const tab = byId.get(Number(id))?.deref();
  return tab?.isConnected && tab.ownerDocument === win.document ? tab : null;
};
// every workspace's tabs, not only those of the workspace on screen
const tabsOf = win => [...new Set(win?.gZenWorkspaces?.allStoredTabs ?? win?.gBrowser?.tabs ?? [])]
  .filter(tab => tab?.linkedBrowser && !tab.closing && !tab.hasAttribute("zen-empty-tab"));
const asleep = tab => tab.hasAttribute("pending") || !tab.linkedPanel;

// a process can hold several tabs, and a tab's frames can be in several processes: each process is shared out evenly
async function memory(tabs) {
  const info = await ChromeUtils.requestProcInfo();
  const size = new Map(info.children.map(child => [child.pid, child.memory]));
  const users = new Map();
  for (const tab of tabs) {
    if (asleep(tab)) continue;
    const pids = new Set((tab.linkedBrowser.browsingContext?.getAllBrowsingContextsInSubtree() ?? [])
      .map(context => context.currentWindowGlobal?.osPid));
    for (const pid of pids) if (size.has(pid)) users.set(pid, [...(users.get(pid) ?? []), tab]);
  }
  const perTab = new Map();
  for (const [pid, list] of users) for (const tab of list) perTab.set(tab, (perTab.get(tab) ?? 0) + size.get(pid) / list.length);
  const extensions = info.children.filter(c => c.type === "extension").reduce((sum, c) => sum + c.memory, 0);
  return { perTab, extensions, total: info.memory + info.children.reduce((sum, c) => sum + c.memory, 0) };
}

const downloadIds = new WeakMap();
async function downloads() {
  const list = await (await Downloads()?.getList(Downloads().ALL))?.getAll() ?? [];
  return list.map((d, i) => {
    if (!downloadIds.has(d)) downloadIds.set(d, `${+d.startTime}-${i}`);
    return { d, id: downloadIds.get(d), when: +(d.endTime ?? d.startTime) || 0 };
  }).sort((a, b) => (b.d.stopped ? 0 : 1) - (a.d.stopped ? 0 : 1) || b.when - a.when);
}
const downloadRow = ({ d, id, when }) => ({
  id, when, name: PathUtils.filename(d.target?.path || "") || "Download", got: d.currentBytes || 0,
  size: (d.succeeded ? d.target?.size : 0) || d.totalBytes || d.currentBytes || 0, speed: d.stopped ? 0 : d.speed || 0,
  resumes: d.tryToKeepPartialData && d.hasPartialData,
  state: d.succeeded ? "done" : !d.stopped ? "running" : d.canceled && d.hasPartialData ? "paused" : d.canceled ? "stopped" : d.error ? "failed" : "paused",
});

function closedTabs(win) {
  try {
    return SessionStore().getClosedTabData(win).map(tab => {
      const entry = tab.state?.entries?.[(tab.state.index || tab.state.entries.length) - 1];
      return { id: tab.closedId, title: tab.title || entry?.title || "", url: entry?.url || "" };
    }).filter(tab => /^https?:/.test(tab.url)).slice(0, 6);
  } catch (error) { warn("closed tabs")(error); return []; }
}

export async function overview(win, iconFor) {
  const tabs = tabsOf(win).filter(tab => tab !== win.gBrowser.selectedTab || /^https?:/.test(tab.linkedBrowser.currentURI?.spec ?? ""));
  const [mem, list, today] = await Promise.all([
    memory(tabs), downloads().catch(warn("downloads")), keep("today", 60000, todayByHour).catch(warn("today")),
  ]);
  const out = [];
  for (const tab of tabs) {
    const browser = tab.linkedBrowser;
    let url = browser.currentURI?.spec ?? "";
    if (asleep(tab) && !/^https?:/.test(url)) {   // a tab that has not been restored yet only has its saved address
      try { const s = JSON.parse(SessionStore().getTabState(tab)); url = s.entries?.[(s.index || s.entries.length) - 1]?.url ?? url; } catch {}
    }
    if (!/^https?:/.test(url)) continue;
    out.push({
      id: idOf(tab), url, title: tab.label || url, host: baseOf(new URL(url).hostname), asleep: asleep(tab), memory: Math.round(mem.perTab.get(tab) ?? 0),
      sound: tab.hasAttribute("soundplaying"), muted: tab.hasAttribute("muted"), essential: tab.hasAttribute("zen-essential"), pinned: tab.pinned,
      used: tab.lastAccessed > 1e15 ? Date.now() : tab.lastAccessed || 0, icon: await iconFor(url),
    });
  }
  return { tabs: out, memory: mem.total, downloads: (list ?? []).slice(0, 8).map(downloadRow), closed: closedTabs(win), today };
}

export async function act(win, name, value) {
  if (!win?.gBrowser) return;
  const tab = tabById(win, value);
  switch (name) {
    case "select": if (tab) { if (win.gZenWorkspaces?.switchTabIfNeeded) await win.gZenWorkspaces.switchTabIfNeeded(tab); win.gBrowser.selectedTab = tab; } return;
    case "close": if (tab) win.gBrowser.removeTab(tab); return;
    case "mute": if (tab) tab.toggleMuteAudio(); return;
    case "sleep": await sleep(win, tab ? [tab] : []); return;
    case "sleepOld": {   // tabs with sound, and the one on screen, stay awake
      const before = Date.now() - 2 * 3600000;
      await sleep(win, tabsOf(win).filter(t => !asleep(t) && !t.selected && !t.hasAttribute("soundplaying") && t.lastAccessed < before));
      return;
    }
    case "undoClose": value = closedTabs(win).find(closed => closed.url === value)?.id; if (value === undefined) return;   // falls through
    case "reopen": SessionStore().undoCloseById(Number(value)); return;
    case "download": {
      const found = (await downloads()).find(d => d.id === value)?.d;
      if (!found) return;
      if (found.succeeded) await found.showContainingDirectory();
      else if (found.stopped) found.start().catch(() => {});   // its own error shows in the list
      else await found.cancel();
    }
  }
}
async function sleep(win, tabs) {
  const list = tabs.filter(tab => !asleep(tab) && !tab.selected);
  if (!list.length) return;
  if (win.gBrowser.explicitUnloadTabs) await win.gBrowser.explicitUnloadTabs(list);
  else for (const tab of list) win.gBrowser.discardBrowser(tab, true);
}

// ---- history ------------------------------------------------------------------------------------------------------
const visitsSQL = `SELECT o.host AS host, COUNT(*) AS n ${AT_VISITS} AND v.visit_date >= :from * 1000 AND v.visit_date < :to * 1000 GROUP BY o.host`;
const timeSQL = `SELECT o.host AS host, SUM(m.total_view_time) / 60000.0 AS n
  FROM moz_places_metadata m JOIN moz_places h ON h.id = m.place_id JOIN moz_origins o ON o.id = h.origin_id
  WHERE o.prefix IN ('https://', 'http://') AND m.created_at >= :from AND m.created_at < :to GROUP BY o.host`;
const add = map => Object.values(map).reduce((sum, n) => sum + n, 0);

async function todayByHour() {
  const midnight = daysBack(0), from = daysBack(28);
  const [counted, minutes, blocked] = await Promise.all([
    rows(`SELECT strftime('%H', v.visit_date / 1000000, 'unixepoch', 'localtime') AS hour, v.visit_date >= :midnight * 1000 AS now, COUNT(*) AS n
      ${AT_VISITS} AND v.visit_date >= :from * 1000 GROUP BY hour, now`, { from, midnight }, ["hour", "now", "n"]),
    hostsIn(timeSQL, midnight, Date.now() + 1000), trackers(midnight).catch(warn("trackers")),
  ]);
  const [first] = await rows("SELECT MIN(visit_date) / 1000 AS at FROM moz_historyvisits WHERE visit_date >= :from * 1000", { from }, ["at"]);
  const days = first?.at ? Math.max(0, Math.round((midnight - new Date(first.at).setHours(0, 0, 0, 0)) / 86400000)) : 0;
  const hours = Array(24).fill(0), usual = Array(24).fill(0);
  for (const row of counted) { if (row.now) hours[+row.hour] = row.n; else if (days) usual[+row.hour] = row.n / days; }
  return { hours, usual, pages: hours.reduce((a, b) => a + b, 0), minutes: minutes.reduce((sum, row) => sum + row.n, 0), blocked: blocked?.total ?? null };
}

// -> { days: { "2026-12-31": n }, kinds: { type id: n }, total }; Firefox counts in UTC days
async function trackers(from) {
  const db = Cc["@mozilla.org/tracking-db-service;1"].getService(Ci.nsITrackingDBService);
  const out = { days: {}, kinds: {}, total: 0 };
  for (const row of await db.getEventsByDateRange(from, Date.now())) {
    const day = row.getResultByName("timestamp"), n = row.getResultByName("count"), kind = row.getResultByName("type");
    if (day < dayKey(from)) continue;
    out.days[day] = (out.days[day] ?? 0) + n; out.kinds[kind] = (out.kinds[kind] ?? 0) + n; out.total += n;
  }
  return out;
}

async function searches(from, to) {
  const service = Search();
  if (!service) return [];
  const hosts = new Set();
  for (const engine of await service.getEngines()) { try { hosts.add(engine.getSubmission("x").uri.host); } catch {} }
  if (!hosts.size) return [];
  const list = [...hosts];
  const found = await rows(`SELECT h.url AS url, COUNT(*) AS n ${AT_VISITS} AND v.visit_date >= :from * 1000 AND v.visit_date < :to * 1000
      AND o.host IN (${list.map((_, i) => ":h" + i).join(",")}) GROUP BY h.id`,
    Object.fromEntries([["from", from], ["to", to], ...list.map((h, i) => ["h" + i, h])]), ["url", "n"]);
  const words = new Map();
  for (const { url, n } of found) {
    const text = service.parseSubmissionURL(url)?.terms?.trim();
    if (text) words.set(text.toLowerCase(), (words.get(text.toLowerCase()) ?? 0) + n);
  }
  return [...words].sort((a, b) => b[1] - a[1]);
}

const storage = () => keep("storage", 120000, async () => {
  const out = {};
  if (!SiteData()) return out;
  await SiteData().updateSites();
  for (const site of await SiteData().getSites()) {
    const name = baseOf(site.baseDomain);
    if (!name) continue;
    out[name] ??= { bytes: 0, cookies: 0 };
    out[name].bytes += site.usage || 0; out[name].cookies += site.cookies?.length || 0;
  }
  return out;
});
const firstSeen = () => keep("first", 300000, async () => {
  const out = {};
  for (const { host, n } of await rows(`SELECT o.host AS host, MIN(v.visit_date) / 1000 AS n ${AT_VISITS} GROUP BY o.host`, {}, ["host", "n"])) {
    const site = baseOf(host);
    if (site && !(out[site] <= n)) out[site] = n;
  }
  return out;
});

// the best known page of a site gives its name, address and icon
async function describe(sites, iconFor) {
  const out = {};
  await Promise.all(sites.map(async site => {
    const [page] = await rows(`SELECT o.prefix || o.host || '/' AS url, h.title AS title, h.url AS top, h.last_visit_date / 1000 AS last
      FROM moz_places h JOIN moz_origins o ON o.id = h.origin_id
      WHERE (o.host = :site OR substr(o.host, -length(:site) - 1) = '.' || :site) AND h.last_visit_date NOT NULL
      ORDER BY h.url IN (o.prefix || o.host || '/') DESC, h.frecency DESC LIMIT 1`, { site }, ["url", "title", "top", "last"]);
    out[site] = { url: page?.url || `https://${site}/`, title: page?.title || "", last: page?.last || 0, icon: await iconFor(page?.url, page?.top) };
  }));
  return out;
}

export const statistics = (period, iconFor) => keep("stats " + period, 45000, async () => {
  const span = spanOf(period), now = [span.from, span.to], before = [span.beforeFrom, span.beforeTo];
  const [pages, time, pagesOld, timeOld, seen, stored, blocked, blockedOld, asked, askedOld, ways, when, week, own, [count]] = await Promise.all([
    hostsIn(visitsSQL, ...now).then(perSite), hostsIn(timeSQL, ...now).then(perSite),
    hostsIn(visitsSQL, ...before).then(perSite), hostsIn(timeSQL, ...before).then(perSite),
    firstSeen(), storage().catch(warn("storage")), trackers(span.from).catch(warn("trackers")), trackers(span.beforeFrom).catch(warn("trackers")),
    searches(...now).catch(warn("searches")), searches(...before).catch(warn("searches")),
    rows(`SELECT v.visit_type AS kind, po.host AS came, COUNT(*) AS n ${AT_VISITS.replace("WHERE", `LEFT JOIN moz_historyvisits pv ON pv.id = v.from_visit
      LEFT JOIN moz_places ph ON ph.id = pv.place_id LEFT JOIN moz_origins po ON po.id = ph.origin_id WHERE`)}
      AND v.visit_date >= :from * 1000 GROUP BY kind, came`, { from: span.from }, ["kind", "came", "n"]),
    rows(`SELECT strftime('%w', m.created_at / 1000, 'unixepoch', 'localtime') AS day, strftime('%H', m.created_at / 1000, 'unixepoch', 'localtime') AS hour,
      SUM(m.total_view_time) / 60000.0 AS n FROM moz_places_metadata m WHERE m.created_at >= :from GROUP BY day, hour`, { from: daysBack(27) }, ["day", "hour", "n"]),
    trackers(daysBack(6)).catch(warn("trackers")), recorded(span.from),
    rows("SELECT (SELECT MIN(visit_date) / 1000 FROM moz_historyvisits) AS since, (SELECT COUNT(*) FROM moz_bookmarks WHERE type = 1) AS bookmarks", {}, ["since", "bookmarks"]),
  ]);
  const first = count?.since || Date.now();
  const compare = first <= span.beforeFrom + 86400000;   // no honest comparison with days from before the history began
  const old = blocked && blockedOld ? Object.entries(blockedOld.days).reduce((sum, [day, n]) => day >= dayKey(span.beforeFrom) && day <= dayKey(span.beforeTo) && day < dayKey(span.from) ? sum + n : sum, 0) : null;
  const newIn = (from, to) => Object.values(seen).filter(at => at >= from && at < to).length;
  const metrics = {
    Time: time, Pages: pages, Trackers: own.sites, Storage: Object.fromEntries(Object.entries(stored ?? {}).map(([site, v]) => [site, v.bytes])),
  };
  const top = map => Object.entries(map).filter(([, n]) => n > 0).sort((a, b) => b[1] - a[1]).slice(0, 14);
  const ranks = Object.fromEntries(Object.entries(metrics).map(([name, map]) => [name, top(map)]));
  const wayOf = { 1: "link", 2: "typed", 3: "bookmark" }, engines = new Set();
  for (const engine of await Search()?.getEngines().catch(() => []) ?? []) { try { engines.add(engine.getSubmission("x").uri.host); } catch {} }
  const reached = {};
  for (const { kind, came, n } of ways) {
    const way = kind === 1 && engines.has(came) ? "search" : wayOf[kind];
    if (way) reached[way] = (reached[way] ?? 0) + n;
  }
  const grid = Array(168).fill(0);
  const weeks = Math.max(1, Math.min(4, (Date.now() - first) / (7 * 86400000)));
  for (const { day, hour, n } of when) grid[((+day + 6) % 7) * 24 + +hour] = Math.min(60, n / weeks);   // Monday first
  return {
    period, compare, since: first, bookmarks: count?.bookmarks ?? 0, ranks, ways: reached, when: grid,
    names: await describe([...new Set(Object.values(ranks).flat().map(([site]) => site))], iconFor),
    totals: {
      time: [add(time), add(timeOld)], pages: [add(pages), add(pagesOld)], sites: [Object.keys(pages).length, Object.keys(pagesOld).length],
      searches: [(asked ?? []).reduce((sum, [, n]) => sum + n, 0), (askedOld ?? []).reduce((sum, [, n]) => sum + n, 0)],
      trackers: [blocked?.total ?? 0, old], fresh: [newIn(...now), newIn(...before)],
    },
    searches: (asked ?? []).slice(0, 12), week: { days: week?.days ?? {}, kinds: week?.kinds ?? {} }, trackersSince: own.since,
    keys: Array.from({ length: 7 }, (_, i) => dayKey(daysBack(6 - i))),
  };
});

const allowed = {
  camera: "Camera", microphone: "Microphone", geo: "Location", "desktop-notification": "Notifications", "autoplay-media": "Sound without asking",
  "persistent-storage": "Lasting storage", popup: "Pop-up windows", midi: "MIDI devices", screen: "Your screen", install: "Installing add-ons",
};
export async function site(name, iconFor) {
  const site = baseOf(name);
  if (!site) return null;
  const here = "(o.host = :site OR substr(o.host, -length(:site) - 1) = '.' || :site)";
  const [daily, top, stored, known, own] = await Promise.all([
    rows(`SELECT date(m.created_at / 1000, 'unixepoch', 'localtime') AS day, SUM(m.total_view_time) / 60000.0 AS n FROM moz_places_metadata m
      JOIN moz_places h ON h.id = m.place_id JOIN moz_origins o ON o.id = h.origin_id WHERE ${here} AND m.created_at >= :from GROUP BY day`,
    { site, from: daysBack(27) }, ["day", "n"]),
    rows(`SELECT h.url AS url, h.title AS title, h.visit_count AS n, h.last_visit_date / 1000 AS last FROM moz_places h JOIN moz_origins o ON o.id = h.origin_id
      WHERE ${here} AND h.hidden = 0 AND h.visit_count > 0 ORDER BY h.visit_count DESC, h.last_visit_date DESC LIMIT 5`, { site }, ["url", "title", "n", "last"]),
    storage().catch(() => null), describe([site], iconFor), recorded(0),
  ]);
  const [last] = await rows(`SELECT MAX(h.last_visit_date) / 1000 AS at FROM moz_places h JOIN moz_origins o ON o.id = h.origin_id WHERE ${here}`, { site }, ["at"]);
  const map = Object.fromEntries(daily.map(row => [row.day, row.n]));
  const may = new Set();
  for (const p of Services.perms.all) {
    try { if (p.capability === Services.perms.ALLOW_ACTION && allowed[p.type] && baseOf(p.principal.host) === site) may.add(allowed[p.type]); } catch {}
  }
  return {
    site, ...known[site], last: last?.at ?? 0, top, may: [...may], bytes: stored?.[site]?.bytes ?? 0, cookies: stored?.[site]?.cookies ?? 0,
    trackers: own.sites[site] ?? 0, days: Array.from({ length: 28 }, (_, i) => { const key = dayKey(daysBack(27 - i)); return [key, map[key] ?? 0]; }),
  };
}
export async function clearSite(name) {
  const site = baseOf(name);
  if (!site || !SiteData()) return;
  await SiteData().remove(site);
  forget("storage", "stats");
}

export async function about(win) {
  const tabs = tabsOf(win);
  const [mem, addons] = await Promise.all([memory(tabs), Addons()?.getAddonsByTypes(["extension"]).catch(() => []) ?? []]);
  const start = Services.startup.getStartupInfo(), day = store?.days?.[dayKey(Date.now())] ?? {};
  const oldest = tabs.filter(tab => !tab.selected && tab.lastAccessed > 0).reduce((a, tab) => Math.min(a, tab.lastAccessed), Date.now());
  return {
    memory: mem.total, history: samples, opened: day.opened ?? 0, closed: day.closed ?? 0, unused: Date.now() - oldest,
    start: start.firstPaint && start.process ? start.firstPaint - start.process : 0,
    addons: addons.filter(a => a.isActive && !a.isBuiltin && !a.isSystem).length, addonMemory: mem.extensions,
    version: Services.appinfo.version, name: Services.appinfo.name,
  };
}

// ---- what Firefox does not keep: trackers per site, tabs per day, memory over the hours ------------------------------
const file = PathUtils.join(PathUtils.profileDir, "chameleon-stats.json");
let store = null, saving = false;
const samples = [];   // [time, bytes], every 5 minutes for 12 hours
const today = () => (store.days[dayKey(Date.now())] ??= { opened: 0, closed: 0, sites: {} });
function save() {
  if (saving) return;
  saving = true;
  setTimeout(async () => {
    saving = false;
    const oldest = dayKey(daysBack(34));
    for (const day of Object.keys(store.days)) if (day < oldest) delete store.days[day];
    await IOUtils.writeJSON(file, store, { tmpPath: file + ".next" }).catch(warn("saving statistics"));
  }, 5000);
}
async function recorded(from) {
  const out = { sites: {}, since: store?.since ?? Date.now() };
  if (!store) return out;
  const known = await firstSeen(), first = dayKey(from);
  for (const [day, { sites }] of Object.entries(store.days)) {
    for (const [site, n] of Object.entries(sites ?? {})) {
      if (!known[site]) { if (day < dayKey(Date.now())) { delete sites[site]; save(); } continue; }   // gone from the history: gone here
      if (day >= first) out.sites[site] = (out.sites[site] ?? 0) + n;
    }
  }
  return out;
}

const counted = new WeakMap();   // browser -> { page, n, due }
function countTrackers(browser) {
  const type = blockedType();
  const page = browser.browsingContext?.currentWindowGlobal?.innerWindowId, site = baseOfURI(browser.currentURI);
  if (!type || !page || !site) return;
  let n = 0;
  try { for (const events of Object.values(JSON.parse(browser.getContentBlockingLog()))) if (type(events)) n++; } catch { return; }
  const last = counted.get(browser), before = last?.page === page ? last.n : 0;
  counted.set(browser, { page, n: Math.max(n, before) });
  if (n <= before) return;
  const { sites } = today();
  sites[site] = (sites[site] ?? 0) + n - before;
  save();
}
function follow(win) {
  if (!win.gBrowser || win.document.documentElement.hasAttribute("privatebrowsingmode")) return;
  const waiting = new WeakSet();
  win.gBrowser.addTabsProgressListener({
    onContentBlockingEvent(browser) {
      if (waiting.has(browser)) return;
      waiting.add(browser);
      setTimeout(() => { waiting.delete(browser); if (browser.isConnected) countTrackers(browser); }, 1500);
    },
  });
  win.gBrowser.tabContainer.addEventListener("TabOpen", () => { today().opened++; save(); });
  win.gBrowser.tabContainer.addEventListener("TabClose", event => { if (!event.detail?.adoptedBy) { today().closed++; save(); } });
}
export async function startRecording() {
  if (store) return;
  let read = null;
  try { read = await IOUtils.readJSON(file); } catch {}
  store = read?.days && typeof read.days === "object" ? read : { since: Date.now(), days: {} };
  for (const win of Services.wm.getEnumerator("navigator:browser")) follow(win);
  Services.obs.addObserver(win => follow(win), "browser-delayed-startup-finished");
  const sample = async () => {
    const info = await ChromeUtils.requestProcInfo().catch(() => null);
    if (!info) return;
    samples.push([Date.now(), info.memory + info.children.reduce((sum, c) => sum + c.memory, 0)]);
    if (samples.length > 144) samples.shift();
  };
  setTimeout(sample, 20000);
  setInterval(sample, 5 * 60000);
}
