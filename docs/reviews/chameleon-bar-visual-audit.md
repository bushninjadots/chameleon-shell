# Chameleon bar shapes, borders, and colors

The original runtime review used a copied working tree in nested Hyprland at 1920 × 1080 and 1×. It sampled 20 pairs of bar shapes and frame placements at rest, in edit mode, and with the Wi-Fi drawer open. A second comparison used eight border styles with the static and Matugen palettes. Dark and bright solid backgrounds made edge and contrast differences easy to reproduce.

| Placement | Top and bottom pairs |
|---|---|
| Bezel disabled, Floating, Tabs, Fused | Islands + islands, pill + ruler, notch + notched, flush + dock, frameless + islands |

[Bezel disabled](chameleon-visual-evidence/unframed.png) · [Floating](chameleon-visual-evidence/floating.png) · [Tabs](chameleon-visual-evidence/tabs.png) · [Fused](chameleon-visual-evidence/fused.png)

## Findings and improvements

1. **High — Bottom notched readouts cross or leave the chassis.** With the sampled compact layout and 12 px bottom notch, the chassis edge crosses the CPU and memory side modules without a bezel and in Floating. Fused can put their bottoms beyond the output edge. Have the chassis and content share one computed body rectangle. Verify its bottom edge and text baseline in all four placements. [Unframed close-up](chameleon-visual-evidence/bottom-notch-detail.png) · [Fused close-up](chameleon-visual-evidence/fused-bottom-detail.png)
2. **High — Matugen status ink is too dark on the chassis.** The sampled nominal color was `#265022` and the warning color was `#544600`. Both calculate about 2:1 on `#101416`. The connected Wi-Fi row and the nominal status label looked dim. The warning ratio is a token comparison and no live fault was triggered. Use primary ink for the main labels and reserve accents for markers, or map semantic foregrounds to contrast-checked tokens.
3. **High — Frameless labels disappear against a bright background.** Light clock and status ink becomes hard to distinguish from the wallpaper. Glass retains more contrast, though its hairline nearly disappears. Reuse an adaptive ink or localized scrim for bare labels and test border contrast against both the underlying wallpaper and the housing. [Bright and dark comparison](chameleon-visual-evidence/pill-and-frameless.png)
4. **Medium — Tabs placement flattens the single-bar silhouettes.** Islands retains three shoulders. Pill, notch, and flush read as the same wide plate in the sampled Tabs configuration. Give applicable geometries distinct shoulders or present their shared effective geometry explicitly. On light glass, hairline, dashed, and none are difficult to tell apart at 1×, while double-bevel traces the notch clearly. [Eight border styles with two palettes](chameleon-visual-evidence/border-closeups.png)

A live cursor move opened the top notch in Extend mode and retained the clock's horizontal center. [Hover comparison](chameleon-visual-evidence/notch-hover.png)

The bar matrix used representative content. Keyboard focus, physical drag-and-drop, event-triggered reveals, reduced motion, overflow stress, and monitor configurations beyond the single test output were outside this pass. The original 82 raw captures and harness were staged in `/tmp/chameleon-bar-audit`. The selected crops above are the durable evidence and omit Wi-Fi identifiers.
