# Post-audit deep review plan — 2026-12-02

Status: queued after `CHAM-AUDIT-SWEEP`; do not start until `chameleon-4ss`
item 1 and `chameleon-3un` are closed and `chameleon-x3l` is integrated.

Goal: find dead code, stale state, non-destructive performance wins, visual and
motion regressions, and neglected/weak areas; fix only what is verified, and
document every finding with evidence.

## Current coverage snapshot

Closed or implemented: Bento control centre audit (BC-01..14), frames
(FR/V/WF waves), extender/notch fit, overflow route, V-12, R10 lock wipe,
Matugen status ink, audio spectrum, theme contrast floor, loader gating,
screen profiles, accessibility names and 24px targets.

Still open before this plan: `chameleon-4ss` item 1, `chameleon-3un`,
`chameleon-x3l`, `chameleon-vzd`, and audit coverage parents
`chameleon-26s`/`chameleon-9tv`/`chameleon-j8t`.

Reference material already cloned:
- `/tmp/opencode/quickshell-dots` — single shared bar popout, hover-intent,
  reveal/morph animation.
- `/tmp/opencode/liquid-glass` — rounded-SDF refraction, chrome edge light,
  droplet caustics, spring shape morphs.

## Skills and plugins

Use installed skills rather than inventing a new process. One reviewer per
workstream, one evidence file per finding.

| Workstream | Skills / plugins |
|---|---|
| Code quality, dead code, API risk | `code-reviewer`, `adversarial-reviewer`, `named-persona-adversarial-review`, `qt-qml-review`, `qt-cpp-review`, `karpathy-coder`, `verification-before-completion` |
| Visual quality and accessibility | `design-qa`, `impeccable` (Operate), `a11y-audit`, `qt-ui-design`, `glassmorphism`, `design-system`, `apple-hig-expert` |
| Motion and animation | `60fps-animation`, `micro-interaction`, `accessible-animation`, `animation-principles`, `color-motion`, `motion-art-direction`, `page-transition-animation`, `qt-qml-profiler` |
| Performance | `performance-profiler`, `qt-qml-profiler`, `tech-debt-tracker`, `agent-run-forensics`, `systematic-debugging` |
| Documentation and handoff | `handoff`, `session-handoff`, `docs`, `writing-plans` |
| Finding new skills | `find-skills`, `skillshare`, `skill-security-auditor`, `skill-tester` |

New external skills are a proposal, not an automatic install: review the source,
run `skill-security-auditor`, and ask before installing.

### Discovered external skills to evaluate

Searched with `npx skills find`; install counts from the registry at the time of
the search. These are candidates, not installed.

| Skill | Installs | Why it is relevant |
|---|---:|---|
| `emilkowalski/skills@review-animations` | 351.5K | Review motion quality, timing and feel |
| `emilkowalski/skills@improve-animations` | 315.3K | Improve existing animation details |
| `emilkowalski/skills@find-animation-opportunities` | 297K | Find where motion is missing or overused |
| `emilkowalski/skills@animation-performance` | 124K | Motion performance and jank |
| `emilkowalski/skills@break-ui` | 152.6K | Deliberately stress and harden UI |
| `emilkowalski/skills@remove-animations` | 75.9K | Restraint and reduced-motion checks |
| `mattpocock/skills@code-review` | 961.4K | General code-review discipline |
| `addyosmani/agent-skills@code-review-and-quality` | 99.5K | Review plus quality gates |
| `wshobson/agents@visual-design-foundations` | 14.8K | Visual hierarchy and composition |
| `wshobson/agents@code-review-excellence` | 31.8K | Structured review findings |

Prefer the already-installed Qt-specific `qt-qml`, `qt-qml-review`,
`qt-qml-profiler` and `qt-ui-design`; the external animation skills are for
judgment and vocabulary, not for replacing Qt profiling.

`shader-glsl` is not installed. Use `glassmorphism`, the Qt docs MCP, and
`qt-qml-profiler` for shader work.

## Workstreams

### 1. Dead code and stale state

- Scan `modules/`, `services/`, `components/` for unused QML types, orphan
  files, stale imports, duplicate helpers, and dead `concept*`/legacy paths.
- Triage the 24 files containing TODO/FIXME/legacy/retired/unused/placeholder
  strings; most are legitimate labels or migration code, not dead code.
- Check state migrations: legacy `windowFocus`, `mergeBarsWithBezel`, unused
  `unused` lists, `screenProfiles`, `cornerStyles`, retired modules.
