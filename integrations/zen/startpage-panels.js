"use strict";
// The panels of the Overview: Open tabs, Downloads, Most visited, Essentials, Browsing today, Today, Work, Computer,
// Controls, Scratchpad. A panel is { title, view, grow, note(), body(open) }; open = the bigger view in the dialog.
// The data arrives in SP.state (startpage.js asks for it): overview, desk (the shell), week (statistics), ai, essentials.
SP.panels = {};
(() => {
  const { h, ic, ib, fav, line, bars, share, size, num, span, state, load, save, sure } = SP;
  const panel = (id, definition) => { SP.panels[id] = { view: "now", note: () => "", ...definition }; };
  const none = text => h`<p class="none">${text}</p>`;
  const wait = "One moment";
  // what the shell knows, or the words that say why there is nothing
  const desk = draw => !state.desk ? none(state.desk === undefined ? wait : "Chameleon Shell isn't answering. Start or restart it to see this.") : draw(state.desk);

  // ---- tabs, downloads --------------------------------------------------------------------------------------------
  const tabRow = tab => {
    const value = h`data-value="${tab.id}"`;
    return h`<li class="row ${tab.asleep && "off"}">${fav(SP.icons[SP.hostOf(tab.url)], SP.bareHost(tab.url))}<button type="button" class="tx" data-do="tab" ${value} title="${tab.title}">${tab.title}</button>
      ${(tab.sound || tab.muted) && ib(tab.muted ? "mute" : "sound", tab.muted ? "Unmute" : "Mute", h`data-do="mute" ${value}`)}
      <span class="so">${tab.asleep ? "Asleep" : tab.memory ? size(tab.memory) : ""}</span>
      ${!tab.asleep && ib("moon", "Put to sleep", h`data-do="sleep" ${value}`)}${ib("close", "Close tab", h`data-do="close" ${value}`)}</li>`;
  };
  const rowsThatFit = () => innerWidth <= 1180 ? 9 : Math.max(6, Math.floor((innerHeight - 470 - 32 * Math.min(3, state.overview.downloads.length)) / 32));
  panel("tabs", {
    title: "Open tabs", grow: true,
    note: () => state.overview && `${state.overview.tabs.length} ${state.overview.tabs.length === 1 ? "tab" : "tabs"}, ${size(state.overview.tabs.reduce((sum, tab) => sum + tab.memory, 0))}`,
    body(open) {
      if (!state.overview) return none(wait);
      const { tabs } = state.overview, most = open ? tabs.length : rowsThatFit();
      const list = open ? tabs : [...tabs].sort((a, b) => b.sound - a.sound || a.asleep - b.asleep || b.memory - a.memory).slice(0, most);
      return h`${tabs.length ? h`<ul>${list.map(tabRow)}</ul>` : none("No page is open.")}<div class="acts">
        <button type="button" class="bt" data-do="sleepOld">Sleep tabs unused for 2 h</button>
        ${tabs.length > list.length && h`<button type="button" class="bt" data-open="tabs">Show all ${tabs.length}</button>`}</div>`;
    },
  });
  const downloadWords = d => d.state === "running" || d.state === "paused" ? `${size(d.got)} of ${size(d.size)}` : d.state === "failed" ? "Failed" : d.state === "stopped" ? "Stopped" : `${size(d.size)}, ${SP.ago(d.when).toLowerCase()}`;
  panel("downloads", {
    title: "Downloads",
    note: () => { const speed = state.overview?.downloads.reduce((sum, d) => sum + d.speed, 0); return speed ? size(speed) + "/s" : ""; },
    body(open) {
      if (!state.overview) return none(wait);
      const list = state.overview.downloads.slice(0, open ? 8 : 3);
      return list.length ? list.map(d => {
        const value = h`data-do="download" data-value="${d.id}"`;
        const button = { running: d.resumes ? ["pause", "Pause"] : ["close", "Cancel the download"], paused: ["play", "Continue"], stopped: ["play", "Start again"], failed: ["play", "Try again"], done: ["folder", "Show in its folder"] }[d.state];
        return h`<div class="row"><span class="tx" title="${d.name}">${d.name}</span><span class="so">${downloadWords(d)}</span>${ib(button[0], button[1], value)}</div>
          ${(d.state === "running" || d.state === "paused") && d.size > 0 && h`<div class="trk" data-css="--v:${(d.got / d.size * 100).toFixed(1)}%"></div>`}`;
      }) : none("Nothing downloaded yet.");
    },
  });

  // ---- sites ------------------------------------------------------------------------------------------------------
  SP.sitesShown = () => {   // this week's sites; the long-term list until that answer is there
    const { week, topSites } = state;
    if (!week?.ranks.Pages.length) return topSites.map(s => ({ url: s.url, name: SP.siteName(s.title, s.host), icon: s.icon, visits: s.visits, last: 0 }));
    return week.ranks.Pages.map(([site, visits]) => ({ ...week.names[site], name: SP.siteName(week.names[site].title, site), visits }));
  };
  panel("sites", {
    title: "Most visited", note: () => state.week?.ranks.Pages.length ? "Visits this week" : "Visits",
    body(open) {
      const list = SP.sitesShown().slice(0, open ? 14 : 8);
      return list.length ? h`<div class="sites">${list.map((s, i) => h`<a class="site" href="${s.url}" title="${i < 9 ? `Alt+${i + 1}` : s.name}">${fav(s.icon, s.name, 28)}
        <span class="tx"><b>${s.name}</b>${s.last > 0 && h`<span class="so">${SP.ago(s.last)}</span>`}</span><span>${num(s.visits)}</span></a>`)}</div>` : none("Sites you visit show up here.");
    },
  });
  panel("essentials", {
    title: "Essentials",
    body: open => state.essentials.length ? open ? h`<div class="sites">${state.essentials.map((e, i) => essential(e, i, true))}</div>` : h`<div class="icons">${state.essentials.map((e, i) => essential(e, i))}</div>`
      : none("Pin sites to Zen Essentials and they show up here."),
  });
  function essential(e, index, named) {
    const name = SP.siteName(e.title, SP.bareHost(e.url));
    return h`<a class="${named && "site"}" href="${e.url}" data-essential="${index}" title="${name}" aria-label="${name}">${fav(e.icon, name, 28)}${named && h`<span class="tx"><b>${name}</b></span>`}</a>`;
  }

  panel("browsing", {
    title: "Browsing today", grow: true, note: () => "Pages opened each hour",
    body(open) {
      const today = state.overview?.today, hour = new Date().getHours();
      if (!state.overview) return none(wait);
      const closed = state.overview.closed.slice(0, open ? 6 : 2);
      return h`${today && h`${bars(open ? "hoursBig" : "hours", today.hours.map((n, i) => i > hour ? today.usual[i] : n), open ? 170 : 84,
        i => `${i}:00, ${i > hour ? "usually " + Math.round(today.usual[i]) : num(today.hours[i])} pages`, i => i > hour)}
        <div class="ax"><span>0:00</span><span>6:00</span><span>12:00</span><span>18:00</span><span>23:00</span></div>
        <p class="so">Grey bars show a usual day.</p>
        <div class="st"><span><b>${num(today.pages)}</b><span class="so">pages</span></span>${today.blocked !== null && h`<span><b>${num(today.blocked)}</b><span class="so">trackers blocked</span></span>`}
        <span><b>${span(today.minutes)}</b><span class="so">looking at pages</span></span></div>`}
        ${closed.length > 0 && h`<div class="${!open && "spare"}"><h3>Closed recently</h3>${closed.map(tab => h`<div class="row"><span class="tx" title="${tab.title}">${tab.title || tab.url}</span><button type="button" class="bt" data-do="reopen" data-value="${tab.id}">Open again</button></div>`)}</div>`}`;
    },
  });

  // ---- the day ----------------------------------------------------------------------------------------------------
  const nextEvent = list => list.find(e => !e.allDay && e.start * 1000 > Date.now());
  let month = 0;   // months away from this one, in the bigger view
  SP.turnMonth = step => { month = step ? month + step : 0; };
  function calendar() {
    const now = new Date(), first = new Date(now.getFullYear(), now.getMonth() + month, 1);
    const names = [...Array(7)].map((_, i) => new Date(2024, 0, 1 + i).toLocaleDateString(undefined, { weekday: "short" }));   // Monday first
    const days = new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate();
    return h`<div class="row"><h3 class="tx">${first.toLocaleDateString(undefined, { month: "long", year: "numeric" })}</h3>
      ${month !== 0 && h`<button type="button" class="bt" data-do="month" data-value="0">Today</button>`}${ib("back", "Previous month", h`data-do="month" data-value="-1"`)}${ib("open", "Next month", h`data-do="month" data-value="1"`)}</div>
      <div class="cal">${names.map(n => h`<span class="so">${n}</span>`)}${Array((first.getDay() + 6) % 7).fill(h`<span></span>`)}
      ${Array.from({ length: days }, (_, i) => h`<span class="${month === 0 && i + 1 === now.getDate() && "now"}">${i + 1}</span>`)}</div>`;
  }
  const events = d => {
    if (!d.agenda.file) return none("No calendar is chosen in the Control Center.");
    if (d.agenda.error) return none(d.agenda.error);
    const next = nextEvent(d.agenda.events);
    return d.agenda.events.length ? d.agenda.events.map(e => h`<div class="ev ${e === next ? "next" : !e.allDay && e.start * 1000 < Date.now() && "off"}"><span>${e.allDay ? "All day" : e.time}</span><span>${e.title}</span></div>`) : none("Nothing planned today.");
  };
  const todos = (d, open) => {
    const list = d.notes.filter(n => n.todo);
    return h`<h3>Notes</h3>${(open ? list : list.slice(0, 5)).map(n => h`<label class="chk"><input type="checkbox" data-note="${n.id}" ${n.done && h`checked`}><span class="tx" title="${n.text}">${n.text}</span></label>`)}
      ${open && d.notes.filter(n => !n.todo).map(n => h`<p class="row"><span class="tx" title="${n.text}">${n.text}</span></p>`)}
      <form data-form="note"><input class="field" data-field="note" placeholder="Add a note" aria-label="Add a note" maxlength="500"></form>`;
  };
  panel("today", {
    title: "Today", note: () => { const next = state.desk && nextEvent(state.desk.agenda.events); return next ? "Next at " + next.time : ""; },
    body: open => h`${open && h`<div class="two wide"><div>${calendar()}</div><div>`}${desk(d => open ? h`<h3>Today</h3>${events(d)}${todos(d, true)}` : h`<div class="two"><div>${events(d)}</div><div>${todos(d)}</div></div>`)}${open && h`</div></div>`}`,
  });

  // ---- work -------------------------------------------------------------------------------------------------------
  const minutesOf = day => Object.values(day.tools).reduce((sum, t) => sum + (t.minutes || 0), 0);
  function github(d, open) {
    const { github: g } = d;
    if (!g.ok && !g.days.length) return none(g.message || wait);
    const weeks = open ? 26 : 12, days = g.days.slice(-(7 * (weeks - 1) + (g.days.length % 7 || 7))), chart = open ? "commitsBig" : "commits";
    SP.labels[chart] = i => `${SP.day(days[i][0], { day: "numeric", month: "short" })}, ${days[i][1]} ${days[i][1] === 1 ? "contribution" : "contributions"}`;
    return h`<div class="two wide"><div><h3>GitHub, last ${weeks} weeks</h3><div class="heat">${days.map((day, i) => h`<i data-bar="${chart},${i}" data-css="opacity:${[.13, .35, .55, .78, 1][Math.min(4, day[2])]}"></i>`)}</div></div>
      <div class="st"><span><b>${num(g.week)}</b><span class="so">this week</span></span><span><b>${num(g.prs)}</b><span class="so">open pull requests</span></span><span><b>${num(g.streak)}</b><span class="so">days in a row</span></span></div></div>`;
  }
  function ai(open) {
    const usage = state.ai?.usage;
    if (!usage?.days?.length) return none(state.ai ? "No AI tool has been used here." : wait);
    const today = usage.days.at(-1), web = state.ai.web?.[today.date] || 0, past = usage.days.slice(0, -1).map(minutesOf), usual = past.reduce((a, b) => a + b, 0) / (past.length || 1);
    const tools = usage.tools.map(name => [name, today.tools[name]?.minutes || 0, today.tools[name]]);
    return h`<h3>AI tools today</h3><div class="two wide"><div>${share(tools.map(([name, n]) => [name, n, n ? span(n) : "0 min"]))}</div>
      <div>${bars(open ? "aiWeekBig" : "aiWeek", usage.days.map(minutesOf), open ? 100 : 70, i => `${SP.day(usage.days[i].date, { weekday: "long" })}, ${span(minutesOf(usage.days[i]))}`)}
      <div class="ax"><span>${SP.day(usage.days[0].date, { weekday: "long" })}</span><span>Today</span></div></div></div>
      ${open && h`<p class="so">${span(minutesOf(today))} in all today, usually ${span(usual)}. ${web} ${web === 1 ? "visit" : "visits"} to AI chats on the web.</p>
        <h3>Today by hour</h3>${bars("aiHours", usage.hours, 80, i => `${i}:00, ${span(usage.hours[i])}`)}<div class="ax"><span>0:00</span><span>12:00</span><span>23:00</span></div>
        <h3>Sessions and tokens today</h3>${SP.facts(tools.filter(t => t[2]).map(([name, , t]) => [name, `${t.sessions} ${t.sessions === 1 ? "session" : "sessions"}${t.tokens ? ", " + SP.fmtCount(t.tokens) + " tokens" : ""}`]))}`}`;
  }
  panel("work", { title: "Work", grow: true, body: open => h`${desk(d => github(d, open))}${ai(open)}` });

  // ---- the computer -----------------------------------------------------------------------------------------------
  const speed = bytes => bytes >= 1e6 ? (bytes / 1048576).toFixed(1) + " MB/s" : Math.round(bytes / 1024) + " KB/s";
  const percent = v => Math.round(v * 100) + "%";
  function meters(s, open) {
    const last = list => list.at(-1) ?? 0, gb = v => (v * s.total).toFixed(1) + " GB";
    const past = (list, words) => i => `${words(list[i])}, ${Math.round((list.length - 1 - i) * s.every)} s ago`;
    const show = [["cpu", "Processor", s.cpu, percent, 1, s.temp ? s.temp + " °C" : ""], ["mem", "Memory", s.mem, gb, 1, `of ${Math.round(s.total)} GB`],
      ["rx", "Download", s.rx, speed, Math.max(1e5, ...s.rx), speed(s.tx) + " up"]];
    if (s.gpu.length) show.splice(1, 0, ["gpu", "Graphics", s.gpu, percent, 1, ""]);
    return h`<div class="met">${show.map(([id, name, list, words, top, aside]) => h`<div><p class="so"><span>${name}</span><span class="so">${aside}</span></p><b>${words(last(list))}</b><div class="spark">${line(id + (open ? "Big" : ""), list, 0, top, past(list, words))}</div></div>`)}</div>`;
  }
  function programs(d) {
    const p = d.programs;
    if (!p) return none(wait);
    return h`${p.error && none(p.error)}${p.rows.map(r => h`<div class="row"><span class="tx">${r.name}</span><span class="so">${r.cpu.toFixed(0)}%</span><span class="so amount">${size(r.mb * 1048576)}</span>${r.keep ? h`<span class="so">Needed</span>` : sure("End", "End it?", "end", r.pid + ":" + r.id)}</div>`)}`;
  }
  panel("computer", {
    title: "Computer",
    body: open => desk(d => {
      const s = d.stats, [used, all] = s.disk, disk = h`<div class="row t"><span class="so">Drive</span><div class="trk" data-css="--v:${(used / (all || 1) * 100).toFixed(1)}%"></div><span class="so">${size(all - used)} free</span></div>`;
      if (!open) return h`${meters(s)}<div>${s.top.slice(0, 3).map(p => h`<div class="row t"><span class="tx">${p.name}</span><span class="so">${Math.round(p.cpu)}%</span><span class="so amount">${size(p.mem / 100 * s.total * 1073741824)}</span></div>`)}</div>${disk}`;
      return h`${meters(s, true)}${disk}<h3>Programs</h3>${programs(d)}<h3>Cores</h3><div class="cores">${s.cores.map((c, i) => h`<div><span class="so">${i + 1}: ${percent(c)}</span><div class="trk" data-css="--v:${percent(c)}"></div></div>`)}</div>`;
    }),
  });

  panel("controls", {
    title: "Controls", plain: true,
    body: () => desk(d => {
      const c = d.controls, updates = d.updates;
      const switches = [["wifi", "wifi", "Wi-Fi", c.wifiName || (c.wired ? "On a cable" : "")], c.bt !== null && ["bt", "bt", "Bluetooth", c.btName], ["dnd", "bell", "Do not disturb", ""],
        ["night", "moon", "Night light", ""], ["awake", "cup", "Keep awake", ""], c.mic !== null && ["mic", "mic", "Microphone", ""]].filter(Boolean);
      const sliders = [c.volume !== null && ["volume", "sound", "Volume"], c.brightness !== null && ["brightness", "sun", "Brightness"]].filter(Boolean);
      return h`<div class="sw">${switches.map(([id, icon, name, more]) => h`<button type="button" data-switch="${id}" aria-pressed="${String(!!c[id])}">${ic(icon)}<span>${name}</span>${more && h`<span class="so2">${more}</span>`}</button>`)}</div>
        ${sliders.map(([id, icon, name]) => h`<label class="sl">${ic(icon)}<input type="range" data-slide="${id}" aria-label="${name}" min="0" max="100" value="${c[id]}"><output>${c[id]}%</output></label>`)}
        ${c.error && none(c.error)}
        ${updates.known && h`<div class="row"><span class="tx">${updates.count ? `${updates.count} ${updates.count === 1 ? "update" : "updates"} waiting` : "Everything is up to date"}</span>${updates.count > 0 && h`<button type="button" class="bt" data-do="update" ${updates.busy && h`disabled`}>${updates.busy ? "Updating" : "Update now"}</button>`}</div>`}`;
    }),
  });

  panel("scratchpad", {   // free text, kept in this browser only
    title: "Scratchpad", grow: true, note: () => "Saved as you type",
    body: () => h`<textarea class="field" data-field="scratchpad" aria-label="Scratchpad" placeholder="Write something down" spellcheck="true">${load("chameleon-notes-v1", "")}</textarea>`,
  });
  addEventListener("input", event => { if (event.target.dataset?.field === "scratchpad") save("chameleon-notes-v1", event.target.value); });
})();
