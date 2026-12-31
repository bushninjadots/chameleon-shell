"use strict";
// Search box + suggestions: Open tabs, Sites (history/bookmarks, via the bridge) and Search (engine suggestions).
// Keys: up/down pick, Tab completes into the box, Enter opens, Esc closes, "/" or any letter typed on the page focuses the box.
(() => {
  const { $, send, on, address, bareHost, siteName } = SP;
  const form = $("#search");
  const input = $("#query");
  const list = $("#suggestions");
  let seq = 0;
  let typed = "";
  let results = { places: [], phrases: [], engine: "" };
  let options = [];
  let active = -1;
  let debounce = 0;

  const go = option => {
    if (!option) return;
    if (option.kind === "tab") { send({ type: "act", name: "select", value: option.id }); input.value = typed = ""; close(); }
    else if (option.kind === "url") location.href = option.value;
    else send({ type: "search", query: option.value });
  };
  const submitText = text => {
    const query = text.trim();
    if (!query) return;
    const url = address(query);
    if (url) location.href = url.href;
    else send({ type: "search", query });
  };

  function highlight(target, text, query) {
    const lower = text.toLowerCase();
    let at = -1, word = "";
    for (const w of query.toLowerCase().split(/\s+/).filter(Boolean)) {
      const i = lower.indexOf(w);
      if (i >= 0 && (at < 0 || i < at)) { at = i; word = w; }
    }
    if (at < 0) { target.append(text); return; }
    const mark = document.createElement("mark");
    mark.textContent = text.slice(at, at + word.length);
    target.append(text.slice(0, at), mark, text.slice(at + word.length));
  }

  function localPlaces(query) {   // until (or without) the bridge answers
    const q = query.toLowerCase();
    const pool = [
      ...SP.state.essentials.map(e => ({ url: e.url, title: e.title, host: bareHost(e.url), icon: e.icon })),
      ...SP.state.topSites.map(s => ({ url: s.url, title: siteName(s.title, s.host), host: s.host, icon: s.icon })),
    ];
    const seen = new Set();
    return pool.filter(p => (p.host.includes(q) || (p.title || "").toLowerCase().includes(q)) && !seen.has(p.host) && seen.add(p.host)).slice(0, 5);
  }

  const shortURL = url => url.replace(/^https?:\/\/(www\.)?/, "").replace(/\/$/, "");

  function render() {
    const query = typed.trim();
    options = [];
    list.replaceChildren();
    if (!query) { close(); return; }
    const url = address(query);
    const group = label => {
      const li = document.createElement("li");
      li.className = "group"; li.setAttribute("role", "presentation"); li.textContent = label;
      list.append(li);
    };
    const add = (option, glyph, label, aside, tag) => {
      const index = options.length;
      const li = document.createElement("li");
      li.setAttribute("role", "option"); li.id = "opt-" + index; li.setAttribute("aria-selected", "false");
      const g = glyph?.startsWith("data:") || glyph?.startsWith("https:") ? SP.icon(glyph, label, "glyph") : Object.assign(document.createElement("span"), { className: "glyph", textContent: glyph });
      const l = document.createElement("span"); l.className = "label";
      if (tag) l.append(Object.assign(document.createElement("span"), { className: "tag", textContent: tag }));
      highlight(l, label, query);
      const a = document.createElement("span"); a.className = "aside"; a.textContent = aside;
      li.append(g, l, a);
      li.addEventListener("mousedown", event => event.preventDefault());
      li.addEventListener("click", () => go(options[index]));
      li.addEventListener("mousemove", () => { if (active !== index) select(index, false); });
      options.push(option);
      list.append(li);
    };
    if (url) add({ kind: "url", value: url.href }, "→", shortURL(url.href), "Open");
    const words = query.toLowerCase().split(/\s+/);
    const tabs = (SP.state.overview?.tabs ?? []).filter(tab => words.every(w => (tab.title + " " + tab.url).toLowerCase().includes(w))).slice(0, 3);
    if (tabs.length) group("Open tabs");
    for (const tab of tabs) add({ kind: "tab", id: String(tab.id), value: tab.url }, SP.icons[SP.hostOf(tab.url)] || "◇", tab.title, "Go to tab");
    const places = (results.places.length ? results.places : localPlaces(query))
      .filter(p => !url || shortURL(p.url) !== shortURL(url.href)).slice(0, 5);
    if (places.length) group("Sites");
    for (const p of places) {
      add({ kind: "url", value: p.url, fill: shortURL(p.url) }, p.icon || "◇", p.title || p.host, shortURL(p.url), p.bookmarked ? "Bookmark" : "");
    }
    group(results.engine ? "Search with " + results.engine : "Search");
    add({ kind: "search", value: query }, "⌕", query, "Enter");
    for (const phrase of results.phrases.slice(0, 5)) add({ kind: "search", value: phrase, fill: phrase }, "⌕", phrase, "");
    list.hidden = false;
    form.classList.add("open");
    input.setAttribute("aria-expanded", "true");
    select(url ? 0 : -1, false);
  }

  function select(index, fill = true) {
    active = index;
    list.querySelectorAll('[role="option"]').forEach((li, i) => li.setAttribute("aria-selected", String(i === index)));
    if (index >= 0) {
      input.setAttribute("aria-activedescendant", "opt-" + index);
      list.querySelector("#opt-" + index)?.scrollIntoView({ block: "nearest" });
      if (fill) input.value = options[index].fill ?? shortURL(options[index].value);
    } else {
      input.removeAttribute("aria-activedescendant");
      if (fill) input.value = typed;
    }
  }

  function close() {
    list.hidden = true;
    form.classList.remove("open");
    input.setAttribute("aria-expanded", "false");
    input.removeAttribute("aria-activedescendant");
    active = -1;
  }

  input.addEventListener("input", () => {
    typed = input.value;
    results = { places: [], phrases: [], engine: results.engine };
    render();
    clearTimeout(debounce);
    const query = typed.trim();
    if (query) debounce = setTimeout(() => send({ type: "suggest", query, seq: ++seq }), 70);
  });
  input.addEventListener("keydown", event => {
    const open = !list.hidden && options.length;
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      if (!open) { if (typed.trim()) render(); return; }
      event.preventDefault();
      const next = active + (event.key === "ArrowDown" ? 1 : -1);
      select(next < -1 ? options.length - 1 : next >= options.length ? -1 : next);
    } else if (event.key === "Tab" && open && !event.shiftKey) {
      const option = options[Math.max(0, active)];
      if (option?.fill && input.value !== option.fill) {
        event.preventDefault();
        input.value = option.fill;
        input.dispatchEvent(new Event("input"));
      }
    } else if (event.key === "Escape") {
      if (open) { event.preventDefault(); select(-1); close(); } else input.blur();
    } else if (event.key === "Enter") {
      event.preventDefault();
      if (open && active >= 0) go(options[active]);
      else submitText(input.value);
    }
  });
  input.addEventListener("focus", () => { if (typed.trim()) render(); });
  input.addEventListener("blur", () => setTimeout(close, 120));
  form.addEventListener("submit", event => { event.preventDefault(); submitText(input.value); });

  document.addEventListener("keydown", event => {   // typing anywhere on the page is searching
    if (event.target.closest?.("input, textarea, dialog, [contenteditable]") || event.ctrlKey || event.metaKey || event.altKey) return;
    if (event.key === "/") { event.preventDefault(); input.focus(); } else if (event.key.length === 1 && event.key !== " ") input.focus();
  });

  on("suggest", message => {
    if (message.seq !== seq) return;
    if (message.part === "places") results.places = message.places ?? [];
    if (message.part === "phrases") { results.phrases = message.phrases ?? []; results.engine = message.engine ?? ""; }
    if (document.activeElement !== input || input.value.trim() !== typed.trim()) return;
    const keep = active >= 0 ? options[active] : null;
    render();
    if (keep) select(options.findIndex(o => o.value === keep.value), false);
  });
})();