- Search docs for stale file references and mark historical reports clearly.
- Acceptance: every removed symbol has zero references; every retained legacy
  key has a migration reason and a test.

### 2. Non-destructive performance

- Audit the 48 `Timer` uses, 2 `FrameAnimation`s, 3 `ShaderEffect`s and 3
  `Canvas` uses for visibility/active gating.
- Check loaders, image `sourceSize`, opacity on subtrees, repeated JS in
  hot bindings, and per-frame property writes.
- Re-measure with `qt-qml-profiler`/`performance-profiler`: RSS, anon, p50/p95
  frame time, idle CPU, child processes, with drawers closed/open.
- Prefer Loader gating, `visible && active`, `FrameAnimation` pausing, and
  cached `readonly` values; never change layout or visuals to win a metric.
- Acceptance: before/after numbers on the same machine and state, no visual
  diff, no new QML warnings.

### 3. Visual quality and glass

- Compare `AdaptiveContainer`, `PrismRim`, `DropletBevel`, `GlintPulse` with
  the liquid-glass reference: rounded-SDF refraction, rim-only mode, chromatic
  aberration, pointer-following chrome edge, press glint, droplet caustics.
- Run `design-qa`, `impeccable`, and `a11y-audit` on representative presets:
  dark, bright, busy wallpaper, glass, solid, borderless.
- Check 24px targets, focus rings, and reduced-motion parity.
- Acceptance: measured contrast, screenshots or clips, and a decision for each
  effect: port, adapt, or reject.

### 4. Motion and animation

- Audit popout reveal/morph, hover pill, bar switches, expander/notch reveal,
  workspace transitions, Bento open/close, lock wipe, and OSD.
- Use `60fps-animation`, `micro-interaction`, `animation-principles`,
  `color-motion`, `accessible-animation`; translate CSS advice to QML:
  animate transform/opacity, never width/height; all durations via
  `Theme.animMs`; gate on `visible && active && !Theme.reducedMotion`.
- Record frame timing and mid-transition frames; check reversal and interruption.
- Acceptance: no jank, no stuck animations, reduced-motion path verified.

### 5. Weak and neglected coverage

Prioritize what the audits could not verify:
- multi-monitor and mixed-DPI (1.0, 1.25, 1.5, 2.0), hotplug, independent focus
- live Orca screen-reader traversal, keyboard-only end-to-end
- live PAM unlock and lock recovery
- screen profiles per output, hotplug and restore
- IPC error paths, malformed payloads, missing presets
- session restore, timer/expiry, Keep/Revert, safe reset
- palettes: dark/bright/desaturated, hover/pressed/disabled states
- performance over a 10-minute idle and focus/workspace loop

- Acceptance: a written test matrix with pass/fail and evidence, not a claim.

### 6. Documentation and closure

- Every finding: title, severity, repro, evidence path, file:line, fix, tests,
  and status. Update `audit/REPORT.md`, `docs/reviews/`, and the visual index.
- Close or re-scope stale beads; do not leave umbrella issues open with no
  remaining work.
- Use `handoff`/`session-handoff` for a resumable handoff at the end.

## Candidate seeds from the first scan

- 24 files contain TODO/FIXME/legacy/retired/unused/placeholder strings; triage,
  do not bulk-delete.
- 48 Timers, 2 FrameAnimations, 3 ShaderEffects, 3 Canvas users to gate.
- Near ceilings: `RuntimeCustomizer.qml` 350/350, `lock/shell.qml` 280/280,
  `DynamicBar.qml` 667/720, `ShellState.qml` 345/350, `Hypr.qml` 409/420.
- Stale or historical docs: `chameleon-widgets-audit.md`,
  `chameleon-frames-fixes.md`, `chameleon-visual-audit-index.md` — mark
  historical/superseded where they no longer describe main.
- Legacy state: `windowFocus` mirror, `mergeBarsWithBezel`, unused lists,
  retired modules, any `concept*` residue.

## Execution order

1. Close `4ss` item 1 and `3un`; integrate `x3l`; land `vzd` findings.
2. Dead-code and stale-state sweep, with a removal patch per cluster.
3. Performance measurement and gating patch, before/after evidence.
4. Visual/glass deep audit and motion audit, with screenshots and frame data.
5. Weak-coverage matrix and documentation pass.
6. Close epics, update the audit index, hand off.

## Definition of done

- No untriaged audit finding remains open without an owner or a written waiver.
- Every fix has a test or a reproducible measurement.
- No dead file or stale state key survives without a documented migration reason.
- Performance and frame-time numbers are recorded before and after.
- The final handoff points to this plan, the evidence, and the open decisions.
