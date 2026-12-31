// Start page "desk" services, called from startpage-bridge.sys.mjs over the chameleon-startpage WebChannel:
//   player()            now playing via playerctl (any MPRIS player: mpd, Spotify, browsers…)
//   playerCommand(cmd)  play-pause | next | previous
//   essentials(win)     Zen Essentials tabs of a window; focusEssential(win, url) switches to one
//   shell(dir, ask)     what the running shell knows (modules/ZenDesk.qml); shellAct(dir, name, value) its switches
//   pickBackground(win) file picker -> copies the image next to the start page (chrome/startpage-bg.<ext>)
// imported lazily and defensively: a failed static import would take the whole start page bridge (and the live
// palette that loads it) down with it
const lazy = {};
ChromeUtils.defineLazyGetter(lazy, "Subprocess", () =>
  ChromeUtils.importESModule("resource://gre/modules/Subprocess.sys.mjs").Subprocess);
ChromeUtils.defineLazyGetter(lazy, "SessionStore", () => {
  for (const url of ["moz-src:///browser/components/sessionstore/SessionStore.sys.mjs",
    "resource:///modules/sessionstore/SessionStore.sys.mjs"]) {
    try { return ChromeUtils.importESModule(url).SessionStore; } catch {}
  }
  return null;
});

const chrome = PathUtils.join(PathUtils.profileDir, "chrome");
const SEP = "\x1f";
let playerctlPath = null;

async function read(command, args) {
  const proc = await lazy.Subprocess.call({ command, arguments: args, stderr: "stdout" });
  let out = "";
  for (let chunk; (chunk = await proc.stdout.readString());) out += chunk;
  const { exitCode } = await proc.wait();
  return { code: exitCode, out };
}
async function run(args) {
  playerctlPath ??= await lazy.Subprocess.pathSearch("playerctl").catch(() => "");
  return playerctlPath ? read(playerctlPath, args) : { code: 127, out: "" };
}

// this mod's folder is a link to <repo>/integrations/zen, and the shell runs from <repo>
function repoOf(modDir) {
  const dir = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
  dir.initWithPath(modDir);
  dir.normalize();
  return dir.parent.parent.path;
}

let qsPath = null, asking = null;
async function ipc(modDir, args) {
  qsPath ??= await lazy.Subprocess.pathSearch("qs").catch(() => "");
  if (!qsPath) return "";
  const { code, out } = await read(qsPath, ["ipc", "-p", repoOf(modDir), "call", "zendesk", ...args]);
  return code === 0 ? out.trim() : "";
}
// several start pages can ask at once: they share one answer
export async function shell(modDir, { song, art, list }) {
  const key = [/^[0-9a-f]{32}$/.test(song) ? song : "-", list ? "1" : "0"];
  if (asking?.key !== key.join()) {
    const mine = asking = { key: key.join(), answer: ipc(modDir, ["state", ...key]) };
    mine.answer.catch(() => {}).then(() => { if (asking === mine) asking = null; });
  }
  let state = null;
  try { state = JSON.parse(await asking.answer); } catch { return null; }   // not running, or an older shell
  if (!state?.player) return {};                                            // it has just begun to look
  if (state.player.art !== art) state.player.picture = await artFor(state.player.art);
  return state;
}
export async function shellAct(modDir, name, value) {
  if (!/^[a-z]+$/.test(name) || value.length > 2000) return "ERR: unknown action";
  return await ipc(modDir, ["act", name, encodeURIComponent(value) || "-"]);
}

export function dataURI(bytes, mimeType, limit = 96 * 1024) {
  if (!bytes?.length || bytes.length > limit) return "";
  let text = "";
  for (let i = 0; i < bytes.length; i += 8192) text += String.fromCharCode.apply(null, bytes.slice(i, i + 8192));
  return `data:${mimeType || "image/png"};base64,${btoa(text)}`;
}

