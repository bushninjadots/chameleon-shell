import { setInterval } from "resource://gre/modules/Timer.sys.mjs";
import { startPageSelectors } from "./startpage-bridge.sys.mjs";
import { isStaticWallpaper } from "./wallpaper-policy.mjs";

const prefs = Services.prefs;
const home = Services.dirsvc.get("Home", Ci.nsIFile).path;
const desktop = PathUtils.join(home, ".local", "state", "chameleon", "wallpaper");
const library = PathUtils.join(home, "Pictures", "Wallpapers");
const target = PathUtils.join(PathUtils.profileDir, "chrome", "current-wallpaper");
const overridePref = "chameleon.wallpaper.override";
const backdropPref = "chameleon.wallpaper.backdrop";
const sheets = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);

let copied = "";
let imageURL = "";
let activeSheet;
let updates = Promise.resolve();

export function selectedWallpaper() {
  return prefs.getStringPref(overridePref, "");
}

export function backdrop() {
  return Math.max(0, Math.min(100, prefs.getIntPref(backdropPref, 35)));
}

export async function wallpapers() {
  const paths = await IOUtils.getChildren(library);
  return paths.filter(path => isStaticWallpaper(path)).sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
}

async function refresh() {
  const path = selectedWallpaper() || (await IOUtils.readUTF8(desktop)).trimEnd();
  if (isStaticWallpaper(path) && PathUtils.isAbsolute(path)) {
    const info = await IOUtils.stat(path);
    const key = JSON.stringify([path, info.lastModified, info.size]);
    if (key !== copied) {
      const temp = target + ".next";
      await IOUtils.copy(path, temp);
      await IOUtils.move(temp, target);
      copied = key;
      imageURL = PathUtils.toFileURI(target) + "?v=" + Date.now();
    }
  }
  const level = backdrop();
  const css = `@-moz-document ${startPageSelectors.join(", ")} {
    :root {
      --cham-wallpaper: ${imageURL ? `url("${imageURL}")` : "none"};
      --cham-wall-dim: ${40 + level * 0.42}%;
      --cham-wall-blur: ${Math.max(0, (level - 35) * 0.16)}px;
    }
  }`;
  const next = Services.io.newURI("data:text/css," + encodeURIComponent(css));
  if (activeSheet?.equals(next)) return;
  sheets.loadAndRegisterSheet(next, sheets.USER_SHEET);
  if (activeSheet) sheets.unregisterSheet(activeSheet, sheets.USER_SHEET);
  activeSheet = next;
}

function scheduleRefresh() {
  const result = updates.then(refresh);
  updates = result.catch(() => {});
  return result;
}

export async function selectWallpaper(path) {
  const previous = selectedWallpaper();
  if (path && (PathUtils.parent(path) !== library || !isStaticWallpaper(path))) {
    throw new Error("Choose a static image from Pictures/Wallpapers (no GIF or video).");
  }
  prefs.setStringPref(overridePref, path);
  try {
    await scheduleRefresh();
  } catch (error) {
    if (selectedWallpaper() === path) prefs.setStringPref(overridePref, previous);
    throw error;
  }
}

export function setBackdrop(value) {
  prefs.setIntPref(backdropPref, value);
  return scheduleRefresh();
}

function poll() {
  void scheduleRefresh().catch(() => {
    // The state file can be missing or in the middle of a desktop wallpaper switch.
  });
}
poll();
setInterval(poll, 1500);
