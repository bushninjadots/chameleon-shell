# Live Liquid Glass for Chameleon

20 December 2026 · Chameleon · implementation specification

## Goal

Make Chameleon's Glass and Liquid Glass surfaces visibly respond to the live desktop behind them. Moving or animating an application window behind an island or module popout must change the sampled image and visibly bend it through the glass. A moving highlight by itself does not satisfy this goal.

Keep three effects distinct and named plainly.

- **Bevel** draws edge lighting only.
- **Refract** bends the wallpaper image. Application windows do not appear in this source.
- **Liquid Glass** bends a live screen image and adds restrained edge colour separation, rim lighting, and a moving highlight.
- **Glass** is translucent compositor-blurred material. The blur follows live content but does not bend it.

## Findings and basis

Quickshell `ScreencopyView.captureSource` accepts both a `ShellScreen` monitor and a Wayland toplevel. `live: true` requests an updating stream. Monitor capture requires compositor support for `wlr-screencopy-unstable`, or both `ext-image-copy-capture-v1` and `ext-capture-source-v1`.

The existing Chameleon `GlassRefraction.qml` samples only `WallpaperService.current`, so it cannot refract moving windows. Chameleon's Hyprland rules already provide compositor blur to the bar layer and popups. Use Hyprland's blur for ordinary Glass and a Quickshell screen texture for Liquid Glass refraction.

Reference implementations show two practical directions. MacShell advertises a real-time refraction shader in a Quickshell bar. A Caelestia fork documents live workspace/video sampling with a compositor plugin and a half-resolution blur/lens pipeline. Treat these as design/architecture references, not verified compatibility claims. Chameleon's first implementation should use public Quickshell screen capture and existing Hyprland blur, without requiring a forked compositor.

## Capture and render design

Add a shared per-output `LiveBackdrop` source. It owns one lazily loaded `ScreencopyView` per screen, sets `captureSource` to that screen, `live` only while at least one visible Liquid Glass consumer exists, and constrains capture to a documented practical size. Keep it shared so each island does not start a full monitor capture.

The capture view must never be shown as an ordinary image. Expose its texture to the glass shader through a hidden `ShaderEffectSource` or an equivalent supported QtQuick texture path. Confirm the capture item is excluded from the visible scene and does not feed its own shell layer back into itself. If Quickshell cannot expose the view as a shader texture directly, use a `ShaderEffectSource` around the capture item and validate its texture update behavior before proceeding.

For each consumer, compute normalized UVs from the screen's global origin and the consumer's global logical rectangle. Account for screen origin, fractional scale, rotation, and physical texture dimensions. Clamp UVs to the captured monitor. Add an edge-band displacement field to the existing SDF lens shader. Displacement must be driven by the live capture texture, so a contrasting window dragged behind the glass visibly moves and bends. Limit chromatic aberration to the rim and fade it to zero in the interior.

Use the captured screen as the refraction source only. Keep the actual surface composited by Hyprland so normal layer blur remains available and text stays sharp. Do not rely on desktop-wide capture for Bevel, Refract, or ordinary Glass.

## Feedback and safety rules

- Capture the `ShellScreen` only while Liquid Glass is visible, the screen is unlocked, the compositor backend is supported, and reduced motion is off.
- Ensure the consumer's own surface cannot appear in its sampled region. Prefer compositor-provided capture exclusion if available. Otherwise, draw a bounded capture texture from the screen with a documented exclusion mask or prove that hiding/opacity of the capture helper excludes only the helper and not the bar. Never ship a self-feedback loop.
- Make capture failure explicit and deterministic. Fall back from Liquid Glass to compositor-blurred Glass, then to the configured opaque/tinted fill if blur is unavailable. Show a small settings status such as “Live refraction unavailable on this compositor.” Do not silently call wallpaper sampling live refraction.
- Share capture, cap resolution and refresh rate, and stop capture immediately when no consumer needs it. Keep GPU and power cost measurable.
- Reduced Motion disables animated highlights and continuous visual motion. A static live refraction image may remain only if the user-facing reduced-motion behavior and power cost are acceptable.

## Settings and discoverability

Place Glass optics with the other appearance/effect settings, with one short explanation under every choice.

- **Bevel** — edge shine, no background sampling.
- **Refract** — bends wallpaper, not open windows.
- **Liquid Glass** — bends live screen content and adds a moving rim highlight. Requires compositor screen capture.

Rename “Hazard intensity” to **Warning stripe strength** and explain that it controls the warning-stripe contrast on alert/fault surfaces. Keep the control alongside the warning/decal style it changes, not under general glass optics.

