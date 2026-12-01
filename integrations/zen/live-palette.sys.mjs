// Loaded once in the browser process by the profile's existing Sine installation.
import { installStartPage, startPageSelectors } from "./startpage-bridge.sys.mjs";
import { setInterval } from "resource://gre/modules/Timer.sys.mjs";

const styleSheets = Cc["@mozilla.org/content/style-sheet-service;1"]
  .getService(Ci.nsIStyleSheetService);
const palettePath = PathUtils.join(PathUtils.profileDir, "chrome", "matugen-colors.css");
const tokens = [
  "base", "surface", "elevated", "primary", "primary-container", "secondary",
  "secondary-container", "tertiary", "on-primary", "hairline", "text", "muted",
];
const documents = [
  ...startPageSelectors,
  'url("chrome://browser/content/browser.xhtml")',
  'url("about:blank")',
  'url("about:newtab")',
  'url("about:home")',
  'url("about:privatebrowsing")',
  'url-prefix("about:preferences")',
];

let applied = "";
let activeSheet;
let reading = false;

async function refreshPalette() {
  if (reading) return;
  reading = true;
  try {
    const contents = await IOUtils.readUTF8(palettePath);
    if (contents === applied) return;

    // Read only known hex tokens. A partly written file leaves the previous palette in place.
    const colors = new Map(
      Array.from(contents.matchAll(/^\s*--cham-([a-z-]+):\s*(#[\da-f]{6});$/gim),
        ([, name, color]) => [name, color]),
    );
    if (!tokens.every(name => colors.has(name))) return;

    const declarations = tokens.map(name => `--cham-${name}: ${colors.get(name)} !important;`);
    const css = `@-moz-document ${documents.join(", ")} { :root { ${declarations.join(" ")} } }`;
    const nextSheet = Services.io.newURI(`data:text/css,${encodeURIComponent(css)}`);
    if (!activeSheet || !nextSheet.equals(activeSheet)) {
      styleSheets.loadAndRegisterSheet(nextSheet, styleSheets.USER_SHEET);
      if (activeSheet) styleSheets.unregisterSheet(activeSheet, styleSheets.USER_SHEET);
      activeSheet = nextSheet;
    }
    applied = contents;
  } catch (error) {
    if (error.name !== "NotFoundError") console.warn("Chameleon palette refresh:", error);
  } finally {
    reading = false;
  }
}

try {
  const sidebarSheet = Services.io.newURI("./sidebar.css", null, Services.io.newURI(import.meta.url));
  if (!styleSheets.sheetRegistered(sidebarSheet, styleSheets.USER_SHEET)) {
    styleSheets.loadAndRegisterSheet(sidebarSheet, styleSheets.USER_SHEET);
  }
} catch (error) {
  console.warn("Chameleon sidebar:", error);
}

void installStartPage().catch(error => console.warn("Chameleon start page:", error));
void refreshPalette();
setInterval(refreshPalette, 2000);
