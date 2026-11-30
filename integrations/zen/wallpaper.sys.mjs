import { setInterval } from "resource://gre/modules/Timer.sys.mjs";
import { startPageSelectors } from "./startpage-bridge.sys.mjs";
import { autoTuning, clamp } from "./wallpaper-tune.mjs";
import { isStaticWallpaper, isStaticImageBytes, isAnimatedImage } from "./wallpaper-policy.mjs";

const prefs = Services.prefs;
const home = Services.dirsvc.get("Home", Ci.nsIFile).path;
const stateDir = PathUtils.join(home, ".local", "state", "chameleon");
const desktopFile = PathUtils.join(stateDir, "wallpaper");
const genFile = PathUtils.join(stateDir, "wallpaper.gen");
const metaFile = PathUtils.join(stateDir, "wallpaper.json");
const library = PathUtils.join(home, "Pictures", "Wallpapers");
const target = PathUtils.join(PathUtils.profileDir, "chrome", "current-wallpaper");
const targetChrome = PathUtils.join(PathUtils.profileDir, "chrome", "current-wallpaper-blur.jpg");
const modePref = "chameleon.wallpaper.mode";
const overridePref = "chameleon.wallpaper.override";
const dimPref = "chameleon.wallpaper.backdrop";
const blurPref = "chameleon.wallpaper.blur";
const chromePref = "chameleon.wallpaper.chrome";
const autoPref = "chameleon.wallpaper.auto";
const observedPrefs = [modePref, overridePref, dimPref, blurPref, chromePref, autoPref];
const newTabSelectors = [
  'url("about:newtab")', 'url("about:home")', 'url("about:privatebrowsing")',
  'url-prefix("about:newtab")', 'url-prefix("about:home")', 'url-prefix("about:privatebrowsing")',
];
const sheets = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);

const art = { key: "", url: "", file: "" };
const chromeArt = { key: "", url: "", file: "" };
let copySerial = 0;
let metrics = { luma: 0.5, busy: 0.2 };
let state = "idle";                 // idle | desktop | library | waiting | stale | error
let desktopPath = "";
let activeSheet;
let updates = Promise.resolve();
let queued = false;
let lastSignature = "";
let revision = 0;
const plates = new Set();
const listeners = new Set();

function intPref(name, fallback, min, max) {
  try { return Math.round(clamp(prefs.getIntPref(name, fallback), min, max)); }
  catch { return fallback; }
}
function boolPref(name, fallback) {
  try { return prefs.getBoolPref(name, fallback); }
  catch { return fallback; }
}
function stringPref(name, fallback) {
  try { return prefs.getStringPref(name, fallback); }
  catch { return fallback; }
}

