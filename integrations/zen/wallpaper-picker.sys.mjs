import {
  effective, isAuto, mode, desktopPreview, selectedWallpaper, selectWallpaper, setAuto, setBlur, setChrome,
  setDim, setMode, status, subscribe, wallpapers,
} from "./wallpaper.sys.mjs";
import { isAnimatedImage, isStaticImageBytes } from "./wallpaper-policy.mjs";

const pageSize = 24;

const STATUS = {
  desktop: "Following desktop · LIVE",
  library: "Library image · desktop follow paused",
  waiting: "Waiting for a desktop wallpaper",
  stale: "Desktop file missing · keeping the last image",
  error: "Image unsupported or unreadable (static stills only)",
  idle: "Loading…",
};

export function installWallpaperPicker(window, anchor) {
  const { document } = window;
  const panel = document.createXULElement("panel");
  panel.id = "cham-wall-picker";
  panel.setAttribute("type", "arrow");
  panel.setAttribute("aria-label", "Wallpaper and readability");
  document.getElementById("mainPopupSet").append(panel);

  function element(parent, tag, text = "") {
    const node = document.createElementNS("http://www.w3.org/1999/xhtml", tag);
    node.textContent = text;
    parent.append(node);
    return node;
  }

  // Preview from a verified snapshot of the bytes, never by animating the source file in the tile.
  async function snapshot(path) {
    let objectURL = "";
    try {
      if (!PathUtils.isAbsolute(path)) return "";
      const bytes = await IOUtils.read(path);
      if (!isStaticImageBytes(bytes) || isAnimatedImage(bytes)) return "";
      const mime = /\.png$/i.test(path) ? "image/png"
        : /\.webp$/i.test(path) ? "image/webp"
        : /\.avif$/i.test(path) ? "image/avif"
        : /\.bmp$/i.test(path) ? "image/bmp" : "image/jpeg";
      objectURL = window.URL.createObjectURL(new window.Blob([bytes], { type: mime }));
      const image = new window.Image();
      image.src = objectURL;
      await image.decode();
      const canvas = document.createElementNS("http://www.w3.org/1999/xhtml", "canvas");
      canvas.width = 160;
      canvas.height = 100;
      const context = canvas.getContext("2d");
      const scale = Math.max(160 / image.naturalWidth, 100 / image.naturalHeight);
      const width = image.naturalWidth * scale;
      const height = image.naturalHeight * scale;
      context.drawImage(image, (160 - width) / 2, (100 - height) / 2, width, height);
      return canvas.toDataURL("image/jpeg", 0.72);
    } catch {
      return "";
    } finally {
      if (objectURL) window.URL.revokeObjectURL(objectURL);
    }
  }

  const body = element(panel, "div");

  const modes = element(body, "div");
  modes.className = "cham-wall-controls cham-wall-mode";
  const desktop = element(modes, "button", "MATCH DESKTOP");
  desktop.setAttribute("aria-pressed", "false");
  const auto = element(modes, "button", "AUTO");
  auto.setAttribute("aria-pressed", "false");
  auto.title = "Automatic readability for the current wallpaper";

  const tune = element(body, "div");
  tune.className = "cham-wall-tune";

  function slider(name, min, max, step, apply) {
    const label = element(tune, "label");
    const text = element(label, "span", name);
    const input = element(label, "input");
    input.type = "range";
    input.min = min;
    input.max = max;
    input.step = step;
    input.setAttribute("aria-label", name);
    const out = element(label, "output");
    out.setAttribute("for", input.id = "cham-wall-" + name.toLowerCase());
    input.oninput = () => {
      void apply(input.valueAsNumber).catch(() => {});
      out.textContent = String(input.valueAsNumber);
      update();
    };
    return { input, out };
  }

  const dim = slider("DIM", 0, 100, 1, setDim);
  const blur = slider("BLUR", 0, 24, 1, setBlur);
  const chrome = slider("CHROME", 40, 100, 1, setChrome);

  const statusLine = element(body, "div", "");
  statusLine.className = "cham-wall-status";
  statusLine.setAttribute("role", "status");
  statusLine.setAttribute("aria-live", "polite");

  const grid = element(body, "div");
  grid.className = "cham-wall-grid";
  const navigation = element(body, "div");
  navigation.className = "cham-wall-controls";
  const previous = element(navigation, "button", "Previous");
  const count = element(navigation, "span");
  const next = element(navigation, "button", "Next");
  let images = [];
  let page = 0;
  let notice = "";

  function update() {
    const tuneState = effective();
    dim.input.value = String(tuneState.dim);
    blur.input.value = String(tuneState.blur);
    chrome.input.value = String(tuneState.chrome);
    dim.out.textContent = String(tuneState.dim);
    blur.out.textContent = String(tuneState.blur);
    chrome.out.textContent = String(tuneState.chrome);
    auto.setAttribute("aria-pressed", String(isAuto()));
    desktop.setAttribute("aria-pressed", String(mode() === "desktop"));
    statusLine.textContent = notice || STATUS[status()] || STATUS.idle;
    for (const tile of grid.children) {
      if (tile.dataset.path) tile.setAttribute("aria-pressed", String(mode() === "library" && tile.dataset.path === selectedWallpaper()));
      if (tile.dataset.desktop) {
        tile.setAttribute("aria-pressed", String(mode() === "desktop"));
        const badge = tile.querySelector(".cham-wall-badge");
        if (badge) badge.textContent = mode() === "desktop" ? "LIVE" : "PAUSED";
      }
    }
  }

  function desktopTile() {
    const tile = element(grid, "button");
    tile.className = "cham-wall-desktop";
    tile.dataset.desktop = "true";
    tile.setAttribute("aria-label", "Match the desktop wallpaper");
    const preview = desktopPreview();
    if (preview) {
      const thumb = element(tile, "img");
      thumb.alt = "";
      const fallback = element(tile, "span", "NO PREVIEW");
      fallback.className = "cham-wall-fallback";
      fallback.hidden = true;
      fallback.setAttribute("aria-hidden", "true");
      thumb.onerror = () => { thumb.remove(); fallback.hidden = false; tile.classList.add("cham-wall-missing"); };
      void snapshot(preview).then(url => {
        if (!url || !tile.isConnected) { thumb.remove(); fallback.hidden = false; tile.classList.add("cham-wall-missing"); return; }
        thumb.src = url;
      });
    }
    const caption = element(tile, "span", "DESKTOP");
    caption.className = "cham-wall-caption";
    const badge = element(tile, "span", "LIVE");
    badge.className = "cham-wall-badge";
    tile.onclick = () => {
      notice = "";
      void setMode("desktop").catch(() => {});
    };
    return tile;
  }

  function render() {
    grid.replaceChildren(desktopTile());
    const start = page * pageSize;
    const end = Math.min(start + pageSize, images.length);
    for (const path of images.slice(start, end)) {
      const tile = element(grid, "button");
      const label = PathUtils.filename(path);
      tile.title = label;
      tile.dataset.path = path;
      tile.setAttribute("aria-label", label);
      const thumb = element(tile, "img");
      thumb.alt = "";
      thumb.loading = "lazy";
      const fallback = element(tile, "span", "NO PREVIEW");
      fallback.className = "cham-wall-fallback";
      fallback.hidden = true;
      fallback.setAttribute("aria-hidden", "true");
      thumb.onerror = () => { thumb.remove(); fallback.hidden = false; tile.classList.add("cham-wall-missing"); };
      void snapshot(path).then(url => {
        if (!url || !tile.isConnected) { thumb.remove(); fallback.hidden = false; tile.classList.add("cham-wall-missing"); return; }
        thumb.src = url;
      });
      tile.onclick = () => choose(path);
    }
    count.textContent = images.length ? `${start + 1}–${end} / ${images.length}` : "No static wallpapers found";
    previous.disabled = page === 0;
    next.disabled = end === images.length;
    update();
  }

  async function choose(path) {
    notice = "";
    try {
      await selectWallpaper(path);
    } catch (error) {
      notice = error?.message || "Cannot read wallpaper";
      update();
    }
  }

  async function load() {
    try {
      images = await wallpapers();
      page = Math.min(page, Math.max(0, Math.ceil(images.length / pageSize) - 1));
      render();
    } catch {
      images = [];
      page = 0;
      render();
      notice = "Cannot open Pictures/Wallpapers";
      update();
    }
  }

  desktop.onclick = () => {
    notice = "";
    void setMode("desktop").catch(() => {});
  };
  auto.onclick = () => {
    notice = "";
    void setAuto(!isAuto()).catch(() => {});
  };
  previous.onclick = () => { page--; render(); };
  next.onclick = () => { page++; render(); };

  const unsubscribe = subscribe(update);
  window.addEventListener("unload", () => {
    unsubscribe();
    panel.remove();
  }, { once: true });

  anchor.addEventListener("click", () => {
    if (panel.state === "open" || panel.state === "showing") {
      panel.hidePopup();
      return;
    }
    notice = "";
    update();
    panel.openPopup(anchor, "before_end");
    void load();
  });
  anchor.addEventListener("auxclick", event => {
    if (event.button !== 1) return;
    event.preventDefault();
    void wallpapers().then(paths => {
      const options = paths.filter(path => path !== selectedWallpaper());
      if (options.length) void choose(options[Math.floor(Math.random() * options.length)]);
    }).catch(() => {});
  });
  anchor.addEventListener("contextmenu", event => {
    event.preventDefault();
    notice = "";
    void setMode("desktop").catch(() => {});
  });
  panel.addEventListener("popupshown", () => anchor.setAttribute("aria-expanded", "true"));
  panel.addEventListener("popuphidden", () => anchor.setAttribute("aria-expanded", "false"));
}
