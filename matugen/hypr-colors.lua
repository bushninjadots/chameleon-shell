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
