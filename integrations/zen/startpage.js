"use strict";
// Layout: ordered widgets on a 12-column board, each { id, show, span: 3..12 columns, h: min height px (0 = fit) }.
// EDIT mode (top-right button): drag a widget by its ⠿ handle to move it, drag the corner to resize (width snaps to
// columns, height is free; double-click the corner to fit the height again). Keyboard: arrows on the handle move,
// arrows on the corner resize. The Customize dialog holds name, background and show/hide.
(() => {
  const { $, send, on, load, save } = SP;
  const board = $("#board");
  const names = { hero: "Clock & greeting", search: "Search", essentials: "Essentials", frequent: "Most visited",
    player: "Now playing", ai: "AI wellbeing", notes: "Notes" };
  const defaults = [
    { id: "hero", show: true, span: 12, h: 0 }, { id: "search", show: true, span: 12, h: 0 },
    { id: "essentials", show: true, span: 12, h: 0 }, { id: "frequent", show: true, span: 12, h: 0 },
    { id: "player", show: true, span: 6, h: 0 }, { id: "notes", show: true, span: 6, h: 0 },
    { id: "ai", show: true, span: 12, h: 0 },
  ];
  const layoutKey = "chameleon-start-layout-v1";
  const clampSpan = n => Math.max(3, Math.min(12, Math.round(n) || 12));
  function readLayout() {
    const stored = load(layoutKey, []);
    const known = (Array.isArray(stored) ? stored : []).filter(w => names[w?.id]).map(w => ({
      id: w.id, show: w.show !== false,
      span: clampSpan(w.span ?? (w.wide === false ? 6 : 12)),   // v1 stored wide: true/false
      h: Math.max(0, Number(w.h) || 0),
    }));
    for (const d of defaults) if (!known.some(w => w.id === d.id)) known.push({ ...d });
    return known;
  }
  let layout = readLayout();
  const widgetEl = id => board.querySelector(`[data-widget="${id}"]`);
  const persist = () => save(layoutKey, layout);

  // order and size are pure styles (CSS order, span, height): widgets are never moved in the DOM, because moving a node
  // drops the pointer capture of a drag in progress (resizing stopped after the first pixel)
  function applyLayout() {
    layout.forEach((w, index) => {
      const el = widgetEl(w.id);
      if (!el) return;
      el.hidden = !w.show;
      el.style.order = index;
      el.style.gridColumn = "span " + w.span;
      el.style.height = w.h ? w.h + "px" : "";
      el.classList.toggle("sized", !!w.h);
      const size = el.querySelector(".edit-size");
      if (size) size.textContent = w.span + "/12" + (w.h ? " · " + w.h + "px" : "");
    });
    drawTray();
  }

  // ---- edit mode ---------------------------------------------------------------------------------------------------
  const editButton = $("#edit");
  const tray = $("#edit-tray");
  let editing = false;

  function chromeFor(el) {
    const w = () => layout.find(x => x.id === el.dataset.widget);
    const bar = document.createElement("div");
    bar.className = "edit-chrome";
    const handle = Object.assign(document.createElement("button"), { type: "button", className: "edit-move", textContent: "⠿ " + names[el.dataset.widget] });
    handle.title = "Drag to move · arrow keys move too";
    const size = Object.assign(document.createElement("span"), { className: "edit-size" });
    const hide = Object.assign(document.createElement("button"), { type: "button", className: "edit-hide", textContent: "✕" });
    hide.setAttribute("aria-label", "Hide " + names[el.dataset.widget]);
    hide.onclick = () => { w().show = false; persist(); applyLayout(); };
    bar.append(handle, size, hide);
    const corner = Object.assign(document.createElement("button"), { type: "button", className: "edit-resize se" });
    corner.setAttribute("aria-label", "Resize " + names[el.dataset.widget] + " (arrow keys, double-click fits height)");
    const edgeE = Object.assign(document.createElement("span"), { className: "edit-resize e" });
    const edgeS = Object.assign(document.createElement("span"), { className: "edit-resize s" });
    edgeE.title = "Drag to change the width"; edgeS.title = "Drag to change the height · double-click to fit";
    el.append(bar, edgeE, edgeS, corner);
    edgeE.addEventListener("pointerdown", event => startResize(event, el, w(), "x"));
    edgeS.addEventListener("pointerdown", event => startResize(event, el, w(), "y"));
    edgeS.addEventListener("dblclick", () => { w().h = 0; persist(); applyLayout(); });

    handle.addEventListener("pointerdown", event => startMove(event, el));
    handle.addEventListener("keydown", event => {
      const i = layout.indexOf(w());
      const step = { ArrowLeft: -1, ArrowUp: -1, ArrowRight: 1, ArrowDown: 1 }[event.key];
      if (!step) return;
      event.preventDefault();
      const j = Math.max(0, Math.min(layout.length - 1, i + step));
      layout.splice(j, 0, ...layout.splice(i, 1));
      persist(); applyLayout(); handle.focus();
    });
    corner.addEventListener("pointerdown", event => startResize(event, el, w(), "xy"));
    corner.addEventListener("dblclick", () => { w().h = 0; persist(); applyLayout(); });
    corner.addEventListener("keydown", event => {
      const item = w();
      if (event.key === "ArrowLeft") item.span = clampSpan(item.span - 1);
      else if (event.key === "ArrowRight") item.span = clampSpan(item.span + 1);
      else if (event.key === "ArrowUp") item.h = Math.max(60, (item.h || el.offsetHeight) - 20);
      else if (event.key === "ArrowDown") item.h = (item.h || el.offsetHeight) + 20;
      else return;
      event.preventDefault();
      persist(); applyLayout();
    });
  }

  function setEditing(on) {
    editing = on;
    document.body.classList.toggle("editing", on);
    editButton.textContent = on ? "DONE" : "EDIT";
    editButton.setAttribute("aria-pressed", String(on));
    for (const el of board.querySelectorAll(".widget")) {
      el.querySelectorAll(".edit-chrome, .edit-resize").forEach(n => n.remove());
      el.inert = false;
      if (on) chromeFor(el);
    }
    applyLayout();
  }
  editButton.onclick = () => setEditing(!editing);
  document.addEventListener("keydown", event => { if (editing && event.key === "Escape" && !document.querySelector("dialog[open]")) setEditing(false); });

  function drawTray() {
    const hidden = layout.filter(w => !w.show);
    tray.hidden = !editing || !hidden.length;
    tray.replaceChildren(Object.assign(document.createElement("span"), { className: "label", textContent: "HIDDEN" }),
      ...hidden.map(w => {
        const b = Object.assign(document.createElement("button"), { type: "button", textContent: "+ " + names[w.id] });
        b.onclick = () => { w.show = true; persist(); setEditing(true); };
        return b;
      }));
  }

  // drag to move: the widget follows the pointer; hovering another widget's left/top half puts it before, else after
  // pointer tracking on the window: keeps following even if the pointer leaves the handle or capture is lost
  function track(event, onMove, onEnd) {
    const id = event.pointerId;
    try { event.currentTarget.setPointerCapture(id); } catch {}
    const move = e => { if (e.pointerId === id) { e.preventDefault(); onMove(e); } };
    const end = e => {
      if (e.pointerId !== id) return;
      window.removeEventListener("pointermove", move);
      window.removeEventListener("pointerup", end);
      window.removeEventListener("pointercancel", end);
      document.body.classList.remove("dragging");
      onEnd(e);
    };
    document.body.classList.add("dragging");
    window.addEventListener("pointermove", move);
    window.addEventListener("pointerup", end);
    window.addEventListener("pointercancel", end);
  }

  // drag to move: the widget follows the pointer; hovering another widget's left/top half puts it before, else after
  function startMove(event, el) {
    if (event.button !== 0) return;
    event.preventDefault();
    const id = el.dataset.widget;
    const start = el.getBoundingClientRect();
    const grab = { x: event.clientX - start.left, y: event.clientY - start.top };
    el.classList.add("lifting");
    track(event, e => {
      el.style.translate = "";
      const target = document.elementsFromPoint(e.clientX, e.clientY).map(n => n.closest?.(".widget")).find(n => n && n !== el && !n.hidden);
      if (target) {
        const r = target.getBoundingClientRect();
        const sideBySide = r.width < board.clientWidth * 0.9;
        const before = sideBySide ? e.clientX < r.left + r.width / 2 : e.clientY < r.top + r.height / 2;
        const from = layout.findIndex(w => w.id === id);
        const [item] = layout.splice(from, 1);
        const at = layout.findIndex(w => w.id === target.dataset.widget) + (before ? 0 : 1);
        layout.splice(at, 0, item);
        if (at !== from) applyLayout();
      }
      const now = el.getBoundingClientRect();
      el.style.translate = `${e.clientX - grab.x - now.left}px ${e.clientY - grab.y - now.top}px`;
    }, () => {
      el.classList.remove("lifting");
      el.style.translate = "";
      persist(); applyLayout();
    });
  }

  // drag an edge or the corner: width snaps to the 12 columns, height is free (content scrolls when it is smaller)
  function startResize(event, el, item, axes) {
    if (event.button !== 0) return;
    event.preventDefault();
    const gap = parseFloat(getComputedStyle(board).columnGap) || 0;
    const column = (board.clientWidth - gap * 11) / 12 + gap;
    const startW = el.offsetWidth, startH = el.offsetHeight;
    const x0 = event.clientX, y0 = event.clientY;
    el.classList.add("resizing");
    track(event, e => {
      if (axes.includes("x")) item.span = clampSpan((startW + gap + e.clientX - x0) / column);
      if (axes.includes("y") && (axes === "y" || Math.abs(e.clientY - y0) > 6)) item.h = Math.max(60, Math.round(startH + e.clientY - y0));
      applyLayout();
    }, () => { el.classList.remove("resizing"); persist(); applyLayout(); });
  }

  // ---- Customize dialog: name, background, show/hide + order ------------------------------------------------------
  const dialog = $("#settings");
  const list = $("#layout-list");
  function drawLayoutList() {
    list.replaceChildren(...layout.map((w, i) => {
      const li = document.createElement("li");
      li.className = w.show ? "" : "off";
      const show = Object.assign(document.createElement("input"), { type: "checkbox", checked: w.show });
      show.setAttribute("aria-label", "Show " + names[w.id]);
      show.onchange = () => { w.show = show.checked; persist(); applyLayout(); drawLayoutList(); };
      const label = Object.assign(document.createElement("span"), { className: "name", textContent: names[w.id] });
      const size = Object.assign(document.createElement("span"), { className: "size", textContent: w.span + "/12" });
      const mk = (text, to, aria) => {
        const b = Object.assign(document.createElement("button"), { type: "button", textContent: text, disabled: to < 0 || to >= layout.length });
        b.setAttribute("aria-label", aria);
        b.onclick = () => { layout.splice(to, 0, ...layout.splice(i, 1)); persist(); applyLayout(); drawLayoutList(); };
        return b;
      };
      li.append(show, label, size, mk("↑", i - 1, "Move " + names[w.id] + " up"), mk("↓", i + 1, "Move " + names[w.id] + " down"));
      return li;
    }));
  }
  $("#layout-reset").onclick = () => { layout = defaults.map(w => ({ ...w })); persist(); applyLayout(); drawLayoutList(); };
  $("#layout-edit").onclick = () => { dialog.close(); setEditing(true); };

  const nameInput = $("#set-name");
  nameInput.value = load("chameleon-start-name", "bender");
  nameInput.oninput = () => { save("chameleon-start-name", nameInput.value.trim()); SP.greet(); };

  // background: shell wallpaper (wallpaper.sys.mjs sets --cham-wallpaper on :root) | my image | none
  const wallpaper = $(".wallpaper");
  let background = load("chameleon-start-bg-v1", { mode: "wallpaper", url: "" });
  const status = $("#bg-status");
  const preview = $("#bg-preview");
  function describeImage() {   // preview + whether the picked file actually decodes
    preview.style.backgroundImage = background.url ? `url("${background.url}")` : "";
    if (!background.url) { status.textContent = "No image chosen"; return; }
    const name = decodeURIComponent(background.url.replace(/[?#].*$/, "").split("/").pop());
    status.textContent = "Loading " + name + "…";
    const probe = new Image();
    probe.onload = () => { status.textContent = name + " · " + probe.naturalWidth + "×" + probe.naturalHeight; };
    probe.onerror = () => { status.textContent = "[!] Couldn't load " + name + " — choose another"; };
    probe.src = background.url;
  }
  function applyBackground() {
    if (background.mode === "custom" && background.url) wallpaper.style.setProperty("--cham-wallpaper", `url("${background.url}")`);
    else if (background.mode === "none") wallpaper.style.setProperty("--cham-wallpaper", "none");
    else wallpaper.style.removeProperty("--cham-wallpaper");
    const mode = background.mode === "custom" && !background.url ? "wallpaper" : background.mode;
    for (const radio of document.querySelectorAll('input[name="bg"]')) radio.checked = radio.value === mode;
  }
  function setBackground(next) {
    background = { ...background, ...next };
    save("chameleon-start-bg-v1", background);
    applyBackground();
    describeImage();
  }
  for (const radio of document.querySelectorAll('input[name="bg"]')) {
    radio.onchange = () => {
      if (radio.value === "custom" && !background.url) { send({ type: "pickBackground" }); applyBackground(); return; }
      setBackground({ mode: radio.value });
    };
  }
  $("#pick-bg").onclick = () => { status.textContent = "Choosing…"; send({ type: "pickBackground" }); };
  on("background", message => {
    if (!/^file:/.test(message.url)) { describeImage(); return; }
    setBackground({ mode: "custom", url: message.url });   // picking an image always switches to it
  });

  $("#customize").onclick = () => { drawLayoutList(); describeImage(); dialog.showModal(); };
  window.addEventListener("storage", event => {
    if (event.key === layoutKey) { layout = readLayout(); applyLayout(); }
    if (event.key === "chameleon-start-bg-v1") { background = load("chameleon-start-bg-v1", background); applyBackground(); describeImage(); }
    if (event.key === "chameleon-start-name") SP.greet();
  });

  applyLayout();
  applyBackground();
  SP.refresh();
  document.addEventListener("visibilitychange", () => { if (!document.hidden) SP.refresh(); });
})();
