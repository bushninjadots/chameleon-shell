"use strict";
// Widgets: greeting + clock + calendar, Essentials, Most visited, Now playing, AI wellbeing, Notes.
(() => {
  const { $, send, on, load, save } = SP;

  // ---- greeting, clock, calendar ----------------------------------------------------------------------------------
  const timeFormat = new Intl.DateTimeFormat(undefined, { hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  const dateFormat = new Intl.DateTimeFormat(undefined, { weekday: "long", month: "long", day: "numeric" });
  const monthFormat = new Intl.DateTimeFormat(undefined, { month: "long", year: "numeric" });
  const dayNames = [...Array(7)].map((_, i) => new Intl.DateTimeFormat(undefined, { weekday: "narrow" }).format(new Date(2024, 0, 1 + i)));
  SP.greet = () => {
    const h = new Date().getHours();
    const part = h < 5 ? "Up late" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening";
    const name = (load("chameleon-start-name", "bender") || "").trim();
    $("#greeting").textContent = name ? part + ", " + name : part;
  };
  function tick() {
    const now = new Date();
    const day = 1 + (Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()) - Date.UTC(now.getFullYear(), 0, 1)) / 86400000;
    $("#hm").textContent = timeFormat.format(now);
    $("#ss").textContent = String(now.getSeconds()).padStart(2, "0");
    $("#clock").dateTime = now.toISOString();
    $("#date").textContent = dateFormat.format(now) + " ▾";
    $("#stamp").textContent = "DAY " + String(day).padStart(3, "0") + " / " + now.getFullYear();
    if (now.getSeconds() === 0) SP.greet();
  }
  tick();
  SP.greet();
  setInterval(tick, 1000);

  const calendar = $("#calendar");
  const dateButton = $("#date");
  let shownMonth = new Date();
  function drawCalendar() {
    const year = shownMonth.getFullYear(), month = shownMonth.getMonth();
    $("#cal-title").textContent = monthFormat.format(shownMonth);
    const grid = $("#cal-grid");
    grid.replaceChildren(...dayNames.map(n => Object.assign(document.createElement("span"), { className: "dow", textContent: n })));
    const offset = (new Date(year, month, 1).getDay() + 6) % 7;   // Monday first
    const days = new Date(year, month + 1, 0).getDate();
    const today = new Date();
    for (let i = 0; i < offset; i++) grid.append(document.createElement("span"));
    for (let d = 1; d <= days; d++) {
      const cell = document.createElement("span");
      cell.className = "day";
      cell.textContent = d;
      const date = new Date(year, month, d);
      if (date.toDateString() === today.toDateString()) { cell.classList.add("today"); cell.setAttribute("aria-current", "date"); }
      if (date.getDay() === 0 || date.getDay() === 6) cell.classList.add("weekend");
      grid.append(cell);
    }
  }
  function toggleCalendar(open = calendar.hidden) {
    calendar.hidden = !open;
    dateButton.setAttribute("aria-expanded", String(open));
    if (open) { shownMonth = new Date(); drawCalendar(); }
  }
  dateButton.onclick = () => toggleCalendar();
  $("#cal-prev").onclick = () => { shownMonth = new Date(shownMonth.getFullYear(), shownMonth.getMonth() - 1, 1); drawCalendar(); };
  $("#cal-next").onclick = () => { shownMonth = new Date(shownMonth.getFullYear(), shownMonth.getMonth() + 1, 1); drawCalendar(); };
  $("#cal-today").onclick = () => { shownMonth = new Date(); drawCalendar(); };
  document.addEventListener("click", event => { if (!calendar.hidden && !event.target.closest(".date-wrap")) toggleCalendar(false); });
  document.addEventListener("keydown", event => { if (event.key === "Escape" && !calendar.hidden) { toggleCalendar(false); dateButton.focus(); } });

  // ---- Essentials (Zen pinned essentials, mirrored) ---------------------------------------------------------------
  const essentials = $("#essentials");
  const viewButton = $("#view");
  SP.state.essentials = load("chameleon-essentials-v1", []);
  function setView(iconsOnly) {
    essentials.classList.toggle("icons", iconsOnly);
    viewButton.setAttribute("aria-pressed", String(iconsOnly));
    viewButton.textContent = iconsOnly ? "NAMES" : "ICONS";
    viewButton.title = iconsOnly ? "Show names" : "Show icons only";
  }
  function drawEssentials() {
    const list = SP.state.essentials;
    essentials.replaceChildren(...list.map((e, index) => {
      const host = SP.bareHost(e.url);
      const name = e.title ? SP.siteName(e.title, host) : host;
      const item = document.createElement("li");
      const link = SP.tile({ href: e.url, name, host, icon: e.icon });
      link.title = name;
      link.addEventListener("click", event => {   // switch to the essential tab instead of loading it here
        if (event.button !== 0 || event.ctrlKey || event.shiftKey || event.metaKey) return;
        event.preventDefault();
        if (!SP.bridged) { location.href = e.url; return; }
        send({ type: "focusEssential", url: e.url, index });
      });
      item.append(link);
      return item;
    }));
    $("#essentials-empty").hidden = list.length > 0;
  }
  viewButton.onclick = () => {
    const iconsOnly = !essentials.classList.contains("icons");
    save("chameleon-essentials-view", iconsOnly ? "icons" : "names");
    setView(iconsOnly);
  };
  on("essentials", message => {
    SP.bridged = true;
    SP.state.essentials = message.list ?? [];
    save("chameleon-essentials-v1", SP.state.essentials);
    drawEssentials();
  });
  setView(load("chameleon-essentials-view", "names") === "icons");
  setTimeout(() => send({ type: "essentials" }), 3000);   // again once Zen has restored its Essentials (start page at launch)
  drawEssentials();

  // ---- Most visited -----------------------------------------------------------------------------------------------
  const frequent = $("#frequent");
  SP.state.topSites = load("chameleon-top-sites-v1", []);
  function drawFrequent() {
    const sites = SP.state.topSites.slice(0, 10);
    const most = Math.max(1, ...sites.map(s => s.visits || 0));
    frequent.replaceChildren(...sites.map((site, index) => {
      const item = document.createElement("li");
      item.append(SP.tile({ href: site.url, name: SP.siteName(site.title, site.host), host: site.host, icon: site.icon, index,
        share: Math.max(4, Math.round(100 * Math.sqrt((site.visits || 0) / most))) }));
      return item;
    }));
    $("#frequent-empty").hidden = sites.length > 0;
  }
  on("top", message => {
    SP.bridged = true;
    SP.state.topSites = message.sites ?? [];
    save("chameleon-top-sites-v1", SP.state.topSites);
    drawFrequent();
  });
  document.addEventListener("keydown", event => {
    if (!event.altKey || !/^[1-9]$/.test(event.key) || event.target.closest?.("textarea") || !SP.shown("frequent")) return;
    const site = SP.state.topSites[Number(event.key) - 1];
    if (site) { event.preventDefault(); location.href = site.url; }
  });
  drawFrequent();

  // ---- Now playing (playerctl via the bridge) ---------------------------------------------------------------------
  let player = null, playerAt = 0;
  const clockText = s => { s = Math.max(0, Math.round(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); };
  function drawPlayer() {
    const p = player;
    const none = !p || p.none;
    $("#track-title").textContent = none ? (p && !p.available ? "playerctl is not installed" : "Nothing playing") : (p.title || "Unknown track");
    $("#track-artist").textContent = none ? "" : [p.artist, p.album].filter(Boolean).join(" — ");
    $("#player-name").textContent = none ? "" : (p.name || "").toUpperCase();
    $("#play").classList.toggle("playing", !!p?.playing);
    $("#play").setAttribute("aria-label", p?.playing ? "Pause" : "Play");
    document.querySelectorAll(".controls button").forEach(b => { b.disabled = none; });
    const art = $("#art");
    const src = none ? "" : p.art || "";
    if (art.dataset.src !== src) {
      art.dataset.src = src;
      art.replaceChildren();
      if (src) { const img = document.createElement("img"); img.alt = ""; img.onerror = () => { img.remove(); art.append("♪"); }; img.src = src; art.append(img); }
      else art.append("♪");
    }
    updateProgress();
  }
  function updateProgress() {
    const p = player;
    if (!p || p.none || !p.length) { $("#progress-fill").style.width = "0%"; $("#time-pos").textContent = ""; $("#time-len").textContent = ""; return; }
    const pos = Math.min(p.length, p.position + (p.playing ? (Date.now() - playerAt) / 1000 : 0));
    $("#progress-fill").style.width = (100 * pos / p.length).toFixed(2) + "%";
    $("#time-pos").textContent = clockText(pos);
    $("#time-len").textContent = clockText(p.length);
  }
  on("player", message => { SP.bridged = true; player = message.state; playerAt = Date.now(); drawPlayer(); });
  document.querySelectorAll(".controls button").forEach(button => {
    button.onclick = () => send({ type: "playerCommand", command: button.dataset.cmd });
  });
  setInterval(() => { if (SP.shown("player")) send({ type: "player" }); }, 2000);
  setInterval(() => { if (player?.playing && SP.shown("player")) updateProgress(); }, 500);
  drawPlayer();

  // ---- AI wellbeing -----------------------------------------------------------------------------------------------
  const toolVar = ["--cham-primary", "--cham-secondary", "--cham-tertiary", "--cham-muted", "--cham-primary-container"];
  function drawAI({ usage, web }) {
    if (!usage?.days?.length) { $("#ai-total").textContent = "—"; $("#ai-nudge").textContent = "No AI usage data found."; return; }
    const tools = usage.tools;
    const days = usage.days;
    const today = days[days.length - 1];
    const minutes = d => tools.reduce((sum, t) => sum + (d.tools[t]?.minutes || 0), 0);
    const total = minutes(today);
    const past = days.slice(0, -1).map(minutes);
    const avg = past.length ? past.reduce((a, b) => a + b, 0) / past.length : 0;
    $("#ai-total").textContent = SP.fmtDuration(total);
    $("#ai-delta").textContent = avg ? (total >= avg ? "+" : "−") + Math.abs(Math.round(100 * (total - avg) / avg)) + "% vs 7-day avg (" + SP.fmtDuration(avg) + ")" : "";
    const hour = new Date().getHours();
    const recent = usage.hours.slice(Math.max(0, hour - 2), hour + 1).reduce((a, b) => a + b, 0);
    $("#ai-nudge").textContent = hour < 5 && usage.hours[hour] > 5 ? "It's late — the work will still be there tomorrow."
      : recent > 150 ? "Three busy hours straight. A short break helps."
      : total > 360 ? "Long AI day. Consider stepping away for a bit."
      : total === 0 ? "No AI sessions yet today." : "Pace looks fine.";
    const webToday = web?.[today.date] || 0;
    $("#ai-tools").replaceChildren(...tools.map((tool, i) => {
      const t = today.tools[tool] || { minutes: 0, sessions: 0, tokens: 0 };
      const li = document.createElement("li");
      li.style.setProperty("--c", `var(${toolVar[i % toolVar.length]})`);
      li.style.setProperty("--w", (total ? 100 * t.minutes / Math.max(...tools.map(x => today.tools[x]?.minutes || 0)) : 0).toFixed(1) + "%");
      const name = Object.assign(document.createElement("span"), { className: "name", textContent: tool });
      const val = Object.assign(document.createElement("span"), { className: "val", textContent: SP.fmtDuration(t.minutes) });
      const sub = Object.assign(document.createElement("span"), { className: "sub",
        textContent: t.sessions + (t.sessions === 1 ? " session" : " sessions") + (t.tokens ? " · " + SP.fmtCount(t.tokens) + " tok" : "") });
      const bar = Object.assign(document.createElement("span"), { className: "bar" });
      li.append(name, val, sub, bar);
      return li;
    }), Object.assign(document.createElement("li"), { className: "web", textContent: "Web AI chats · " + webToday + (webToday === 1 ? " visit" : " visits") + " today" }));
    const most = Math.max(1, ...days.map(minutes));
    const week = $("#ai-week");
    week.replaceChildren(...days.map((d, di) => {
      const col = document.createElement("span");
      col.className = "col" + (di === days.length - 1 ? " now" : "");
      col.title = d.date + " · " + SP.fmtDuration(minutes(d));
      tools.forEach((tool, i) => {
        const seg = document.createElement("span");
        seg.style.height = (100 * (d.tools[tool]?.minutes || 0) / most).toFixed(1) + "%";
        seg.style.background = `var(${toolVar[i % toolVar.length]})`;
        col.append(seg);
      });
      const label = Object.assign(document.createElement("i"), { textContent: new Date(d.date + "T12:00").toLocaleDateString(undefined, { weekday: "narrow" }) });
      col.append(label);
      return col;
    }));
    week.setAttribute("aria-label", "Active AI minutes per day, last 7 days: " + days.map(d => SP.fmtDuration(minutes(d))).join(", "));
    const hours = $("#ai-hours");
    const peak = Math.max(1, ...usage.hours);
    hours.replaceChildren(...usage.hours.map((m, h) => {
      const cell = document.createElement("span");
      cell.style.setProperty("--a", (m / peak).toFixed(2));
      cell.title = String(h).padStart(2, "0") + ":00 · " + SP.fmtDuration(m);
      if (h === hour) cell.className = "now";
      return cell;
    }));
    hours.setAttribute("aria-label", "Active AI minutes per hour today");
    $("#ai-updated").textContent = "UPDATED " + timeFormat.format(new Date(usage.generated * 1000));
  }
  on("aiUsage", message => { SP.bridged = true; save("chameleon-ai-usage-v1", message); drawAI(message); });
  const cachedAI = load("chameleon-ai-usage-v1", null);
  if (cachedAI) drawAI(cachedAI);
  setInterval(() => { if (SP.shown("ai")) send({ type: "aiUsage" }); }, 5 * 60000);

  // ---- Notes ------------------------------------------------------------------------------------------------------
  const notes = $("#notes");
  const notesState = $("#notes-state");
  notes.value = load("chameleon-notes-v1", "");
  let noteTimer = 0;
  const countWords = () => { const n = notes.value.trim() ? notes.value.trim().split(/\s+/).length : 0; return n + (n === 1 ? " WORD" : " WORDS"); };
  notesState.textContent = countWords();
  notes.addEventListener("input", () => {
    notesState.textContent = "SAVING…";
    clearTimeout(noteTimer);
    noteTimer = setTimeout(() => { save("chameleon-notes-v1", notes.value); notesState.textContent = "SAVED · " + countWords(); }, 400);
  });
  window.addEventListener("storage", event => {
    if (event.key === "chameleon-notes-v1" && document.activeElement !== notes) notes.value = load("chameleon-notes-v1", "");
  });

  SP.refresh = () => {
    send({ type: "top" });
    send({ type: "essentials" });
    if (SP.shown("player")) send({ type: "player" });
    if (SP.shown("ai")) send({ type: "aiUsage" });
  };
})();
