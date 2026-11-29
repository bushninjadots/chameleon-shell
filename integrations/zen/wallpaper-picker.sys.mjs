import { backdrop, selectWallpaper, selectedWallpaper, setBackdrop, wallpapers } from "./wallpaper.sys.mjs";

const pageSize = 30;

export function installWallpaperPicker(window, anchor) {
  const { document } = window;
  const panel = document.createXULElement("panel");
  panel.id = "cham-wall-picker";
  panel.setAttribute("type", "arrow");
  panel.setAttribute("aria-label", "Start page wallpapers");
  document.getElementById("mainPopupSet").append(panel);

  function element(parent, tag, text = "") {
    const node = document.createElementNS("http://www.w3.org/1999/xhtml", tag);
    node.textContent = text;
    parent.append(node);
    return node;
  }

  const body = element(panel, "div");
  const controls = element(body, "div");
  controls.className = "cham-wall-controls";
  const sync = element(controls, "button", "SYNC DESKTOP");
  const caption = element(controls, "label", "DIM / BLUR ");
  const slider = element(caption, "input");
  slider.type = "range";
  slider.min = 0;
  slider.max = 100;
  slider.value = backdrop();
  const grid = element(body, "div");
  grid.className = "cham-wall-grid";
  const navigation = element(body, "div");
  navigation.className = "cham-wall-controls";
  const previous = element(navigation, "button", "Previous");
  const count = element(navigation, "span");
  count.setAttribute("role", "status");
  const next = element(navigation, "button", "Next");
  let images = [];
  let page = 0;

  function updateSelection() {
    const selected = selectedWallpaper();
    sync.setAttribute("aria-pressed", String(!selected));
    for (const tile of grid.children) {
      tile.setAttribute("aria-pressed", String(tile.dataset.path === selected));
    }
  }

  async function choose(path) {
    try {
      await selectWallpaper(path);
      updateSelection();
    } catch {
      count.textContent = "Cannot read wallpaper";
    }
  }

  function render() {
    grid.replaceChildren();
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
      thumb.src = PathUtils.toFileURI(path);
      tile.onclick = () => void choose(path);
    }
    count.textContent = images.length ? `${start + 1}–${end} / ${images.length}` : "No wallpapers found";
    previous.disabled = page === 0;
    next.disabled = end === images.length;
    updateSelection();
  }

  async function load() {
    try {
      images = await wallpapers();
      page = Math.min(page, Math.max(0, Math.ceil(images.length / pageSize) - 1));
      render();
    } catch {
      count.textContent = "Cannot open Pictures/Wallpapers";
    }
  }

  previous.onclick = () => { page--; render(); };
  next.onclick = () => { page++; render(); };
  sync.onclick = () => void choose("");
  slider.oninput = () => void setBackdrop(slider.valueAsNumber).catch(() => {});
  anchor.addEventListener("click", () => {
    if (panel.state === "open" || panel.state === "showing") {
      panel.hidePopup();
      return;
    }
    slider.value = backdrop();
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
    void choose("");
  });
  panel.addEventListener("popupshown", () => anchor.setAttribute("aria-expanded", "true"));
  panel.addEventListener("popuphidden", () => anchor.setAttribute("aria-expanded", "false"));
}