const artCache = new Map();
async function artFor(url) {
  if (!url) return "";
  if (/^https:\/\//.test(url)) return url;
  if (!url.startsWith("file://")) return "";
  if (artCache.has(url)) return artCache.get(url);
  let art = "";
  try {
    const path = Services.io.newURI(url).QueryInterface(Ci.nsIFileURL).file.path;
    const bytes = await IOUtils.read(path, { maxBytes: 3 * 1024 * 1024 });
    // mpd writes artwork without an extension: sniff the magic bytes
    const mime = bytes[0] === 0x89 && bytes[1] === 0x50 ? "image/png"
      : bytes[0] === 0x52 && bytes[1] === 0x49 && bytes[8] === 0x57 ? "image/webp" : "image/jpeg";
    art = dataURI(bytes, mime, 3 * 1024 * 1024);
  } catch {}
  if (artCache.size > 16) artCache.clear();
  artCache.set(url, art);
  return art;
}

const fields = ["playerName", "status", "artist", "title", "album", "mpris:artUrl", "position", "mpris:length"];
export async function player() {
  const { code, out } = await run(["metadata", "--format", fields.map(f => `{{${f}}}`).join(SEP)]);
  if (code !== 0 || !out.trim()) return { available: code !== 127, playing: false, none: true };
  const [name, status, artist, title, album, artUrl, position, length] = out.trim().split(SEP);
  return {
    available: true, none: false, name, status, artist, title, album,
    playing: status === "Playing",
    position: Number(position) / 1e6 || 0,   // microseconds -> seconds
    length: Number(length) / 1e6 || 0,
    art: await artFor(artUrl),
  };
}

export async function playerCommand(command) {
  if (!["play-pause", "next", "previous"].includes(command)) return;
  await run([command]);
}

function pinnedHome(state) {
  let initial = state?._zenPinnedInitialState;
  if (typeof initial === "string") { try { initial = JSON.parse(initial); } catch { initial = null; } }
  const entry = initial?.entry;
  return entry?.url && /^https?:\/\//.test(entry.url) ? entry : null;
}

function essentialTabs(win) {
  return [...(win?.gBrowser?.tabs ?? [])].filter(tab => tab.hasAttribute("zen-essential"));
}
function tabURL(tab) {
  try {
    const state = JSON.parse(lazy.SessionStore.getTabState(tab));
    const entry = state.entries?.[(state.index || state.entries.length) - 1];
    const home = pinnedHome(state);   // the address the Essential was pinned with, not wherever the tab wandered
    if (home?.url || entry?.url) return { url: home?.url || entry.url, title: home?.title || entry?.title || "", image: state.image || "" };
  } catch {}
  return { url: tab.linkedBrowser?.currentURI?.spec || "", title: "", image: "" };
}

// Zen's own session file: used while the window has not restored its Essentials yet (start page opened at launch)
async function savedEssentials() {
  try {
    const data = await IOUtils.readJSON(PathUtils.join(PathUtils.profileDir, "zen-sessions.jsonlz4"), { decompress: true });
    return (data.tabs ?? []).filter(tab => tab.zenEssential).map(tab => {
      const entry = pinnedHome(tab) ?? tab.entries?.[(tab.index || tab.entries?.length || 1) - 1] ?? {};
      return { url: entry.url || "", title: entry.title || "", image: tab.image || "" };
    });
  } catch {
    return [];
  }
}

export async function essentials(win, iconFor) {
  let found = essentialTabs(win).map(tab => ({ ...tabURL(tab), label: tab.label }));
  if (!found.length) found = await savedEssentials();
  const list = [];
  for (const { url, title, image, label } of found) {
    if (!/^https?:\/\//.test(url)) continue;
    const icon = (await iconFor(url)) || (image?.startsWith("data:") && image.length < 140000 ? image : "");
    list.push({ url, title: label || title, icon });
  }
  return list;
}

export function focusEssential(win, url, index) {
  const tabs = essentialTabs(win);
  const tab = tabs.find(t => tabURL(t).url === url) ?? (Number.isInteger(index) ? tabs[index] : null);
  if (!tab) return false;
  win.gBrowser.selectedTab = tab;
  return true;
}

// AI usage: tools/ai-usage.py of the chameleon repo (this mod dir is a symlink to <repo>/integrations/zen)
let usageCache = { at: 0, data: null };
export async function aiUsage(modDir) {
  if (usageCache.data && Date.now() - usageCache.at < 60000) return usageCache.data;
  const script = PathUtils.join(repoOf(modDir), "tools", "ai-usage.py");
  const python = await lazy.Subprocess.pathSearch("python3").catch(() => "");
  if (!python || !(await IOUtils.exists(script))) return null;
  const proc = await lazy.Subprocess.call({ command: python, arguments: ["-I", script, "7"], stderr: "pipe" });
  let out = "";
  for (let chunk; (chunk = await proc.stdout.readString());) out += chunk;
  await proc.wait();
  try { usageCache = { at: Date.now(), data: JSON.parse(out) }; } catch { return null; }
  return usageCache.data;
}

export function pickBackground(win) {
  const fp = Cc["@mozilla.org/filepicker;1"].createInstance(Ci.nsIFilePicker);
  fp.init(win.browsingContext, "Start page background", Ci.nsIFilePicker.modeOpen);
  fp.appendFilters(Ci.nsIFilePicker.filterImages);
  try {
    const dir = Services.dirsvc.get("Home", Ci.nsIFile);
    dir.append("Pictures"); dir.append("Wallpapers");
    if (dir.exists()) fp.displayDirectory = dir;
  } catch {}
  return new Promise(resolve => fp.open(async result => {
    if (result !== Ci.nsIFilePicker.returnOK || !fp.file) { resolve(""); return; }
    try {
      const ext = (fp.file.leafName.match(/\.(jpe?g|png|webp|gif|avif)$/i)?.[1] || "jpg").toLowerCase();
      const children = await IOUtils.getChildren(chrome);
      await Promise.all(children.filter(p => /startpage-bg\.[a-z]+$/.test(p)).map(p => IOUtils.remove(p)));
      const target = PathUtils.join(chrome, "startpage-bg." + ext);
      await IOUtils.copy(fp.file.path, target);
      resolve(PathUtils.toFileURI(target) + "?v=" + Date.now());
    } catch (error) {
      console.warn("Chameleon start page background:", error);
      resolve("");
    }
  }));
}
