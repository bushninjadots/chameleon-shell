.pragma library

function detect(win, discharging, playing, dnd, opts) {
    var o = opts || {}
    if (o.screenSharing) return "presentation"
    var app = String(win && win.class ? win.class : "").toLowerCase()
    if (/^(steam_app_\d+|gamescope|wine|lutris|heroic|bg3(_dx11)?\.exe|projectzomboid64(\.exe)?)$/.test(app) || o.game) return "gaming"
    if (dnd || o.focusTimer) return "focus"
    if (discharging) return "battery"
    if (/^(code|code-oss|vscodium|zed|dev\.zed\.zed|herdr-app|jetbrains-.+|neovide)$/.test(app)) return "coding"
    return playing ? "music" : "normal"
}

function allows(profile, kind, urgency) {
    if (profile === "presentation") return kind === "recording" || kind === "volume"
    if (kind === "notify") return urgency === "critical" || (profile !== "gaming" && profile !== "focus")
    if (kind === "music") return !["gaming", "focus", "coding"].includes(profile)
    if (kind === "workspace") return profile !== "gaming" && profile !== "focus"
    if (kind === "herdr") return profile !== "gaming" && profile !== "focus"
    if (kind === "transfer") return profile !== "gaming"
    return true
}
