.pragma library

// Hyprlang accepts gradients as a space-separated string. Hyprland's Lua
// config API requires its typed { colors, angle } representation instead.
function luaGradient(value) {
    if (value && typeof value === "object" && Array.isArray(value.colors)) return value
    if (typeof value !== "string") return value

    const colors = value.match(/(?:rgba|rgb)\([^)]*\)/gi)
    if (!colors || colors.length < 2) return value

    const angleMatch = value.match(/(-?\d+(?:\.\d+)?)\s*deg\b/i)
    const result = { colors: colors }
    if (angleMatch) result.angle = Number(angleMatch[1])
    return result
}

function borderGradient(colors, angle, lua) {
    const stops = Array.isArray(colors) ? colors.slice() : []
    if (lua) return { colors: stops, angle: Number(angle) || 0 }
    return stops.join(" ") + " " + (Number(angle) || 0) + "deg"
}