export function mode() {
  if (prefs.prefHasUserValue(modePref)) return stringPref(modePref, "desktop");
  return selectedWallpaper() ? "library" : "desktop";
}
export function selectedWallpaper() { return stringPref(overridePref, ""); }
export function isAuto() { return boolPref(autoPref, true); }
export function dim() { return intPref(dimPref, 65, 0, 100); }
export function blur() { return intPref(blurPref, 6, 0, 24); }
export function chrome() { return intPref(chromePref, 78, 40, 100); }
export function status() { return state; }
export function effective() { return tuning(); }
export function previewURL() { return art.url; }
export function desktopPreview() { return desktopPath; }
export function subscribe(fn) {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

function tuning() {
  const auto = autoTuning(metrics.luma, metrics.busy);
  if (isAuto()) return auto;
  return { dim: dim(), blur: blur(), panel: auto.panel, chrome: chrome() };
}

export async function wallpapers() {
  const paths = await IOUtils.getChildren(library);
  const still = [];
  for (const path of paths) if (await isVerifiedStatic(path)) still.push(path);
  return still.sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
}

const verified = new Map();
async function isVerifiedStatic(path) {
  if (!isStaticWallpaper(path)) return false;
  let info;
  try { info = await IOUtils.stat(path); } catch { return false; }
  if (!info || !info.size) return false;
  const key = JSON.stringify([path, info.lastModified, info.size]);
  if (verified.has(key)) return verified.get(key);
  let ok = false;
  try {
    const animationCapable = /\.(?:png|webp|avif)$/i.test(path);
    const bytes = animationCapable ? await IOUtils.read(path) : await readHead(path);
    ok = isStaticImageBytes(bytes) && !isAnimatedImage(bytes);
  } catch {}
  verified.set(key, ok);
  return ok;
}

async function readHead(path) {
  try { return await IOUtils.read(path, { maxBytes: 65536 }); }
  catch { return await IOUtils.read(path); }
}

async function readMeta() {
  try {
    const meta = JSON.parse(await IOUtils.readUTF8(metaFile));
    if (meta && PathUtils.isAbsolute(meta.path) && isStaticWallpaper(meta.path)) return meta;
  } catch {}
  return null;
}

async function desktopInfo() {
  let path = "", generation = 0;
  try {
    const record = (await IOUtils.readUTF8(genFile)).trimEnd();
    const tab = record.indexOf("\t");
    if (tab > 0) { generation = Number(record.slice(0, tab)) || 0; path = record.slice(tab + 1); }
  } catch {}
  if (!path) {
    try { path = (await IOUtils.readUTF8(desktopFile)).trimEnd(); } catch {}
  }
  const meta = await readMeta();
  if (meta && path && meta.path === path && generation && Number(meta.updated) === generation) return meta;
  if (path && PathUtils.isAbsolute(path) && isStaticWallpaper(path))
    return { path, luma: 0.5, busy: 0.2, chrome: "", updated: generation };
  return null;
}

async function resolveSource() {
  const info = await desktopInfo();
  if (info) desktopPath = info.path;
  if (mode() === "library") {
    const path = selectedWallpaper();
    if (!path) { state = "waiting"; return null; }
    if (!isStaticWallpaper(path)) { state = "error"; return null; }
    return { path, luma: 0.5, busy: 0.2, chrome: "" };
  }
  if (info) return info;
  state = art.url ? "stale" : "waiting";
  return null;
}

function uniqueFile(base) {
  const dir = PathUtils.parent(base), name = PathUtils.filename(base);
  const dot = name.lastIndexOf(".");
  const next = dot > 0
    ? name.slice(0, dot) + "-" + (++copySerial) + name.slice(dot)
    : name + "-" + (++copySerial);
  return PathUtils.join(dir, next);
}
function fileURL(file) {
  return PathUtils.toFileURI(file) + "?v=" + Date.now() + "-" + (++copySerial);
}

async function stageArt(path, slot, generation, checkFrames = true) {
  const info = await IOUtils.stat(path);
  if (!info || !info.size) throw new Error("Wallpaper is empty");
  const key = JSON.stringify([path, info.lastModified, info.size, generation]);
  if (key === slot.key && slot.file) {
    try { await IOUtils.stat(slot.file); return { key, temp: "", reuse: true, file: slot.file }; }
    catch {}
  }

  const temp = PathUtils.join(PathUtils.profileDir, "chrome", ".wallpaper-stage-" + Date.now() + "-" + (++copySerial));
  await IOUtils.copy(path, temp);
  try {
    // Validate the exact bytes we are about to publish, not a separate read of the source.
    if (checkFrames) {
      const bytes = await IOUtils.read(temp);
      if (!isStaticImageBytes(bytes) || isAnimatedImage(bytes))
        throw new Error("Unsupported or animated wallpaper");
    }
  } catch (error) {
    try { await IOUtils.remove(temp); } catch {}
    throw error;
  }
  return { key, temp, reuse: false, file: "" };
}

async function materialize(staged, base, slot) {
  if (staged.reuse) return { file: staged.file, url: slot.url || fileURL(staged.file), reuse: true };
  const file = uniqueFile(base);
  await IOUtils.move(staged.temp, file);
  return { file, url: fileURL(file), reuse: false };
}

async function discardArt(staged) {
  if (!staged || !staged.temp) return;
  try { await IOUtils.remove(staged.temp); } catch {}
}

async function removeFile(file) {
  if (!file) return;
  try { await IOUtils.remove(file); } catch {}
}

function contentCSS() {
  if (!art.url) return "";
  const tune = tuning();
  const selectors = [...startPageSelectors, ...newTabSelectors].join(", ");
  return `@-moz-document ${selectors} {
    :root {
      --cham-wallpaper: url("${art.url}");
      --cham-wall-dim: ${tune.dim}%;
      --cham-wall-blur: ${tune.blur}px;
      --cham-panel-alpha: ${tune.panel}%;
    }
  }`;
}

function chromeCSS() {
  const source = chromeArt.url || art.url;
  const scrim = source ? tuning().chrome : 0;
  return `:root {
    --cham-wallpaper-chrome: ${source ? `url("${source}")` : "linear-gradient(transparent, transparent)"};
    --cham-chrome-scrim: ${scrim}%;
    --cham-chrome-alpha: ${source ? scrim : 86}%;
  }`;
}

function publishContent() {
  const css = contentCSS();
  if (!css) return;
  const next = Services.io.newURI("data:text/css," + encodeURIComponent(css));
  if (activeSheet?.equals(next)) return;
  sheets.loadAndRegisterSheet(next, sheets.USER_SHEET);
  if (activeSheet) sheets.unregisterSheet(activeSheet, sheets.USER_SHEET);
  activeSheet = next;
}

function updatePlate(style) {
  const css = chromeCSS();
  if (style.textContent !== css) style.textContent = css;
  style.disabled = !css;
}

function notify() {
  for (const style of plates) updatePlate(style);
  for (const fn of listeners) {
    try { fn(); } catch (error) { console.warn("Chameleon wallpaper listener:", error); }
  }
}

export async function refresh() {
  const rev = revision;
  const source = await resolveSource();
  let stagedSharp = null, stagedChrome = null, sharp = null, chrome = null;
  if (source) {
    try {
      stagedSharp = await stageArt(source.path, art, source.updated, true);
      if (source.chrome && isStaticWallpaper(source.chrome)) {
        try { stagedChrome = await stageArt(source.chrome, chromeArt, source.updated, false); }
        catch { stagedChrome = null; }
      }
      if (rev !== revision) {
        await discardArt(stagedSharp);
        await discardArt(stagedChrome);
        return state;
      }
      sharp = await materialize(stagedSharp, target, art);
      if (stagedChrome) {
        try { chrome = await materialize(stagedChrome, targetChrome, chromeArt); }
        catch { chrome = null; }
      }
      if (rev !== revision) {
        if (sharp && !sharp.reuse) await removeFile(sharp.file);
        if (chrome && !chrome.reuse) await removeFile(chrome.file);
        return state;
      }
      const oldArtFile = art.file, oldChromeFile = chromeArt.file;
      art.key = stagedSharp.key; art.file = sharp.file; art.url = sharp.url;
      if (chrome) {
        chromeArt.key = stagedChrome.key; chromeArt.file = chrome.file; chromeArt.url = chrome.url;
      } else {
        chromeArt.key = ""; chromeArt.file = ""; chromeArt.url = "";
      }
      if (oldArtFile && oldArtFile !== art.file) void removeFile(oldArtFile);
      if (oldChromeFile && oldChromeFile !== chromeArt.file) void removeFile(oldChromeFile);
      metrics = {
        luma: Number.isFinite(Number(source.luma)) ? clamp(Number(source.luma), 0, 1) : 0.5,
        busy: Number.isFinite(Number(source.busy)) ? clamp(Number(source.busy), 0, 1) : 0.2
      };
      state = mode() === "library" ? "library" : "desktop";
    } catch (error) {
      await discardArt(stagedSharp);
      await discardArt(stagedChrome);
      state = "error";
      console.warn("Chameleon wallpaper:", error);
    }
  }
  if (rev !== revision) return state;
  const tune = tuning();
  const signature = JSON.stringify([art.url, chromeArt.url, state, mode(), isAuto(), tune, dim(), blur(), chrome()]);
  if (signature !== lastSignature) {
    publishContent();
    notify();
    lastSignature = signature;
  }
  return state;
}

function scheduleRefresh() {
  if (queued) return updates;
  queued = true;
  updates = updates.then(() => {
    queued = false;
    return refresh();
  }).catch(() => {});
  return updates;
}

export async function selectWallpaper(path) {
  if (path && (PathUtils.parent(path) !== library || !isStaticWallpaper(path))) {
    throw new Error("Choose a static image from Pictures/Wallpapers (no GIF or video).");
  }
  revision++;
  prefs.setStringPref(overridePref, path);
  prefs.setStringPref(modePref, path ? "library" : "desktop");
  return scheduleRefresh();
}

export function setMode(next) {
  if (next !== "desktop" && next !== "library") return;
  revision++;
  prefs.setStringPref(modePref, next);
  if (next === "desktop") prefs.setStringPref(overridePref, "");
  return scheduleRefresh();
}

export function setAuto(on) {
  revision++;
  if (on) prefs.setBoolPref(autoPref, true);
  else pinAuto();
  return scheduleRefresh();
}

// Turning Auto off pins the current computed values so the three sliders do not jump.
function pinAuto() {
  if (!isAuto()) return;
  const tune = autoTuning(metrics.luma, metrics.busy);
  prefs.setIntPref(dimPref, tune.dim);
  prefs.setIntPref(blurPref, tune.blur);
  prefs.setIntPref(chromePref, tune.chrome);
  prefs.setBoolPref(autoPref, false);
}

export function setDim(value) {
  revision++;
  pinAuto();
  prefs.setIntPref(dimPref, Math.round(clamp(Number(value) || 0, 0, 100)));
  return scheduleRefresh();
}
export function setBlur(value) {
  revision++;
  pinAuto();
  prefs.setIntPref(blurPref, Math.round(clamp(Number(value) || 0, 0, 24)));
  return scheduleRefresh();
}
export function setChrome(value) {
  revision++;
  pinAuto();
  prefs.setIntPref(chromePref, Math.round(clamp(Number(value) || 40, 40, 100)));
  return scheduleRefresh();
}

export function installChromePlate(document) {
  let style = document.getElementById("cham-wallplate");
  if (!style) {
    style = document.createElementNS("http://www.w3.org/1999/xhtml", "style");
    style.id = "cham-wallplate";
    document.documentElement.append(style);
  }
  plates.add(style);
  updatePlate(style);
  document.defaultView.addEventListener("unload", () => {
    plates.delete(style);
    style.remove();
  }, { once: true });
}

const prefObserver = () => { revision++; void scheduleRefresh().catch(() => {}); };
for (const name of observedPrefs) prefs.addObserver(name, prefObserver);

async function cleanupGenerated() {
  try {
    const dir = PathUtils.join(PathUtils.profileDir, "chrome");
    for (const path of await IOUtils.getChildren(dir)) {
      const name = PathUtils.filename(path);
      if (/^current-wallpaper(?:-blur)?(?:-\d+)?(?:\.jpg)?$/.test(name) || /^\.wallpaper-stage-/.test(name)) {
        try { await IOUtils.remove(path); } catch {}
      }
    }
  } catch {}
}

const initial = cleanupGenerated();
updates = initial;
void initial.then(() => scheduleRefresh()).catch(() => {});
setInterval(() => { void scheduleRefresh().catch(() => {}); }, 1500);
