# Chameleon visual reviews and fixes

## Reports

| Area | Written findings | Evidence and implementation |
|---|---|---|
| Bar shapes, borders, and colors | [Visual audit](chameleon-bar-visual-audit.md) | 20 setups with rest, edit, and Wi-Fi opened. [Archived comparisons](chameleon-visual-evidence/) |
| Bar extender and expanding notches | [Source audit](chameleon-extender-notch-audit.md) · [Runtime review](chameleon-extender-notch-runtime.md) | OpenCode implemented compact notch fit, overflow counts, bottom alignment and an expander width budget in local commit `fd0683c` on `fix/extender-notch`. Independent nested captures and the fit regression suite passed. |
| Whole-shell, bar, and window/app frames | [Frames audit](chameleon-frames-audit.md) · [Source cross-check](chameleon-frames-source-audit.md) | Claude implemented and tested the frame fixes. Local `main` contains three frame waves (`177eddb`, `c2bf1cb`, `b6679d5`). See the [first-wave fix report](chameleon-frames-fixes.md). |
| Widgets and telemetry | [Audit](chameleon-widgets-audit.md) | Local commit `9998789` on `audit/widget-telemetry-fixes` implements limited-network and absent-device labels, battery-state consistency, and Reduced Motion fixes. It passed focused component checks and a nested Hyprland smoke run. The five HUD cards were removed 2026-12-01; card-specific findings are historical, while bar/ruler/Tactical Island/Bento items remain follow-ups. |

## Priority order

1. **Keep content inside its housing.** Use the rendered bay's usable width and depth for placement and input. Resolve merged notch geometry and content together. Budget expander width against neighboring islands before animation begins.
2. **Make focus and structure distinct.** The frame fixes cover the focus ring, preset defaults, corner caps, and gaps. Compare the remaining bezel-ownership cases on bright and textured backgrounds.
3. **Make telemetry trustworthy.** Show limited connectivity, no output, and absent battery explicitly. Follow with contrast-safe status ink, stable numeric lanes and units, and stale-data handling.
4. **Preserve feedback with less motion.** Stop decorative sway and rotation while keeping real data updates. Exercise keyboard focus, re-entry and reversal, and event triggers in the implementation pass.

A hook-free Matugen test across four seed colors compared the generated nominal and warning roles against the elevated chassis. Existing container roles measured 1.54–1.65:1. The corresponding dark-scheme foreground roles measured 8.44–9.06:1. Claude implemented and tested the template change. Local `main` contains it through `08cd1c6`. See the [Matugen report](chameleon-matugen-status-ink.md).

The captured runs used isolated copies and a single nested monitor per run. Full multi-output, mixed-DPI, and event and keyboard matrices remain follow-up coverage. Claude, OpenCode, and Antigravity received the user's message. Antigravity's first session was quota-blocked, so Codex covered the telemetry state fixes. The later Antigravity session received a scoped stale audio-spectrum fix.

A separate nested smoke run combined `main` at `c2bf1cb` with the telemetry and Matugen fixes and the extracted motion code. The compact preset, narrow and partially filled bays, and crowded two-sided expander loaded and responded without QML binding warnings. That test used a copied configuration and did not update Git branches.
