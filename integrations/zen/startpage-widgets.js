"use strict";
// The picture across the top: clock, greeting, recent tabs under the search box, the song with its words, the weather.
(() => {
  const { $, h, ic, ib, put, line, fav, load, send, state } = SP;

  // ---- clock and greeting -----------------------------------------------------------------------------------------
  const timeFormat = new Intl.DateTimeFormat(undefined, { hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  const dateFormat = new Intl.DateTimeFormat(undefined, { weekday: "long", month: "long", day: "numeric" });
  SP.greet = () => {
    const now = new Date(), hour = now.getHours(), sunset = state.desk?.weather.daily[0]?.sunset;
    const part = hour < 5 ? "Up late" : hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening";
    const name = (load("chameleon-start-name", null) ?? state.overview?.user ?? "").trim();
    const sun = sunset && new Date(sunset) > now ? `. Sunset ${timeFormat.format(new Date(sunset))}` : "";
    $("#greeting").textContent = part + (name ? ", " + name : "") + sun;
    $("#clock").textContent = timeFormat.format(now);
    $("#clock").dateTime = now.toISOString();
    $("#date").textContent = dateFormat.format(now);
  };

  // ---- recent tabs ------------------------------------------------------------------------------------------------
  SP.drawQuick = () => {
    const tabs = (state.overview?.tabs ?? []).filter(tab => !tab.sound).sort((a, b) => a.asleep - b.asleep || b.used - a.used).slice(0, 5);
    put($("#quick"), h`${tabs.map(tab => h`<button type="button" data-do="tab" data-value="${tab.id}" title="${tab.title}">${fav(SP.icons[SP.hostOf(tab.url)], SP.bareHost(tab.url), 16)}<span class="tx">${tab.title}</span></button>`)}`);
  };

  // ---- music: from the shell, or playerctl when it is not running -------------------------------------------------
  let player = null, at = 0, picture = { key: null, src: "" }, words = { song: "", lines: [] };
  SP.songState = () => ({ song: words.song, art: picture.key });
  SP.setPlayer = (next, lyrics) => {
    if (!next) return;
    if (next.picture !== undefined) picture = { key: next.art, src: next.picture };
    if (lyrics) words = { song: next.song, lines: lyrics };
    else if (next.song !== words.song) words = { song: "", lines: [] };
    player = next; at = Date.now();
    SP.drawMusic();
  };
  SP.on("player", message => {   // the fallback answer: the picture itself stands in `art`
    if (state.desk) return;
    const s = message.state;
    SP.setPlayer({ ...s, picture: s.art, art: s.art, next: true, previous: true, seek: false, song: "", nudge: 0 });
  });
  const position = () => Math.min(player.length || Infinity, player.position + (player.playing ? (Date.now() - at) / 1000 : 0));
  SP.drawMusic = () => {
    const p = player, box = $("#music");
    if (!p || p.none) {
      put(box, h`<div class="mu"><div class="cov">${ic("note")}</div><div><p class="big">${p ? "Nothing playing" : ""}</p><p class="so">${p?.available === false ? "Install playerctl to see your music here." : p ? "Start a song and it shows up here." : ""}</p></div></div>`);
      return;
    }
    put(box, h`<div class="mu"><div class="cov">${picture.src ? h`<img alt="" src="${picture.src}" data-or="">` : ic("note")}</div><div>
      <p class="big tx" title="${p.title}">${p.title || "Unknown song"}</p><p class="so tx">${[p.artist, p.album].filter(Boolean).join(", ")}</p><p id="words" class="tx"></p>
      <div class="trk" id="seek" ${p.seek && h`role="slider" tabindex="0" aria-label="Position in the song" aria-valuemin="0" aria-valuemax="${Math.round(p.length)}"`}></div>
      <div class="row"><div class="mb">${ib("previous", "Previous song", h`data-music="previous" ${!p.previous && h`disabled`}`)}${ib(p.playing ? "pause" : "play", p.playing ? "Pause" : "Play", h`data-music="toggle"`, "pl")}${ib("next", "Next song", h`data-music="next" ${!p.next && h`disabled`}`)}</div>
      <span class="so r" id="when-in-song"></span></div></div></div>`);
    SP.tickMusic();
  };
  let pulling = null;   // where the pointer holds the song
  SP.tickMusic = () => {
    const bar = $("#seek");
    if (!bar || !player || player.none) return;
    const now = pulling ?? position(), line = words.lines.findLast(l => l.t <= now - player.nudge);
    $("#words").textContent = line?.text ?? "";
    bar.style.setProperty("--v", (player.length ? now / player.length * 100 : 0).toFixed(2) + "%");
    if (player.seek) { bar.setAttribute("aria-valuenow", Math.round(now)); bar.setAttribute("aria-valuetext", SP.clock(now)); }
    $("#when-in-song").textContent = player.length ? `${SP.clock(now)} of ${SP.clock(player.length)}` : SP.clock(now);
  };
  const seekTo = seconds => {
    player.position = Math.max(0, Math.min(player.length, seconds)); at = Date.now();
    SP.act("seek", player.position.toFixed(2));
    SP.tickMusic();
  };
  $("#music").addEventListener("pointerdown", event => {
    const bar = event.target.closest("#seek");
    if (!bar || !player?.seek || !player.length) return;
    const place = e => { const r = bar.getBoundingClientRect(); pulling = Math.max(0, Math.min(1, (e.clientX - r.left) / r.width)) * player.length; SP.tickMusic(); };
    const end = e => {
      removeEventListener("pointermove", place); removeEventListener("pointerup", end); removeEventListener("pointercancel", end);
      const to = pulling; pulling = null;
      if (e.type === "pointerup") seekTo(to);
    };
    place(event);
    addEventListener("pointermove", place); addEventListener("pointerup", end); addEventListener("pointercancel", end);
  });
  $("#music").addEventListener("keydown", event => {
    const step = { ArrowLeft: -5, ArrowDown: -5, ArrowRight: 5, ArrowUp: 5 }[event.key];
    if (event.target.id === "seek" && step) { event.preventDefault(); seekTo(position() + step); }
  });
  SP.music = command => {
    if (command === "toggle" && player) { player.position = position(); at = Date.now(); player.playing = !player.playing; SP.drawMusic(); }
    if (state.desk) SP.act(command); else send({ type: "playerCommand", command: command === "toggle" ? "play-pause" : command });
  };

  // ---- weather ----------------------------------------------------------------------------------------------------
  const degrees = t => Math.round(t) + "°", hourOf = time => Number(time.slice(11, 13)) + ":00";
  function temperatures(name, hourly) {
    const list = hourly.map(x => x.temp), low = Math.min(...list), high = Math.max(...list);
    return line(name, list, low - 2, high + 1, i => `${hourOf(hourly[i].time)}, ${degrees(list[i])}, rain ${hourly[i].pop ?? 0}%`);
  }
  SP.drawSky = () => {
    const w = state.desk?.weather;
    if (!w?.ok) {
      put($("#sky"), h`<p class="big">Weather</p><p class="so">${state.desk === null ? "Comes from Chameleon Shell, which isn't answering." : w?.error || "One moment"}</p>`);
      return;
    }
    const wet = w.hourly.findIndex(x => (x.pop ?? 0) >= 40);
    put($("#sky"), h`<div class="row"><button type="button" class="big" data-open="weather">${degrees(w.now.temp)}, ${w.word.toLowerCase()}</button><span class="so r">${wet < 0 ? "No rain in sight" : wet === 0 ? "Rain is likely now" : "Rain from " + hourOf(w.hourly[wet].time)}</span></div>
      <div class="curve">${temperatures("sky", w.hourly)}</div><div class="ax">${w.hourly.filter((_, i) => i % 3 === 0).map(x => h`<span>${hourOf(x.time)}<br><b>${degrees(x.temp)}</b></span>`)}</div>`);
  };
  SP.panels.weather = {
    get title() { return "Weather" + (state.desk?.weather.place ? " in " + state.desk.weather.place : ""); }, note: () => "",
    body: () => {
      const w = state.desk?.weather;
      if (!w?.ok) return h`<p class="none">${w?.error || "One moment"}</p>`;
      const unit = w.units === "imperial" ? "mph" : "km/h", today = w.daily[0] ?? {};
      return h`<div class="st gap"><span><b>${degrees(w.now.temp)}</b><span class="so">${w.word.toLowerCase()}</span></span><span><b>${degrees(w.now.feels)}</b><span class="so">feels like</span></span>
        <span><b>${Math.round(w.now.wind)} ${unit}</b><span class="so">wind</span></span><span><b>${Math.round(w.now.humidity)}%</b><span class="so">humidity</span></span>
        ${today.sunrise && h`<span><b>${today.sunrise.slice(11, 16)}</b><span class="so">sunrise</span></span><span><b>${today.sunset.slice(11, 16)}</b><span class="so">sunset</span></span>`}</div>
        <div class="curve tall">${temperatures("skyBig", w.hourly)}</div><div class="ax">${w.hourly.filter((_, i) => i % 2 === 0).map(x => h`<span>${hourOf(x.time)}<br>${degrees(x.temp)}<br>${x.pop ?? 0}%</span>`)}</div>
        <p class="so">The last line is the chance of rain.</p>
        <div class="gap">${w.daily.map((d, i) => h`<div class="row"><span class="weekday">${i ? SP.day(d.date, { weekday: "long" }) : "Today"}</span><span class="tx">${d.word}</span><span class="so">Rain ${d.pop ?? 0}%</span><span class="so amount">${degrees(d.min)}</span><span class="amount">${degrees(d.max)}</span></div>`)}</div>`;
    },
  };
})();
