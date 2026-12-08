# Full UX/UI + code + visual consistency audit — 2026-12-08

Coordinator: Claude (hc t5w). Workers: Codex (t5p), opencode (t5q). **Read-only audit: no code edits, no commits,
no `git add`, no `tools/smoke.sh`, no restarting chameleon.service, never edit `state/*.json`.** Each worker writes
only its own findings file in this folder. The user sees the merged report before any fix is applied.

Read first: AGENTS.md, ARCHITECTURE.md, DESIGN.md, PRODUCT.md, CLAUDE.md, and skim docs/reviews/2026-12-04-full-audit.md
+ 2026-12-05-round2-index.md so already-reported, already-fixed items are not re-reported (mark "still open" if they are).

## Split (≈64k lines)

| Who | Scope | Lens |
|---|---|---|
| Codex t5p → `codex.md` | services/ (37), components/ (53), modules/bar/ (50) + DynamicBar, SideRailBar, CornerDock, PerimeterHost, modules/island/, modules/overview/, WorkspaceOverview, WindowSwitcher, Osd, tools/*.py|sh that QML calls | **Code review**: correctness, binding loops, races, unguarded nulls, timers/Processes/FrameAnimations not gated on visibility/users, leaks, file ceilings (modules 350 / components 250 / services 350), rule breaks (sh -c, hex colours, literal font sizes, JSON.parse(JSON.stringify), signal/nominal/warning misuse), dead code, journal warnings (`journalctl --user -u chameleon.service -n 300`) |
| opencode t5q → `opencode.md` | modules/customizer/ + RuntimeCustomizer + LiveBarEditor + modules/editor/, modules/hub/, modules/bento/ + BentoControlCenter, modules/launcher/ + Launcher, NotificationsDrawer, PowerMenu, PrivacyPanel, UpdatesPanel, SetupsPanel, modules/connections/, modules/wallpaper/ + Wallpaper*, modules/music/ + MusicSurface, modules/relay/, modules/pet/ + DeskPet, modules/stash/, modules/herdr/ + HerdrDrawer | **UX/UI consistency from code**: token use vs DESIGN.md (type scale, spacing, radii, hairlines, colour roles), copy and labels, every dropdown/popup/picker (open/close, Esc, outside click, focus return, keyboard), empty / loading / error / disabled states, a11y (Accessible.*, focus rings, contrast via Theme.textSecondary vs muted), motion (Theme.animMs, reducedMotion), duplicated widgets that should share a component |
| Claude t5w → `claude.md` | modules/reactor/, live **visual pass** of every surface on the running shell (bars, islands, dropdowns, panels; open / hover / empty / reduced-motion where reachable), cross-surface consistency matrix, final merged report | Screenshots via grim + qs ipc; flags what code review can't see |

## Finding format (one per item, most severe first)

```
### <AREA>-<n>  [P0|P1|P2|P3]  short title
- where: path:line (and the state: open/empty/hover/focus/error/reduced-motion)
- what: the defect, with evidence (quote the line or describe the screenshot)
- why it matters: user-visible effect
- fix: concrete proposal (+ effort S/M/L)
```
P0 broken / crash / data loss · P1 wrong behaviour or clearly broken look · P2 inconsistency with DESIGN.md or other surfaces · P3 polish / nice-to-have upgrade.
End each file with: a short "systemic patterns" section (problems that repeat across files) and a "top 10 upgrades" list.

When done: `hc send t5w "done: docs/reviews/2026-12-08-full-audit/<you>.md (N findings, P0 x / P1 y)"`. If blocked, send the blocker.
