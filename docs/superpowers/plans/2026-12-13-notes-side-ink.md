# Notes Side Inkform motion — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Add Inkform ink/particle motion to Notes Side (open, close, typing, add, tick) and fix the two follow-ups, keeping text crisp.
**Architecture:** a small pure particle module (spawn/step functions, node-tested) + one SideInk QML layer over the panel that runs only while effects are in flight; NotesSide/SideTodoList/NotesSideFrame emit effect events.
**Tech Stack:** Quickshell (Qt 6 QML), node checks.
**Spec:** docs/superpowers/specs/2026-12-13-notes-side-ink-design.md

## Global Constraints
- READABLE FIRST: panel stays opaque; settled text is the real Text/TextEdit, never particles; particles never cover readable text for longer than ~500 ms.
- Zero cost at rest and when closed: the particle layer's FrameAnimation/Canvas repaint runs only while particles are alive.
- Gate all motion on shown && !Theme.reducedMotion; Theme.animMs for durations; animate opacity/Translate/scale only (particles are drawn, not items).
- Tokens only; signal only for caret/nib/selection; modules ≤350 lines, JS ≤480; shell.qml untouched.
- Typed text never lost (unchanged behaviour).
- QA copies: CHAMELEON_STATE_DIR scratch copy, keyFocus None, and a hyprctl wrapper on PATH that drops eval/keyword/reload/dispatch plus the Hypr runtime file pointed at scratch — the live compositor must not change. Kill only your own processes by PID.

## Review Focus
- Rapid Super+T toggling mid-effect: no stuck particles, no leaked running animation.
- Typing fast (100 keys/s paste): particle cap holds, no frame drops, text never lags.
- Reduced motion: no particle code path runs.
- The target window closes/hides while the panel is open → panel moves to the screen's right edge.
- First run with an existing notes.json full of scratch notes and no notes-pad.txt → pad seeded once.

---

### Task 1: Particle core + open/close ink, follow-up fixes
**Files:** Create services/notes/SideInkLogic.js (or modules/notes/SideInkLogic.js): spawnLine(edge, n, seed), spawnBurst(rect, n, seed), spawnFromText(rect, glyphMask?, n), step(particles, dt) -> particles (gravity/drift/fade, deterministic with seed), alive(particles) -> bool; tools/notes-side-ink-check.mjs. Create modules/notes/SideInk.qml (one Canvas/ShaderEffect layer, FrameAnimation running only while alive). Modify NotesSideFrame.qml (open spray, close stream-back), NotesSideWindow if needed; NotesService (one-time pad seed from scratch notes when notes-pad.txt is absent); frame target-lost fallback to screen right edge.
- [ ] node tests for the logic (counts, cap, fade to dead, determinism), service test for the seed (once, newest last, never again), offscreen check for target-lost fallback and that the layer idles at rest. Commit.

### Task 2: Typing, add and tick effects; QA; docs
**Files:** Modify NotesSide.qml (caret shed on keys, add-flight to the new row), SideTodoList.qml (tick burst into the done row), README note.
- [ ] Offscreen real-key check: effects fire and finish (layer idle after), reduced motion → no particles, rapid toggling clean. QA on the real compositor via a guarded QA copy: screenshots mid-effect + fps for open, paste-typing, add, tick. qt-qml-review inline. Commit.
