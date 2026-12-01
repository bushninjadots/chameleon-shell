-- Managed by Matugen for Chameleon Shell. Loaded after hyprland.lua; live-reloaded via post_hook.
hl.config({
    general = {
        col = {
            active_border = "rgba({{colors.primary.dark.hex_stripped}}ee)",
            inactive_border = "rgba({{colors.outline_variant.dark.hex_stripped}}44)",
        },
    },
    -- window groups (audit WF-14): theme roles instead of Hyprland's amber defaults, which read as the fault colour
    group = {
        col = {
            border_active = "rgba({{colors.primary.dark.hex_stripped}}ee)",
            border_inactive = "rgba({{colors.outline_variant.dark.hex_stripped}}44)",
            border_locked_active = "rgba({{colors.primary.dark.hex_stripped}}ee)",
            border_locked_inactive = "rgba({{colors.outline_variant.dark.hex_stripped}}44)",
        },
        groupbar = {
            font_family = "JetBrains Mono",
            text_color = "rgba({{colors.on_surface.dark.hex_stripped}}ff)",
            col = {
                active = "rgba({{colors.primary.dark.hex_stripped}}cc)",
                inactive = "rgba({{colors.surface_container_high.dark.hex_stripped}}cc)",
                locked_active = "rgba({{colors.primary.dark.hex_stripped}}cc)",
                locked_inactive = "rgba({{colors.surface_container_high.dark.hex_stripped}}cc)",
            },
        },
    },
})
