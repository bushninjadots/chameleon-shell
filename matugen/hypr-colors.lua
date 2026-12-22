<* if {{ is_dark_mode }} *>
-- Managed by Matugen for Chameleon Shell. Loaded after hyprland.lua; live-reloaded via post_hook.
hl.config({
    general = {
        col = {
            active_border = "rgba({{colors.primary.dark.hex | set_lightness: 73.0 | replace: "#", ""}}ee)",
            inactive_border = "rgba({{colors.outline_variant.dark.hex_stripped}}44)",
        },
    },
    -- window groups (audit WF-14): theme roles instead of Hyprland's amber defaults, which read as the fault colour
    group = {
        col = {
            border_active = "rgba({{colors.primary.dark.hex | set_lightness: 73.0 | replace: "#", ""}}ee)",
            border_inactive = "rgba({{colors.outline_variant.dark.hex_stripped}}44)",
            border_locked_active = "rgba({{colors.primary.dark.hex | set_lightness: 73.0 | replace: "#", ""}}ee)",
            border_locked_inactive = "rgba({{colors.outline_variant.dark.hex_stripped}}44)",
        },
        groupbar = {
            font_family = "JetBrains Mono",
            text_color = "rgba(111214ff)",
            text_color_inactive = "rgba(F2F2F0ff)",
            col = {
                active = "rgba({{colors.primary.dark.hex | set_lightness: 73.0 | replace: "#", ""}}ff)",
                inactive = "rgba({{colors.surface_container_high.dark.hex | set_saturation: 12.0 | set_lightness: 16.0 | replace: "#", ""}}ff)",
                locked_active = "rgba({{colors.primary.dark.hex | set_lightness: 73.0 | replace: "#", ""}}ff)",
                locked_inactive = "rgba({{colors.surface_container_high.dark.hex | set_saturation: 12.0 | set_lightness: 16.0 | replace: "#", ""}}ff)",
            },
        },
    },
})
<* else *>
-- Managed by Matugen for Chameleon Shell (light mode). Loaded after hyprland.lua; live-reloaded via post_hook.
hl.config({
    general = {
        col = {
            active_border = "rgba({{colors.primary.light.hex_stripped}}ee)",
            inactive_border = "rgba({{colors.outline.light.hex_stripped}}55)",
        },
    },
    -- window groups (audit WF-14): theme roles instead of Hyprland's amber defaults, which read as the fault colour
    group = {
        col = {
            border_active = "rgba({{colors.primary.light.hex_stripped}}ee)",
            border_inactive = "rgba({{colors.outline.light.hex_stripped}}55)",
            border_locked_active = "rgba({{colors.primary.light.hex_stripped}}ee)",
            border_locked_inactive = "rgba({{colors.outline.light.hex_stripped}}55)",
        },
        groupbar = {
            font_family = "JetBrains Mono",
            text_color = "rgba(FFFFFFff)",
            text_color_inactive = "rgba(1A1C1Eff)",
            col = {
                active = "rgba({{colors.primary.light.hex_stripped}}ff)",
                inactive = "rgba({{colors.surface_container.light.hex | set_saturation: 12.0 | set_lightness: 90.0 | replace: "#", ""}}ff)",
                locked_active = "rgba({{colors.primary.light.hex_stripped}}ff)",
                locked_inactive = "rgba({{colors.surface_container.light.hex | set_saturation: 12.0 | set_lightness: 90.0 | replace: "#", ""}}ff)",
            },
        },
    },
})
<* endif *>
-- A colour change evals only this file, so apply the shell's own overrides again: it hides Hyprland's focus border while
-- the shell draws the focus line, and without this every wallpaper change brought back a second line around the window.
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/chameleon-runtime.lua")
