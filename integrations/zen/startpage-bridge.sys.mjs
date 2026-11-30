import { AboutNewTab } from "resource:///modules/AboutNewTab.sys.mjs";
import { WebChannel } from "resource://gre/modules/WebChannel.sys.mjs";
import { SearchService } from "moz-src:///toolkit/components/search/SearchService.sys.mjs";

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
    ["matugen-colors.css", "startpage-palette.css"],
  ];
  await Promise.all(files.map(async ([from, to]) => {
    const target = PathUtils.join(chrome, to);
    const contents = await IOUtils.readUTF8(PathUtils.join(source, from));
    await IOUtils.writeUTF8(target, contents, { tmpPath: target + ".next" });
  }));
  applyStartPageMode();
  const channel = new WebChannel("chameleon-startpage", Services.io.newURI(startPageURL));
  channel._originCheckCallback = principal => startPageURLs.includes(principal.URI?.spec);
  channel.listen((_id, message, { browser, browsingContext, principal }) => {
    if (browsingContext !== browsingContext.top || !browser ||
        typeof message?.query !== "string" || !message.query.trim() || message.query.length > 2048) return;
    void search(browser, principal, message.query.trim()).catch(error => {
      console.warn("Chameleon start page search:", error);
    });
  });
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
