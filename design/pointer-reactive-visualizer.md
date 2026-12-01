# Pointer-reactive dot visualizer

## Reference and scope

The reference clip, `mp4-b046bb87.mp4`, shows a low wave of evenly spaced dots along the inside of a voice panel. Around 1–3 seconds the pointer stirs a local plume in the lower panel. The broad wave continues while the plume trails and settles. The clip has no audio track, so audio reactivity is a proposed mode.

Build one effect that can fill a thin strip inside a bar or run inside a standalone widget. Ship the bar placement first. The widget is a future host for the same effect, with its own local bounds and settings.

## Placement and controls

- **Off by default.** Each bar can enable the effect independently. Both edges can run at once, with separate pointer positions and one shared audio source.
- **Automatic orientation.** The top bar emits from its lower inside edge and rises into the housing. The bottom bar mirrors it from the upper inside edge and falls into the housing. An orientation override flips the origin to the opposite inside edge, with the plume extending inward from that edge.
- **Playback only.** An enabled bar shows dots when the audio spectrum reports a signal. Silence hides the dots after a 450 ms grace period. Muting hides them immediately. Pointer response and intensity are independent controls.
- **Placement.** Follow the effective housing contour. For islands, draw within each visible island and keep the gaps clear. For pill and chamfered bars, follow the rounded or cut ends. Follow live notch geometry as it opens. The fused and Tabs variants use the visible bezel-owned silhouette. Frameless and ruler-only regions have no housing for this effect and remain quiet.
- **Layering.** Place dots above the chassis fill, below labels and controls, and inside the border. Preserve a clear text lane and the existing hit areas. The effect never adds bar height, changes exclusive zones, or moves modules.

## Motion and color

| State | Behavior |
|---|---|
| Audio | Drive height and intensity from smoothed `AudioService.spectrum` bins. Silence or an unavailable provider leaves the strip hidden. No microphone access. |
| Pointer enters or moves | A soft, local influence raises a narrow plume toward the pointer, within the available height. Follow with slight lag and a short decaying wake. Audio continues to drive the surrounding dots. |
| Pointer leaves | Decay smoothly back to the audio profile. Clear pointer history when a surface hides, changes output, or enters edit mode. |
| Reduced Motion | Disable the pointer plume, wake, and traveling color. Audio can still show the latest levels as a steady dot profile with bounded update frequency. |

Start with a 3–4 logical px dot pitch, a low strip while audio plays, and a plume capped at 60% of the bar height or 18 px, whichever is smaller, further limited by the actual housing and text lane. Try a 36–64 px pointer influence radius and a 180–260 ms decay. Treat these numbers as prototype targets and use `Theme.animMs()` for timed transitions. Snap dots to the device pixel grid where practical. In a deeper notch, the plume can use extra space only where it clears existing content.

Use the active `Theme` palette so Matugen wallpaper changes update the effect live and an explicitly chosen static palette behaves the same way. Start with `Theme.prismPrimary`, `Theme.prismSecondary`, and `Theme.prismTertiary`, using a darkened or muted treatment where the chassis needs it. Keep healthy and warning colors available for real status cues. A theme update changes color without restarting the wave. On light glass, reduce intensity or use a short local scrim if it preserves label contrast.

## QML integration

1. Place an opt-in host at the renderer that owns each housing. Reuse the effective geometry drawn by `AdaptiveContainer` and the bezel's live notch data from `Ui.frameNotches`. Keep one geometry source for both the painted housing and the effect coverage. Avoid duplicating notch merges or simulating a rounded clip with a rectangular `Item.clip`.
2. Feed pointer coordinates from a passive local `HoverHandler` on the existing surface and map to the host's local coordinates. The visualizer has no input window and consumes no click, wheel, or key events. Pointer influence is isolated to the hovered housing and output.
3. Reuse the spectrum service and its existing consumer refcount. Each enabled, visible bar holds one reference so it can detect when output starts. It releases that reference on mute, disable, hide, or destruction. Silent bars have no visualizer renderer or animation callback.
4. Prototype with one bounded renderer per visible housing, or batch multiple island segments where it reduces work. Use a frame callback only while visible, active, and motion is allowed. Stop ticking once an audio-only view has settled. Compare a bounded Qt Quick Canvas implementation against a shader only if the measured cost warrants it. Keep the existing visualizer styles available.
5. Put options in the per-bar settings and keep the future widget host separate from bar geometry. Applying a preset should preserve the user's effect preferences unless they explicitly load settings that include them.

## Acceptance checks

- Show top-only, bottom-only, both, and manual flip. Capture rest, pointer approach, a lateral sweep, and leave. Verify the plume tracks locally and decays back to the audio profile.
- Compare Islands, Pill, Notch, and Flush, plus Floating, Tabs, and Fused where applicable. No dots outside the silhouette, across island gaps, or over labels. A fused opening notch must follow the rendered cut throughout the animation.
- Verify workspace clicks, scroll, drawers, and edit mode still work. Check pointer response independently on two outputs, including mixed scale.
- Change the wallpaper and switch between Matugen and static colors while the effect is visible. Check dark, bright, and busy wallpapers. The bars retain their layout and state colors remain distinguishable.
- Exercise silence, live audio, and provider exit. With both bars enabled, verify shared demand and no provider when the last audio consumer disappears.
- Compare Reduced Motion on and off, confirm frame callbacks stop while disabled or hidden, and inspect steady frame pacing on one and two bars. The future widget must pass the same input, palette, and motion checks in its own bounds.