In Bar Appearance, label the group control **Island background** and the default panel control **Default popout background**. In the module editor, label the module's own fill **Island fill** when split and **Module fill** otherwise. Label the separate override **Popout background**. Hide individual module controls until a real module is selected. Provide a direct “Switch bar shape to Islands” action when shared island controls cannot apply because the bar is a single continuous surface. Preserve existing per-module fill, border and frame-attachment controls.

## Coverage

Route every bar island and every module popout through the shared surface and capture ownership. Audit at minimum Clock, Volume, Network, Player, Overview, Weather, Battery, Bento, Herdr, standalone IslandPopup, Herdr announcement, Bento seam, detached panels, notches, prism islands, borderless/framed islands, and any split module island.

A module without a popout gets no popout control. Every module with a popout must have a discoverable override. Group-level backgrounds apply only to unsplit groups. Split modules use their module fill. A popout defaults to the chosen bar/group appearance unless its explicit override is set.

## File ownership map

- `services/LiveBackdrop.qml` (or `services/glass/LiveBackdrop.qml`) owns screen capture and consumer reference counting.
- `components/GlassRefraction.qml` consumes a live texture and normalized monitor coordinates. Preserve a clearly named wallpaper fallback only for Refract mode.
- `components/shaders/glass-refract.frag` implements displacement from the live source. Keep wallpaper and live-source modes explicit in uniforms.
- `components/AdaptiveContainer.qml` applies the surface effect to shaped islands including borderless, cutout, and notch geometry. Current exclusions for notches/cutouts must be removed only after the new mask works for them.
- `components/PopoutOutline.qml`, `modules/island/BarPopoutStage.qml`, `modules/island/IslandPopup.qml`, `modules/BentoControlCenter.qml`, and `modules/HerdrDrawer.qml` share the same live glass source and shape mask.
- `services/Theme.qml` remains the single resolver for bar/group/module popout fill choices. Do not duplicate fill precedence in popup implementations.
- `modules/customizer/DecalsFxCard.qml`, `modules/customizer/IslandBackgrounds.qml`, `modules/customizer/ModuleRow.qml`, `modules/editor/ModuleInspector.qml`, and settings navigation own descriptions and selection visibility. Keep structural SYS.CFG card placement separate from card copy.
- `services/Hypr.qml` keeps compositor blur rules, but should not attempt to implement refraction itself.

## Implementation waves

1. **Capability probe.** Add a tiny isolated Quickshell probe for `ScreencopyView { captureSource: Quickshell.screens[0]; live: true }`. Verify content on the running Hyprland compositor, screen dimensions/origin, scaling, and whether the shell surface appears in its own capture. Record the observed failure modes.
2. **Shared capture.** Implement per-output lazy ownership and one captured texture. Verify capture starts/stops, stays at a bounded resolution and does not consume full-screen GPU continuously when surfaces are hidden.
3. **Live shader.** Add live-texture sampling and edge displacement. First demonstrate moving high-contrast windows through a rectangular test surface, then apply shape masks and notch borders.
4. **Surface integration.** Wire islands and each popout family to the shared source. Test continuous bars, split islands, detached popouts, bezel frames, borders on/off and multi-monitor placement.
5. **Settings copy and behavior.** Apply the labels and per-choice descriptions above, remove dead-end selection controls, and keep warnings from QML invalid contexts at zero.
6. **Visual pass and regression.** Capture before/after screenshots on the actual compositor with a moving window behind the bar and a popout. Check shader edges, text contrast, sampling alignment and capture feedback. Run shader validation, QML lint, existing bar/popout/liquid tests, and settings checks. Verify ordinary blur follows movement with Liquid Glass disabled. Record GPU cost and test Reduced Motion.

## Acceptance criteria

- A high-contrast window visibly changes position and bends through a Liquid Glass island and a Liquid Glass popout while it moves behind them.
- Glass with Liquid Glass disabled shows compositor blur tracking that same movement, with no refraction.
- Refract visibly bends the wallpaper and is labelled as wallpaper-only.
- No captured Chameleon surface appears recursively inside itself.
- Capture shuts off when consumers are hidden, disabled, unsupported, or reduced motion requires it.
- Bordered, borderless, split, unsplit, notch, detached popout and multi-monitor surfaces align correctly.
- Module, group, bar and popout choices have clear names, valid targets, correct inheritance and working reset behavior.
- The settings UI has no QML invalid-context warnings, and visual evidence is captured on the live compositor.

## Known uncertainty

The documentation confirms `ShellScreen` is a valid Quickshell screen-capture source under supported compositor protocols. It does not by itself prove that the local installed Hyprland build exposes a usable live output capture or that a hidden capture texture can safely exclude Chameleon's own layer. Wave 1 must settle those points before broad shader integration. The environment also needs a live visual check; offscreen QML tests cannot establish real capture, compositor blur or GPU output.
