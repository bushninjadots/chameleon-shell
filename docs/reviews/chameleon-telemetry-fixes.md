# Telemetry fix pass

> **Scope note (2026-12-01):** the HUD widget cards and MAX-HUD rails were removed. The remaining items below apply
> to the bar, ruler, Tactical Island and Bento.

- The bar, ruler, Tactical Island, and Net Link distinguish limited links from healthy links. The top bar uses readable primary ink for healthy text and retains its state dot. Limited links still show rates when available.
- The volume module distinguishes no output from genuine 0%. The audio drawer remains reachable, and volume and mute gestures require an output.
- The optical gauge displays `BAT —` when no battery is present. Tactical Island reports `FULL` for a fully charged battery, matching Bento.
- Reduced Motion stops decorative spectrum phase changes and optical aperture rotation. Live spectrum data and optical history continue updating.

Focused QtTest fixtures passed six behavioral cases against actual components with stubbed data. An offscreen Quickshell fixture reproduced spectrum sway with Reduced Motion before the fix and passed afterward, including data changes while frozen and motion resuming when re-enabled. Network parser and Bento checks passed. A copied whole-shell run on nested Hyprland enabled the HUD, opened the clock drawer, and toggled Reduced Motion through IPC. The shell loaded cleanly with the expected notification bus ownership warning from the existing desktop notifier.

Remaining audit items include palette-wide contrast for status colors, stale data and initialization, stable numeric widths and common units, and keyboard focus for telemetry actions. The fix pass was tested in isolation.
