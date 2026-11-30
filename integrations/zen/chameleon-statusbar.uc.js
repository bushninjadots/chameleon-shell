(() => {
  function mount() {
    const root = document.documentElement;
    const viewport = document.getElementById("zen-tabbox-wrapper");
    if (!viewport || root.hasAttribute("chromehidden") ||
        document.getElementById("cham-statusbar")) return;

    const bar = document.createElementNS("http://www.w3.org/1999/xhtml", "div");
    bar.id = "cham-statusbar";
    bar.setAttribute("role", "group");
    bar.setAttribute("aria-label", "Browser status and controls");

    function item(parent, tag, label, title, action) {
      const element = document.createElementNS("http://www.w3.org/1999/xhtml", tag);
      element.textContent = label;
      if (title) element.title = title;
      if (action) {
        element.type = "button";
        element.addEventListener("click", action);
      }
      parent.append(element);
      return element;
    }

    const left = item(bar, "div", "");
    const workspace = item(left, "span", "");
    const address = item(left, "bdi", "");
    const center = item(bar, "div", "");
    const tabs = item(center, "span", "");
    const zoom = item(center, "button", "", "Reset page zoom to 100%", () => {
      FullZoom.setZoom(1);
      render();
    });
    zoom.setAttribute("aria-label", "Reset page zoom to 100%");
    const right = item(bar, "div", "");
    const clock = item(right, "time", "");
    const run = id => {
      const command = document.getElementById(id);
      if (command && command.getAttribute("disabled") !== "true") command.doCommand();
    };
    const compact = item(right, "button", "Compact", "Toggle Compact Mode",
      () => run("cmd_zenCompactModeToggle"));
    const panels = document.getElementById("tabbrowser-tabpanels");
    const isSplit = () => panels.getAttribute("zen-split-view") === "true";
    const split = item(right, "button", "Split", "Toggle Split View", () => {
      run(isSplit() ? "cmd_zenSplitViewUnsplit" : "cmd_zenNewEmptySplit");
    });
    const levels = ["subtle", "bold", "vivid"];
    const intensity = item(right, "button", "BOLD", "Cycle wallpaper color intensity", () => {
      const index = levels.indexOf(root.getAttribute("cham-color-intensity") || "bold");
      const next = levels[(index + 1) % levels.length];
      root.setAttribute("cham-color-intensity", next);
      intensity.textContent = next.toUpperCase();
      intensity.setAttribute("aria-label", "Color intensity: " + next + ". Cycle intensity");
    });
    intensity.setAttribute("aria-label", "Color intensity: bold. Cycle intensity");

    const wall = item(right, "button", "WALL", "Choose wallpaper. Middle-click for random. Right-click to match the desktop.");
    wall.setAttribute("aria-haspopup", "dialog");
    wall.setAttribute("aria-expanded", "false");
    const { installWallpaperPicker } = ChromeUtils.importESModule(
      "chrome://sine/content/chameleon-live-palette/wallpaper-picker.sys.mjs");
    installWallpaperPicker(window, wall);
    const { installChromePlate } = ChromeUtils.importESModule(
      "chrome://sine/content/chameleon-live-palette/wallpaper.sys.mjs");
    installChromePlate(document);

    const { startPageEnabled, startPageURL, toggleStartPage } = ChromeUtils.importESModule(
      "chrome://sine/content/chameleon-live-palette/startpage-bridge.sys.mjs");
    const startMode = item(right, "button", "", "Toggle Zen or Chameleon New Tab and Home", () => {
      toggleStartPage();
      render();
    });
    startMode.id = "cham-start-mode";
    startMode.setAttribute("aria-label", "Use Chameleon Start Page for New Tab and Home");

    const timeFormat = new Intl.DateTimeFormat(undefined, {
      hour: "2-digit", minute: "2-digit", hourCycle: "h23",
    });
    const lifecycle = new AbortController();

    function write(element, text) {
      if (element.textContent !== text) element.textContent = text;
    }

    function render() {
      const themedStart = startPageEnabled();
      write(startMode, themedStart ? "CHAMELEON" : "ZEN");
      startMode.setAttribute("aria-pressed", String(themedStart));
      const uri = gBrowser.selectedBrowser?.currentURI;
      let page = uri?.scheme || "";
      try {
        page = uri?.displayHost || page;
      } catch {
        // Internal and local pages have no host.
      }
      const preview = window.XULBrowserWindow?.overLink || "";
      const name = gZenWorkspaces.getActiveWorkspaceFromCache()?.name;
      write(workspace, name || "Workspace");
      write(address, preview || page);
      address.title = preview || page;
      const count = Array.from(gBrowser.tabs).filter(tab =>
        !tab.closing && !tab.hasAttribute("zen-empty-tab")).length;
      write(tabs, "TABS // " + count);
      write(zoom, Math.round(ZoomManager.zoom * 100) + "%");
      write(clock, timeFormat.format(new Date()));
      compact.setAttribute("aria-pressed", String(root.getAttribute("zen-compact-mode") === "true"));
      split.setAttribute("aria-pressed", String(isSplit()));
      const splitCommand = document.getElementById(
        isSplit() ? "cmd_zenSplitViewUnsplit" : "cmd_zenNewEmptySplit");
      split.disabled = !splitCommand || splitCommand.getAttribute("disabled") === "true";
    }

    viewport.after(bar);
    root.setAttribute("cham-statusbar", "");
    render();

    window.addEventListener("OverLink", () => queueMicrotask(render), { signal: lifecycle.signal });
    for (const type of ["TabOpen", "TabClose", "TabSelect", "FullZoomChange", "TextZoomChange",
      "ZenWorkspaceDataChanged"]) {
      window.addEventListener(type, render, { signal: lifecycle.signal });
    }
    const startPageNavigation = {
      onLocationChange(browser, progress, request, uri) {
        if (!startPageEnabled() || !progress.isTopLevel || uri?.spec !== "about:home") return;
        window.setTimeout(() => {
          const documentURI = browser.browsingContext?.currentWindowGlobal?.documentURI;
          if (startPageEnabled() && documentURI?.spec === "about:home") {
            browser.loadURI(Services.io.newURI(startPageURL), {
              triggeringPrincipal: Services.scriptSecurityManager.getSystemPrincipal(),
              loadFlags: Ci.nsIWebNavigation.LOAD_FLAGS_REPLACE_HISTORY,
            });
          }
        }, 150);
      },
    };
    gBrowser.addTabsProgressListener(startPageNavigation);
    const timer = setInterval(render, 1000);
    window.addEventListener("unload", () => {
      clearInterval(timer);
      gBrowser.removeTabsProgressListener(startPageNavigation);
      lifecycle.abort();
    }, { once: true });
  }

  if (gBrowserInit.delayedStartupFinished) {
    mount();
  } else {
    const onReady = subject => {
      if (subject !== window) return;
      Services.obs.removeObserver(onReady, "browser-delayed-startup-finished");
      mount();
    };
    Services.obs.addObserver(onReady, "browser-delayed-startup-finished");
    window.addEventListener("unload", () => {
      if (!gBrowserInit.delayedStartupFinished) {
        Services.obs.removeObserver(onReady, "browser-delayed-startup-finished");
      }
    }, { once: true });
  }
})();
