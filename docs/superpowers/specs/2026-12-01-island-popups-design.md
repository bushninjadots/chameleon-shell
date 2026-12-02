# Island popups, Time popup and the media player — design

Status: agreed with the user on 2026-12-01; built 2026-12-01 (modules/island/*, services/TimeService.qml, bar module
`player`). The media drawer (TacticalIsland) is no longer opened by the clock or the visualiser; only the IPC
`drawer()` call still reaches it — retire it together with that call. Builds on the island morph
(Module.hostInfo + herdr/HerdrGeom.paths: popup and island are one outline).

## Intent
Clicking a small island should open a small popup that belongs to it, not the whole control centre.
Bento stays the full control centre and only CTRL opens it.

## Islands and their popups (each grows out of its own island, same join as Bento)
| Island | Popup |
|---|---|
| CTRL (Bento) | the full control centre (unchanged) |
| Volume | volume slider, mute, output device picker, per-app volumes (reuse modules/mixer / MixerDrawer) |
| Wi-Fi / NET | Wi-Fi on/off, nearby networks, connect + password, Bluetooth (reuse modules/connections / ConnWifiList) |
| Clock | Time popup: Calendar · Stopwatch · Timer (below) |
| Media player (new module) | now playing, transport, seek, player picker; optional integrated visualiser |
| Visualiser (existing module) | visualiser only, kept as its own module |

Volume / Wi-Fi no longer open Bento sub-views.

## Time popup (clock)
- **Calendar:** month grid, today marked. Click a day to see or add notes pinned to that date; days with notes
  show a dot. A note can carry a reminder time; at that time a normal notification fires. Notes and reminders
  persist (shell-written state, e.g. a new `time` state slice; never hand-edit state/*.json).
- **Stopwatch:** start / pause / lap / reset; while running the clock pill shows elapsed time.
- **Timer:** presets 5 / 10 / 25 min + custom; several can run; the pill shows the nearest countdown;
  a notification fires at zero.
- Zero idle cost: the pill ticks per second only while a stopwatch or timer runs; reminders use one one-shot
  timer to the next due time.

## Media player module (replaces "clock opens the media drawer")
- New bar module `media`: compact pill (track title / playing state); click opens its popup (the media part of
  today's TacticalIsland drawer: now playing, transport, seek, player picker).
- Option (module override): integrated visualiser inside the pill/popup.
- The standalone `visualizer` module stays as a separate module.
- The TacticalIsland drawer's other parts (volume/brightness/connections/link status) move to the Volume and
  Wi-Fi popups or Bento; the drawer itself is retired once nothing opens it.
- Note: `media` is currently in StateHelpers.RETIRED_MODULES (the old Media module). Pick a new key
  (e.g. `player`) or un-retire `media` deliberately.

## Open question
- Should Bento's CPU / MEM / TMP / BAT numbers (and the drawer's CPU temp) go, like the bar telemetry did?

## Rules that apply
Theme colours only; Theme.animMs; animate opacity / Translate / scale only; nothing at rest; module ceilings
(modules ≤ 350, components ≤ 250); one outline with the island (no connector lines, no necks); tests first
(pure logic in .pragma library JS with node checks: calendar/notes/reminder scheduling, timer maths).
