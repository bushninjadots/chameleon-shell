# Chameleon visual reviews and fixes

Consolidated 2026-12-02 (`chameleon-9tv`). Every commit named below was checked to be an ancestor of `main`.

## Reports — visual audit (2026-12-01)

| Area | Written findings | Evidence and implementation (all in `main`) |
|---|---|---|
| Bar shapes, borders, and colors | [Visual audit](chameleon-bar-visual-audit.md) | 20 setups with rest, edit, and Wi-Fi opened. [Archived comparisons](chameleon-visual-evidence/) (32 files) |
| Bar extender and expanding notches | [Source audit](chameleon-extender-notch-audit.md) · [Runtime review](chameleon-extender-notch-runtime.md) · [Fixes](chameleon-extender-notch-fixes.md) · [Fused notch motion](chameleon-fused-notch-motion.md) | Compact notch fit, overflow counts, bottom alignment and an expander width budget: `fd0683c`. Focus, events and bezel ownership verified in `chameleon-9tv.3` |
| Whole-shell, bar, and window/app frames | [Frames audit](chameleon-frames-audit.md) · [Source cross-check](chameleon-frames-source-audit.md) · [Fix report](chameleon-frames-fixes.md) · [Inspiration brief](chameleon-inspiration-brief.md) | Three frame waves `177eddb`, `c2bf1cb`, `b6679d5`. [Evidence](chameleon-frames-evidence/) |
| Widgets and telemetry | [Audit](chameleon-widgets-audit.md) · [Telemetry fixes](chameleon-telemetry-fixes.md) | Limited-network / absent-device labels, battery-state consistency, Reduced Motion: `9998789`. The five HUD cards were removed 2026-12-01; their card findings are historical |
| Matugen status ink | [Report](chameleon-matugen-status-ink.md) | Dark-scheme foreground roles for nominal / warning (container roles 1.54–1.65:1 → foreground 8.44–9.06:1): `08cd1c6`, foreground fix `4c44caf` (`chameleon-9tv.2`) |
| Audio spectrum | [Stale-frame fix](chameleon-audio-spectrum-fix.md) | Decorative sway respects Reduced Motion (`chameleon-9tv.1`); stale cava frames cleared after provider exit (`chameleon-9tv.4`) |
| Bento Control Centre | [Audit](chameleon-bento-control-centre-audit.md) · [Fixes](chameleon-bento-audit-fixes.md) | [Audit evidence](chameleon-bento-evidence/) · [Fix evidence](chameleon-bento-fix-evidence/) |
| Bar popouts / glass | [x3l popouts](chameleon-x3l-popouts.md) · [Liquid glass (vzd)](chameleon-vzd-liquid-glass.md) | Ported popout open / close; glass references and proposals |

## Reports — post-audit deep review (2026-12-02)

Plan: [deep review plan](2026-12-02-post-audit-deep-review-plan.md) · running log: [overnight report](2026-12-02-overnight-review-report.md) · sweep: [audit sweep report](chameleon-audit-sweep-report.md).

| Workstream | Report | Headline evidence |
|---|---|---|
| WS1 dead code | [Dead code](2026-12-02-dead-code.md) | Unused files, imports, members and stored state removed in clusters |
| WS2 performance | [Performance](2026-12-02-performance.md) | Idle CPU 4.48 % → 0.05 % (cava no longer held 24/7); idle RSS 454 → 376 MB (SYS.CFG lazy) |
| WS3 visual / motion | [Visual and motion](2026-12-02-visual-motion.md) | V1 glass contrast on white wallpapers 3.69 → 6.74:1; popouts 788 / 794 frames ≥ 50 fps; V6 reduced-motion residue 2,266 → 17 ms; V7 Wi-Fi rows edited in place |
| WS4 motion | [Motion](2026-12-02-motion.md) | Bento close reversal fixed (M1); reduced-motion parity 17 ms vs 14.1 s; Bento 546 / 571 frames ≥ 50 fps |
| WS5 coverage | [Coverage](2026-12-02-coverage.md) | Live keyboard walk (focus-return fix), hotplug + mixed DPI, AT-SPI tree (101 named buttons), lock preview, IPC error matrix; follow-ups mdm / kmv / 7m7 |
| Memory | [chameleon-4x2](2026-12-02-memory-4x2.md) | No shell leak: 35-min idle, media and notification soaks flat; the 1.2 G was the unit cgroup (herdr-app swap, page cache, skillshare → codex runs) |

## Coverage status

- **Covered since the 2026-12-01 note:** keyboard walk on the live compositor, focus return, F6 bar switch (WS5 C1–C6); output
  hotplug and a 1.5× output beside 1× (C7–C9); AT-SPI names and hidden-control states (C11–C13); lock preview and the PAM
  follow-up prompt in preview (C15, C17); reduced-motion parity across popouts, Bento, expander and notch (WS3 V5–V6, WS4 M2).
- **Still not covered:** a spoken Orca walk (Orca not installed); a physical second monitor; the live lock with a real
  second-factor PAM stack; the notch reveal's per-frame relayout on a layout that uses notch motion (WS4 M6).

## Open items

| Item | Owner / state |
|---|---|
| V2 `textSecondary` on glass below 4.5:1 on near-white wallpapers | Design call |
| V4 / M6 layout-morph animations (popout stage size, notch insets) | Recorded as by-design; measure if a notch-motion layout ships |
| `chameleon-7m7` lock PAM multi-prompt | Implemented (`lock/LockAuth.qml`); needs one supervised real second-factor check |
| `chameleon-e9o` item 1: launch apps outside `chameleon.service`, `KillMode` | User decision (the skillshare panel also re-runs `codex plugin list` every 20 s while visible) |
| `chameleon-3ds` AT-SPI registry activation | Environment |
| `chameleon-x0m` Hyprland bind for `barKeys` | User Hyprland config |
| `chameleon-if6` updates / shot / record modules: BarWell, Tab focus, rail parity | Open |

## Priority order (unchanged, now largely delivered)

1. **Keep content inside its housing** — delivered (`fd0683c`, frame waves).
2. **Make focus and structure distinct** — delivered (frame waves, `chameleon-9tv.3`, WS5 focus return).
3. **Make telemetry trustworthy** — delivered (`9998789`, Matugen ink).
4. **Preserve feedback with less motion** — delivered (`chameleon-9tv.1`, WS3 V6, WS4 M1–M2).
