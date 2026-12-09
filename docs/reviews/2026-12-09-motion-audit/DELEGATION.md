# Motion audit — delegation

Audit: `REPORT.md` · Date: 2026-12-09 · Coordinator: opencode (`t66`)

| Task | Bead | Owner | Terminal | Status |
|---|---|---|---|---|
| Validate `theme.motion` + key-sync test | `chameleon-motion-state` | Codex | `t65` | **done + verified** (138 assertions, scoped contract, qmlformat); duplicate `chameleon-kur` closed |
| Bouncy, graph, card copy, dead tokens, reveal dedupe + MOTION-8 | `chameleon-gar` / `chameleon-8ya` | Claude | `t64` | **done + verified** (state-check 145, spring 17/17, bar-popouts 47/47, scoped lint, offscreen shots); MOTION-8 built and decision closed |

## Other delegated work

| Task | Bead | Owner | Terminal | Status |
|---|---|---|---|---|
| Herdr needs-you queue (F1) | `chameleon-b7b` | Codex | `t65` | **done + verified** (parser 45, static clean, qmlformat); QUEUE tab no longer clears the unseen-finished badge; brief `docs/reviews/2026-12-09-feature-handover/TASKS-codex-herdr-queue.md` |

## File ownership (no overlap)

**Codex**
- `services/state/StateValidator.js`
- `services/state/ThemeState.qml` (comment only)
- `tools/state-check.mjs`
- `docs/reviews/2026-12-09-motion-audit/fixes-motion-codex.md`

**Claude**
- `services/Theme.qml`
- `components/Spring.js`
- `modules/customizer/pen/PenMotionCard.qml`
- `modules/customizer/pen/SpringGraph.qml`
- `modules/island/BarPopoutMath.js` (+ callers only if the reveal math is deduped)
- `docs/reviews/2026-12-09-motion-audit/fixes-motion-claude.md`

**Held for the user (not delegated)**
- Whether Reduced motion should also disable Hyprland `animations.enabled` (MOTION-8). Claude records the
  recommendation; no silent change.

## Rules sent with both

- Claim the bead, read `AGENTS.md`/`ARCHITECTURE.md`/`DESIGN.md`/`PRODUCT.md`.
- No commits, no `git add`, no pushes, no `chameleon.service` restart, no `state/*.json` edits.
- `qmlformat`; `node tools/state-check.mjs`; `bash tools/smoke.sh --static`.
- Visual changes: offscreen QA copy, not the live desktop.
- One line per fix in the agent's own `fixes-motion-<agent>.md`; report back with bead id and checks.

## Why this split

The two tasks touch disjoint files. `Theme.qml` is the only shared surface and is owned by Claude; Codex's
validator keeps its own list and a state-check assertion parses `Theme.motionPresets` keys, so the two lists
cannot drift without a test failure.

## Closed decision

- `chameleon-8ya` — Reduced motion also pauses Hyprland window animations, via the explicit toggle (default on), saved WINDOWS setting restored when off. Implemented by Claude; not live until a service restart.
