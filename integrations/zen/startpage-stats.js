"use strict";
// The panels of Web statistics: Your browsing, The browser itself, Sites, Searches, One site, How you get to a page,
// When you browse, Trackers blocked. Numbers: startpage-browser.sys.mjs (SP.state.stats, .site, .about).
(() => {
  const { h, fav, line, bars, share, facts, size, num, span, state, sure } = SP;
  const panel = (id, definition) => { SP.panels[id] = { view: "web", note: () => "", ...definition }; };
  const none = text => h`<p class="none">${text}</p>`;
  const stats = draw => state.stats ? draw(state.stats) : none(state.stats === undefined ? "Counting" : "Zen could not read its history.");
  const choice = (name, list, now) => h`<div class="seg" role="group">${list.map(x => h`<button type="button" data-choose="${name}" data-value="${x}" aria-pressed="${String(x === now)}">${x}</button>`)}</div>`;
  const nameOf = (s, site) => SP.siteName(s.names[site]?.title, site);
  const before = { Today: "yesterday by this time", Week: "the 7 days before", Month: "the month before" };
  const spell = { Today: "today", Week: "in the last 7 days", Month: "in the last month" };
  const change = ([now, old]) => {
    if (!old) return now ? "None before" : "";
    const d = Math.round((now - old) / old * 100);
    return d ? `${num(Math.abs(d))}% ${d > 0 ? "more" : "less"}` : "The same";
  };

  panel("numbers", {
    title: "Your browsing", plain: true, note: () => state.stats?.compare ? "Compared with " + before[state.period] : "",
    body: () => h`${choice("period", ["Today", "Week", "Month"], state.period)}${stats(s => {
      const t = s.totals;
      return h`<div class="nums">${[["Time on pages", span, t.time], ["Pages opened", num, t.pages], ["Sites visited", num, t.sites], ["Searches", num, t.searches],
        ["Trackers blocked", num, t.trackers], ["New sites", num, t.fresh]].map(([name, words, pair]) =>
        h`<div><span class="so">${name}</span><b>${words(pair[0])}</b>${s.compare && pair[1] !== null && h`<span class="so">${change(pair)}</span>`}</div>`)}</div>`;
    })}`,
  });

  panel("browser", {
    title: "The browser itself", grow: true, note: () => state.about ? `${state.about.name} ${state.about.version}` : "",
    body(open) {
      const a = state.about;
      if (!a) return none("Counting");
      const past = a.history, top = Math.max(...past.map(p => p[1]), 1), hours = past.length ? (Date.now() - past[0][0]) / 3600000 : 0;
      const months = state.stats ? (Date.now() - state.stats.since) / (30.4 * 86400000) : 0;
      return h`<div class="row"><span class="tx">Memory in use</span><b>${size(a.memory)}</b></div>
        ${past.length > 2 && h`<div class="spark ${open && "tall"}">${line(open ? "memoryBig" : "memory", past.map(p => p[1]), 0, top, i => `${new Date(past[i][0]).toLocaleTimeString(undefined, { hour: "2-digit", minute: "2-digit" })}, ${size(past[i][1])}`)}</div>
          <div class="ax"><span>${hours < 1 ? Math.round(hours * 60) + " min ago" : Math.round(hours) + " h ago"}</span><span>Now</span></div>`}
        ${facts([["Tabs opened and closed today", `${num(a.opened)} and ${num(a.closed)}`], ["Longest unused tab", SP.ago(Date.now() - a.unused).replace(" ago", "")],
          a.start > 0 && ["Started in", (a.start / 1000).toFixed(1) + " s"], state.stats && ["Bookmarks", num(state.stats.bookmarks)],
          months > 0 && ["Saved history", months < 1.5 ? num(Math.max(1, months * 30.4)) + " days" : num(months) + " months"],
          ["Add-ons", a.addons ? `${a.addons}, using ${size(a.addonMemory)}` : "None"]].filter(Boolean))}`;
    },
  });

  const words = { Time: span, Pages: num, Trackers: num, Storage: size };
  panel("ranks", {
    title: "Sites", grow: true, note: () => "Tap one for its own numbers",
    body: open => h`${choice("metric", Object.keys(words), state.metric)}${stats(s => {
      const list = s.ranks[state.metric].slice(0, open || innerHeight > 860 ? 14 : 11), most = list[0]?.[1] || 1;
      if (!list.length) return none(state.metric === "Trackers" ? `Zen does not keep trackers per site, so the start page counts them itself since ${new Date(s.trackersSince).toLocaleDateString()}.` : "Nothing here yet.");
      return h`<div class="ranks">${list.map(([site, n]) => h`<button type="button" class="sb" data-site="${site}" aria-pressed="${String(site === state.pick)}">${fav(s.names[site]?.icon, nameOf(s, site), 22)}
        <span class="tx">${nameOf(s, site)}</span><span><i data-css="--v:${(n / most * 100).toFixed(1)}%"></i></span><span>${words[state.metric](n)}</span></button>`)}</div>`;
    })}`,
  });

  panel("searches", {
    title: "Searches", note: () => state.stats ? num(state.stats.totals.searches[0]) : "",
    body: open => stats(s => s.searches.length ? s.searches.slice(0, open ? 12 : 3).map(([text, n]) =>
      h`<div class="row t"><button type="button" class="tx" data-do="search" data-value="${text}">${text}</button><span class="so">${n === 1 ? "Once" : num(n) + " times"}</span></div>`) : none(`No search ${spell[state.period]}.`)),
  });

  panel("site", {
    title: "One site", grow: true,
    body(open) {
      if (!state.pick) return none(state.stats ? "Tap a site to see its numbers." : "Counting");
      const x = state.site?.site === state.pick ? state.site : null;
      if (!x) return none("Counting");
      const name = SP.siteName(x.title, x.site), pages = x.top.slice(0, open ? 5 : 3), s = state.stats;
      const of = metric => s?.ranks[metric].find(([site]) => site === x.site)?.[1] ?? 0, time = of("Time"), opened = of("Pages");
      return h`<div class="row who">${fav(x.icon, name, 40)}<span class="tx"><b class="big">${name}</b><br><span class="so">Last opened: ${SP.ago(x.last).toLowerCase()}</span></span><a class="bt" href="${x.url}">Open</a></div>
        <div class="st"><span><b>${span(time)}</b><span class="so">${spell[state.period]}</span></span><span><b>${num(opened)}</b><span class="so">pages</span></span>
        ${opened > 0 && h`<span><b>${(time / opened).toFixed(1)} min</b><span class="so">a page</span></span>`}</div>
        <div class="gap">${bars(open ? "siteBig" : "siteDays", x.days.map(d => d[1]), open ? 130 : 64, i => `${SP.day(x.days[i][0], { day: "numeric", month: "short" })}, ${span(x.days[i][1])}`)}</div>
        <div class="ax"><span>${SP.day(x.days[0][0], { day: "numeric", month: "short" })}</span><span>Minutes each day</span><span>Today</span></div>
        ${facts([["Trackers blocked, last 5 weeks", num(x.trackers)], ["Stored on this computer", size(x.bytes)], ["Cookies", num(x.cookies)], ["May use", x.may.join(", ") || "Nothing special"]])}
        ${pages.length > 0 && h`<h3>Pages you open most</h3>${pages.map(p => h`<div class="row t"><a class="tx" href="${p.url}" title="${p.title || p.url}">${p.title || p.url}</a><span class="so">${num(p.n)}</span></div>`)}`}
        ${(x.bytes > 0 || x.cookies > 0) && h`<div class="acts">${sure(`Clear its ${x.bytes ? size(x.bytes) : "cookies"}`, "This signs you out there. Clear it?", "clearSite", x.site)}</div>`}`;
    },
  });

  const ways = { link: "A link on a page", search: "Search", typed: "Typed or suggested", bookmark: "Bookmark" };
  panel("ways", {
    title: "How you get to a page",
    body: () => stats(s => {
      const all = Object.values(s.ways).reduce((a, b) => a + b, 0);
      return all ? share(Object.entries(ways).map(([id, name]) => [name, s.ways[id] ?? 0, Math.round((s.ways[id] ?? 0) / all * 100) + "%"]).sort((a, b) => b[1] - a[1]), 150) : none(`No page opened ${spell[state.period]}.`);
    }),
  });

  panel("when", {
    title: "When you browse", note: () => "Usual week",
    body: () => stats(s => {
      const days = [...Array(7)].map((_, i) => new Date(2024, 0, 1 + i)), most = Math.max(...s.when) || 1;
      SP.labels.week = i => `${days[Math.floor(i / 24)].toLocaleDateString(undefined, { weekday: "long" })} ${i % 24}:00, about ${Math.round(s.when[i])} min`;
      return h`<div class="wk">${days.map((day, d) => h`<span class="so">${day.toLocaleDateString(undefined, { weekday: "short" })}</span>${Array.from({ length: 24 }, (_, hour) =>
        h`<i data-bar="week,${d * 24 + hour}" data-css="opacity:${(.1 + s.when[d * 24 + hour] / most * .9).toFixed(2)}"></i>`)}`)}</div>
        <div class="ax"><span>0:00</span><span>6:00</span><span>12:00</span><span>18:00</span><span>23:00</span></div>`;
    }),
  });

  // nsITrackingDBService: the numbers Firefox gives each kind
  const kinds = [["Ads and measuring", 1], ["Social buttons", 5], ["Cookies across sites", 2, 0, 7], ["Device fingerprinting", 4, 6], ["Coin mining", 3]];
  panel("trackers", {
    title: "Trackers blocked", grow: true, note: () => "Last 7 days",
    body: open => stats(s => {
      const list = s.keys.map(key => s.week.days[key] ?? 0), all = Object.values(s.week.kinds).reduce((a, b) => a + b, 0);
      const parts = kinds.map(([name, ...ids]) => [name, ids.reduce((sum, id) => sum + (s.week.kinds[id] ?? 0), 0)]).filter(p => p[1]).sort((a, b) => b[1] - a[1]);
      return h`${bars(open ? "trackersBig" : "trackers", list, open || innerHeight > 860 ? 150 : 60, i => `${i === 6 ? "Today" : SP.day(s.keys[i], { weekday: "long" })}, ${num(list[i])} blocked`)}
        <div class="ax"><span>${SP.day(s.keys[0], { weekday: "long" })}</span><span>Today</span></div>${all ? share(parts.map(([name, n]) => [name, n, Math.round(n / all * 100) + "%"]), 150) : none("Nothing has been blocked.")}`;
    }),
  });
})();
