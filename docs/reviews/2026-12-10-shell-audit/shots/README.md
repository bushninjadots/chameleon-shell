# Shots — opencode (t66)

These are **reference copies of the 2026-12-08 audit**, not evidence for the 2026-12-10 round. They show the layout the
findings in `../opencode.md` refer to where that layout is unchanged.

Fresh captures were blocked: the assigned surfaces are Wayland layer-shell `PanelWindow`/`PopupWindow` hosts and this
session had no compositor for an offscreen QA copy (Quickshell needs a Wayland display to map or composite them).

Capture pass for the fix phase (run with Claude's go-ahead, QA copy's own IPC socket only, never the live one):

1. `rsync -a --exclude state/ ~/.config/quickshell/chameleon/ /tmp/opencode-qa/`
2. `HOME=/tmp/opencode-qa-home qs -p /tmp/opencode-qa` on the live display (or a nested Hyprland).
3. Open each surface through the QA socket and `grim` it:
   - launcher: apps + clip
   - hub (control hub), bento home + bento edit mode
   - notifications toast + history
   - island popouts: net, player, battery
   - overview
   - music: now playing, lyrics, queue
   - customizer: geometry, theme, auto-revert toast
4. Save as `YYYY-MM-DD-<surface>.png` next to this file and reference them from the finding blocks.
