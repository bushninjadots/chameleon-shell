"use strict";
// The page itself: which panel stands where, the bigger view, every button, and how often each number is asked for.
// Layout: per view four columns of panel ids plus the hidden ones. "Panels" (top right) shows, hides and sorts them;
// "Move panels" lets the pointer do it (drag a panel over another, or into a column).
(() => {
  const { $, h, ib, put, send, on, load, save, panels, state } = SP;
  const board = $("#board"), sheet = $("#sheet"), toastBox = $("#toast"), tip = $("#tip");
  const columns = [...board.querySelectorAll(".col")];

  // ---- layout -----------------------------------------------------------------------------------------------------
  const layoutKey = "chameleon-start-panels-v1";
  const defaults = {
    now: [["tabs", "downloads"], ["sites", "essentials", "browsing"], ["today", "work"], ["computer", "controls", "scratchpad"]],
    web: [["numbers", "browser"], ["ranks", "searches"], ["site", "ways"], ["when", "trackers"]],
  };
  function readLayout() {
    const stored = load(layoutKey, null), out = { hidden: Array.isArray(stored?.hidden) ? stored.hidden.filter(id => panels[id]) : load("chameleon-notes-v1", "") ? [] : ["scratchpad"] };
    for (const view of Object.keys(defaults)) {
      const seen = new Set(), known = id => panels[id]?.view === view && !seen.has(id) && seen.add(id);
      out[view] = defaults[view].map((_, c) => (Array.isArray(stored?.[view]?.[c]) ? stored[view][c] : []).filter(known));
      defaults[view].forEach((list, c) => out[view][c].push(...list.filter(known)));   // a new panel joins its usual column
    }
    return out;
  }
  let layout = readLayout(), view = load("chameleon-start-view", "now") === "web" ? "web" : "now", big = null, moving = false;
  state.period = ["Today", "Week", "Month"].find(p => p === load("chameleon-start-period", "Week")) ?? "Week";
  state.metric = ["Time", "Pages", "Trackers", "Storage"].find(m => m === load("chameleon-start-metric", "Time")) ?? "Time";

  const boxes = new Map();
  function boxOf(id) {
    if (!boxes.has(id)) {
      const box = Object.assign(document.createElement("section"), { className: "p", id: "panel-" + id });
      box.dataset.panel = id;
      boxes.set(id, box);
    }
    return boxes.get(id);
  }
  const shownIn = column => column.filter(id => !layout.hidden.includes(id));
  function arrange() {
    document.body.classList.toggle("moving", moving);
    $("#done").hidden = !moving;
    for (const button of document.querySelectorAll("#strip [data-view]")) button.setAttribute("aria-pressed", String(button.dataset.view === view));
    layout[view].forEach((column, c) => {
      const list = shownIn(column), grows = list.some(id => panels[id].grow);
      const wanted = list.map(boxOf);
      if (wanted.length !== columns[c].children.length || wanted.some((box, i) => columns[c].children[i] !== box)) columns[c].replaceChildren(...wanted);
      list.forEach((id, i) => boxOf(id).classList.toggle("grow", grows ? !!panels[id].grow : i === list.length - 1));
    });
    const wide = innerWidth > 1180 && !moving, widths = [1.02, 1.12, 1.12, 1.1], used = widths.filter((_, c) => columns[c].children.length);
    board.classList.toggle("few", wide && used.length < 4);
    board.style.gridTemplateColumns = wide && used.length < 4 && used.length ? used.map(w => w + "fr").join(" ") : "";
  }
  const head = (id, open) => {
    const p = panels[id], note = p.note();
    return h`<div class="hd"><h2>${open || p.plain ? p.title : h`<button type="button" data-open="${id}">${p.title}${SP.ic("open")}</button>`}</h2><span class="${!open && "r"}">${note}</span>${open && ib("close", "Close", h`data-do="shut"`, "r")}</div>`;
  };
  const failed = id => error => { console.warn("Start page panel " + id + ":", error); return h`<p class="none">This panel could not be drawn.</p>`; };
  const bodyOf = (id, open) => { try { return h`${head(id, open)}${panels[id].body(open)}`; } catch (error) { return failed(id)(error); } };
  function draw(...ids) {
    for (const id of ids) {
      if (boxes.get(id)?.isConnected) put(boxes.get(id), bodyOf(id, false), forced);
      if (big === id) put(sheet, bodyOf(id, true), forced);
    }
  }
  let forced = false;
  const redraw = (...ids) => { forced = true; try { draw(...ids); } finally { forced = false; } };
  const drawAll = () => draw(...Object.keys(panels));
  function layOut() { arrange(); drawAll(); }

  // ---- the bigger view, messages ----------------------------------------------------------------------------------
  function open(id) {
    big = id;
    if (id === "today") SP.turnMonth(0);
    if (id === "options") drawOptions(); else redraw(id);
    if (!sheet.open) sheet.showModal();
    if (id === "computer") askDesk();   // the list of programs is only read while it is looked at
  }
  sheet.addEventListener("close", () => { big = null; sheet.replaceChildren(); put(sheet, ""); document.body.append(tip, toastBox); });
  sheet.addEventListener("click", event => {   // a press beside the dialog closes it
    if (event.target !== sheet) return;
    const r = sheet.getBoundingClientRect();
    if (event.clientX < r.left || event.clientX > r.right || event.clientY < r.top || event.clientY > r.bottom) sheet.close();
  });
  let toastTimer = 0, undo = null;
  function toast(text, back) {
    undo = back ?? null;
    toastBox.replaceChildren(text, ...(back ? [Object.assign(document.createElement("button"), { type: "button", textContent: "Undo" })] : []));
    if (back) toastBox.lastChild.dataset.do = "undo";
    (sheet.open ? sheet.parentNode : document.body).append(toastBox);
    if (toastBox.showPopover) { toastBox.popover = "manual"; if (toastBox.matches(":popover-open")) toastBox.hidePopover(); toastBox.showPopover(); }   // above an open dialog
    toastBox.classList.add("on");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(hideToast, 5000);
  }
  function hideToast() { toastBox.classList.remove("on"); if (toastBox.popover && toastBox.matches(":popover-open")) toastBox.hidePopover(); }

  // ---- asking for numbers -----------------------------------------------------------------------------------------
  const last = {};
  const due = (what, ms) => { const now = Date.now(); if (now - (last[what] ?? 0) < ms) return false; last[what] = now; return true; };
  const askTabs = () => { last.tabs = Date.now(); send({ type: "overview", icons: Object.keys(SP.icons) }); };
  const askDesk = () => { last.desk = Date.now(); send({ type: "desk", ...SP.songState(), list: big === "computer" }); };
  const askStats = () => { last.stats = Date.now(); send({ type: "statistics", period: state.period }); if (state.pick) send({ type: "site", site: state.pick }); };
  function poll() {
    if (document.hidden) return;
    SP.greet();
    SP.tickMusic();
    if (SP.asked.key && SP.asked.until < Date.now()) { SP.asked.key = ""; drawAll(); }
    if (due("desk", 3000)) askDesk();
    if (state.desk === null && due("player", 2000)) send({ type: "player" });
    if (due("tabs", state.overview?.downloads.some(d => d.state === "running") ? 1500 : 5000)) askTabs();
    if (view === "now") {
      if (due("week", 300000)) send({ type: "statistics", period: "Week" });
      if (due("ai", 300000)) send({ type: "aiUsage" });
      if (due("essentials", 30000)) send({ type: "essentials" });
    } else {
      if (due("stats", 60000)) askStats();
      if (due("about", 15000)) send({ type: "about" });
    }
  }

  on("overview", message => {
    const first = !state.overview;
    state.overview = message.state;
    for (const tab of message.state.tabs) if (tab.icon) SP.icons[SP.hostOf(tab.url)] = tab.icon;
    draw("tabs", "downloads", "browsing");
    SP.drawQuick();
    if (first) SP.greet();
  });
  on("acted", askTabs);
  on("statistics", message => {
    const s = message.state;
    if (!s) { state.stats ??= null; draw("numbers", "ranks", "searches", "ways", "when", "trackers"); return; }
    if (s.period === "Week") { state.week = s; save("chameleon-start-week", { ranks: { Pages: s.ranks.Pages }, names: s.names }); draw("sites"); }
    if (s.period !== state.period) return;
    state.stats = s;
    if (view === "web" && !state.pick) pick((s.ranks[state.metric][0] ?? s.ranks.Pages[0])?.[0]);
    draw("numbers", "browser", "ranks", "searches", "site", "ways", "when", "trackers");
  });
  on("site", message => { if (message.state?.site === state.pick) { state.site = message.state; draw("site"); } });
  on("about", message => { state.about = message.state; draw("browser"); });
  on("cleared", message => { toast(`${SP.siteName(state.site?.title, message.site)} is cleared`); askStats(); });
  on("top", message => { state.topSites = message.sites ?? []; save("chameleon-top-sites-v1", state.topSites); draw("sites"); });
  on("essentials", message => { SP.bridged = true; state.essentials = message.list ?? []; save("chameleon-essentials-v1", state.essentials); draw("essentials"); });
  on("aiUsage", message => { state.ai = { usage: message.usage, web: message.web }; save("chameleon-ai-usage-v1", state.ai); draw("work"); });

  // a switch shows its new state at once; answers that are still on their way do not turn it back
  const held = {};
  on("desk", message => {
    const d = message.state;
    if (d && !d.controls) { setTimeout(askDesk, 400); return; }   // the shell has just begun to look
    if (d) {
      for (const [name, hold] of Object.entries(held)) if (hold.until > Date.now()) d.controls[name] = hold.value; else delete held[name];
      SP.setPlayer(d.player, d.lyrics);
    }
    const known = !!state.desk;
    state.desk = d ?? null;
    if (!d && known) SP.setPlayer({ none: true });
    draw("today", "work", "computer", "controls", "weather");
    SP.drawSky();
  });
  const slow = {};
  SP.act = (name, value = "") => send({ type: "deskAct", name, value: String(value) });
  function setControl(name, value) {
    if (!state.desk) return;
    held[name] = { value, until: Date.now() + 6000 };
    state.desk.controls[name] = value;
    if (typeof value === "boolean") { SP.act(name, value ? "1" : "0"); return; }
    clearTimeout(slow[name]);   // a slider sends where it stopped, and at most ten steps a second on the way
    const wait = Math.max(0, (slow[name + "At"] ?? 0) + 100 - Date.now());
    slow[name] = setTimeout(() => { slow[name + "At"] = Date.now(); SP.act(name, value); }, wait);
  }
  on("deskActed", message => {
    const error = message.error?.startsWith("ERR: ") ? message.error.slice(5) : message.error ? "" : "Chameleon Shell isn't answering";
    if (error) { toast(error.charAt(0).toUpperCase() + error.slice(1)); delete held[message.name]; }
    if (!["volume", "brightness"].includes(message.name)) setTimeout(askDesk, 250);
  });

  // ---- buttons ----------------------------------------------------------------------------------------------------
  function pick(site) {
    if (!site) return;
    state.pick = site;
    send({ type: "site", site });
    draw("ranks", "site");
  }
  const tabOf = id => state.overview?.tabs.find(tab => String(tab.id) === id);
  const act = (name, value = "") => send({ type: "act", name, value });
  const actions = {
    tab: value => act("select", value),
    mute: value => { const tab = tabOf(value); if (tab) { tab.muted = !tab.muted; draw("tabs"); } act("mute", value); },
    sleep: value => {
      const tab = tabOf(value);
      if (!tab) return;
      toast(`${tab.title} is asleep, ${SP.size(tab.memory)} freed`);
      tab.asleep = true; tab.memory = 0;
      draw("tabs"); SP.drawQuick(); act("sleep", value);
    },
    close: value => {
      const tab = tabOf(value);
      if (!tab) return;
      state.overview.tabs = state.overview.tabs.filter(t => t !== tab);
      draw("tabs"); SP.drawQuick(); act("close", value);
      toast("Closed " + tab.title, () => act("undoClose", tab.url));
    },
    sleepOld: () => {
      const old = state.overview?.tabs.filter(t => !t.asleep && !t.sound && t.used < Date.now() - 2 * 3600000) ?? [];
      if (!old.length) { toast("No tab has been unused that long"); return; }
      toast(`${old.length} ${old.length === 1 ? "tab sleeps" : "tabs sleep"}, ${SP.size(old.reduce((sum, t) => sum + t.memory, 0))} freed`);
      act("sleepOld");
    },
    reopen: value => act("reopen", value), download: value => act("download", value),
    search: query => send({ type: "search", query }),
    update: () => SP.act("update"), end: value => SP.act("end", value), clearSite: site => send({ type: "clearSite", site }),
    month: value => { SP.turnMonth(Number(value)); redraw("today"); },
    shut: () => sheet.close(), undo: () => { undo?.(); hideToast(); },
    options: () => open("options"),
    move: () => { sheet.close(); moving = true; arrange(); }, reset: () => { localStorage.removeItem(layoutKey); layout = readLayout(); layOut(); drawOptions(); },
    pickImage: () => { background.status = "Choosing"; drawOptions(); send({ type: "pickBackground" }); },
  };
  document.addEventListener("click", event => {
    if (moving && event.target.closest(".p")) { event.preventDefault(); return; }
    const link = event.target.closest("a[data-essential]");
    if (link && SP.bridged && !event.ctrlKey && !event.shiftKey && !event.metaKey) {   // go to the Essential's own tab
      event.preventDefault();
      send({ type: "focusEssential", url: link.href, index: Number(link.dataset.essential) });
      return;
    }
    const button = event.target.closest("button");
    if (!button) return;
    const d = button.dataset;
    if ("sure" in d) {
      const key = d.do + " " + d.value;
      if (SP.asked.key !== key || SP.asked.until < Date.now()) { SP.asked = { key, until: Date.now() + 5000 }; setTimeout(drawAll); return; }
      SP.asked.key = "";
    }
    if (d.do) actions[d.do]?.(d.value);
    else if (d.open) open(d.open);
    else if (d.view) { view = d.view; save("chameleon-start-view", view); moving = false; layOut(); last.stats = view === "web" ? 0 : last.stats; poll(); }
    else if (d.choose === "period") { state.period = d.value; save("chameleon-start-period", d.value); state.stats = d.value === "Week" && state.week?.totals ? state.week : undefined; askStats(); redraw("numbers", "browser", "ranks", "searches", "site", "ways", "when", "trackers"); }
    else if (d.choose === "metric") { state.metric = d.value; save("chameleon-start-metric", d.value); redraw("ranks"); }
    else if (d.site) { pick(d.site); if (big || innerWidth <= 760) open("site"); }
    else if (d.switch) { setControl(d.switch, button.getAttribute("aria-pressed") !== "true"); setTimeout(() => draw("controls")); }
    else if (d.music) SP.music(d.music);
    else if (d.shift) shift(d.shift, d.to);
    else if (button.id === "customize") open("options");
    else if (button.id === "done") { moving = false; arrange(); }
  });
  document.addEventListener("submit", event => {
    if (event.target.dataset.form !== "note") return;
    event.preventDefault();
    const field = event.target.querySelector("input"), text = field.value.trim();
    if (!text) return;
    field.value = "";
    SP.act("note", text);
  });
  document.addEventListener("input", event => {
    const { slide } = event.target.dataset ?? {};
    if (slide) { event.target.nextElementSibling.textContent = event.target.value + "%"; setControl(slide, Number(event.target.value)); }
    if (event.target.dataset?.field === "name") { save("chameleon-start-name", event.target.value.trim()); SP.greet(); }
  });
  document.addEventListener("change", event => {
    const d = event.target.dataset ?? {};
    if (d.note) { const note = state.desk?.notes.find(n => n.id === d.note); if (note) note.done = event.target.checked; SP.act("tick", d.note); }
    if (d.show) { layout.hidden = event.target.checked ? layout.hidden.filter(id => id !== d.show) : [...layout.hidden, d.show]; keepLayout(); }
    if (d.background) {
      if (d.background === "custom" && !background.url) { drawOptions(); actions.pickImage(); } else setBackground({ mode: d.background });
    }
  });
  document.addEventListener("keydown", event => {
    if (event.key === "Escape" && moving) { moving = false; arrange(); return; }
    if (event.altKey && /^[1-9]$/.test(event.key) && !event.target.closest?.("textarea")) {
      const site = SP.sitesShown()[Number(event.key) - 1];
      if (site) { event.preventDefault(); location.href = site.url; }
    }
  });

  // ---- moving panels ----------------------------------------------------------------------------------------------
  function keepLayout() { save(layoutKey, layout); arrange(); drawAll(); if (big === "options") drawOptions(); }
  function shift(id, to) {
    const all = layout[view], c = all.findIndex(column => column.includes(id)), i = all[c].indexOf(id);
    if (to === "up" || to === "down") all[c].splice(Math.max(0, i + (to === "up" ? -1 : 1)), 0, all[c].splice(i, 1)[0]);
    else { const next = c + (to === "left" ? -1 : 1); if (!all[next]) return; all[c].splice(i, 1); all[next].splice(Math.min(i, all[next].length), 0, id); }
    keepLayout();
  }
  board.addEventListener("pointerdown", event => {
    const box = moving && event.button === 0 && event.target.closest(".p");
    if (!box) return;
    event.preventDefault();
    const id = box.dataset.panel;
    box.classList.add("lifted");
    const move = e => {
      const at = document.elementFromPoint(e.clientX, e.clientY), column = at?.closest(".col"), other = at?.closest(".p");
      if (!column || other === box) return;
      const all = layout[view], to = all[columns.indexOf(column)], before = JSON.stringify(all);
      for (const list of all) if (list.includes(id)) list.splice(list.indexOf(id), 1);
      const r = other?.getBoundingClientRect();
      to.splice(other ? to.indexOf(other.dataset.panel) + (e.clientY > r.top + r.height / 2 ? 1 : 0) : to.length, 0, id);
      if (JSON.stringify(all) !== before) { arrange(); drawAll(); }
    };
    const end = () => { removeEventListener("pointermove", move); removeEventListener("pointerup", end); removeEventListener("pointercancel", end); box.classList.remove("lifted"); keepLayout(); };
    addEventListener("pointermove", move); addEventListener("pointerup", end); addEventListener("pointercancel", end);
  });

  // ---- the Panels dialog: what stands where, name, background -----------------------------------------------------
  const background = { status: "", ...load("chameleon-start-bg-v1", { mode: "wallpaper", url: "" }) };
  const imageName = () => { try { return decodeURIComponent(background.url.replace(/[?#].*$/, "").split("/").pop()); } catch { return "your image"; } };
  function drawOptions() {
    if (big !== "options") return;
    const mode = background.mode === "custom" && !background.url ? "wallpaper" : background.mode;
    const place = (id, i, c, column) => h`<li><label class="chk"><input type="checkbox" data-show="${id}" ${!layout.hidden.includes(id) && h`checked`}><span>${panels[id].title}</span></label>
      <span class="mv">${[["up", "up", i > 0], ["down", "down", i < column.length - 1], ["back", "left", c > 0], ["open", "right", c < 3]].map(([icon, to, can]) =>
        ib(icon, `Move ${panels[id].title} ${to}`, h`data-shift="${id}" data-to="${to}" ${!can && h`disabled`}`))}</span></li>`;
    put(sheet, h`<div class="hd"><h2>Panels</h2><span>${view === "now" ? "Overview" : "Web statistics"}</span>${ib("close", "Close", h`data-do="shut"`, "r")}</div>
      <div class="places">${layout[view].map((column, c) => h`<ol aria-label="Column ${c + 1}">${column.map((id, i) => place(id, i, c, column))}</ol>`)}</div>
      <div class="acts"><button type="button" class="bt" data-do="move">Move them by hand</button><button type="button" class="bt" data-do="reset">Back to the usual places</button></div>
      <div class="two gap"><div><h3>Your name</h3><input class="field" data-field="name" maxlength="40" aria-label="Your name" placeholder="For the greeting" value="${load("chameleon-start-name", null) ?? state.overview?.user ?? ""}"></div>
      <div><h3>Picture at the top</h3>${[["wallpaper", "The desktop's wallpaper"], ["custom", "My own image"], ["none", "None"]].map(([id, name]) =>
        h`<label class="chk plain"><input type="radio" name="background" data-background="${id}" ${mode === id && h`checked`}><span class="tx">${name}${id === "custom" && background.url && ", " + imageName()}</span></label>`)}
        <div class="row"><button type="button" class="bt" data-do="pickImage">Choose an image</button><span class="so tx">${background.status}</span></div></div></div>`, true);
  }
  function applyBackground() {
    const picture = $(".wallpaper").style;
    if (background.mode === "custom" && background.url) picture.setProperty("--cham-wallpaper", `url("${background.url}")`);
    else if (background.mode === "none") picture.setProperty("--cham-wallpaper", "none");
    else picture.removeProperty("--cham-wallpaper");
  }
  function setBackground(next) {
    Object.assign(background, next, { status: "" });
    save("chameleon-start-bg-v1", { mode: background.mode, url: background.url });
    applyBackground();
    drawOptions();
    if (background.mode !== "custom") return;
    const probe = new Image();
    probe.onerror = () => { background.status = "That image could not be loaded"; drawOptions(); };
    probe.src = background.url;
  }
  on("background", message => {   // choosing an image also switches to it
    if (/^file:/.test(message.url)) setBackground({ mode: "custom", url: message.url }); else { background.status = ""; drawOptions(); }
  });

  // ---- the words under the pointer --------------------------------------------------------------------------------
  function point(event) {
    const chart = event.target.closest?.("[data-line], [data-bar]");
    let text = "";
    if (chart?.dataset.line) {
      const label = SP.labels[chart.dataset.line], r = chart.getBoundingClientRect();
      text = label?.(Math.max(0, Math.min(label.count - 1, Math.round((event.clientX - r.left) / r.width * (label.count - 1)))));
    } else if (chart) { const [name, i] = chart.dataset.bar.split(","); text = SP.labels[name]?.(Number(i)); }
    tip.style.display = text ? "block" : "none";
    if (!text) return;
    (sheet.open ? sheet : document.body).append(tip);
    tip.textContent = text;
    const half = tip.offsetWidth / 2 + 6;
    tip.style.left = Math.max(half, Math.min(innerWidth - half, event.clientX)) + "px";
    tip.style.top = event.clientY + "px";
  }
  document.addEventListener("pointermove", point);
  document.addEventListener("pointerdown", point);

  // ---- start ------------------------------------------------------------------------------------------------------
  window.addEventListener("storage", event => {   // another start page changed something
    if (event.key === layoutKey) { layout = readLayout(); layOut(); }
    if (event.key === "chameleon-start-bg-v1") { Object.assign(background, load("chameleon-start-bg-v1", {})); applyBackground(); }
    if (event.key === "chameleon-start-name") SP.greet();
    if (event.key === "chameleon-notes-v1") draw("scratchpad");
  });
  addEventListener("resize", layOut);
  state.week = load("chameleon-start-week", null);   // yesterday's answers, until the new ones are there
  state.topSites = load("chameleon-top-sites-v1", []);
  state.essentials = load("chameleon-essentials-v1", []);
  state.ai = load("chameleon-ai-usage-v1", null);
  applyBackground();
  layOut();
  SP.drawMusic(); SP.drawSky(); SP.greet();
  if (!state.week) send({ type: "top" });
  poll();
  setTimeout(() => send({ type: "essentials" }), 3000);   // again once Zen has restored its Essentials (start page at launch)
  setInterval(poll, 500);
  document.addEventListener("visibilitychange", poll);
})();
