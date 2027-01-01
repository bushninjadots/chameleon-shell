.pragma library

// The windows Hyprland blurs: every one drawn as smoked glass. A window with a name of its own belongs here or in CLEAR_NAMESPACES
// (tools/blur-list-check.mjs fails otherwise): glass that Hyprland does not blur shows the text behind it.
var BLUR_NAMESPACE_REGEX = "^chameleon-(bar|bottom-bar|cfg|edit|inspector|toasts?|launcher|notes-capture|notifications|deck|osd|power|privacy|setups|capture|wallpaper|workspaces|stash|corner-[a-z]+|(left|right)-rail|relay-bar|widgets|displays|drives|drive-toast|tasks|timeline|colorpicker|polkit|app-dock|notch-toolbar|prism-editor)$"

// Of those, the ones that draw the shadow of their own bar or panel (components/PanelShadows.qml): their frost starts where that ends
var SHADOW_NAMESPACE_REGEX = "^chameleon-(bar|bottom-bar|cfg|toasts|launcher|notifications|osd|power|privacy|setups|capture|stash|corner-(tl|tr|bl|br)|(left|right)-rail|displays|drives|drive-toast|timeline|colorpicker|app-dock)$"

// The windows that stay sharp on purpose: full-screen drawing you look through, backdrops with nothing behind them, and those
// that lie over a still picture of their own.
var CLEAR_NAMESPACES = ["launcher-clear", "album-ink", "bar-edge", "bezel", "caffeine", "cybergirl", "dropink", "focus", "frame-music", "frame-over", "frame-strip",
    "hot-corner", "idle-dim", "ink-flight", "inkwell", "lens", "notes-side", "perimeter-edit", "pet", "pet-crumb", "pet-menu", "pet-nest", "pet-peek", "pet-perch", "procwall",
    "skins", "sleeper", "snip", "visuals", "wallswap", "widget-shadow", "windowink"]

var PRESETS = ["default", "clear", "subtle", "high_contrast", "glass"]

var LAYER_NAMESPACES = [
    ["chameleon-bar", "subtle"],
    ["chameleon-bottom-bar", "subtle"],
    ["chameleon-cfg", "clear"],
    ["chameleon-launcher", "clear"],
    ["chameleon-deck", "clear"],
    ["chameleon-power", "clear"],
    ["chameleon-osd", "subtle"],
    ["chameleon-notifications", "subtle"],
    ["chameleon-widgets", "subtle"],
    ["chameleon-wallpaper", "subtle"]
]

function num(v, d, lo, hi) {
    var n = Number(v)
    if (!isFinite(n)) n = d
    if (lo !== undefined && n < lo) n = lo
    if (hi !== undefined && n > hi) n = hi
    return Math.round(n * 1000) / 1000
}

// frost: the opacity from which Hyprland blurs behind a window that draws a shadow (ShadowLook.frostFrom)
function blurLayerLua(frost) {
    return 'pcall(hl.layer_rule, { name = "chameleon-blur", match = { namespace = "'
        + BLUR_NAMESPACE_REGEX + '" }, blur = true, blur_popups = true, ignore_alpha = 0.05 }) '
        + 'pcall(hl.layer_rule, { name = "chameleon-blur-shadow", match = { namespace = "' + SHADOW_NAMESPACE_REGEX + '" }, ignore_alpha = ' + num(frost, 0.05, 0.05, 1) + ' }) '
        // the lock's ink takes over from the lock surface mid-frame: a fade of Hyprland's own would show the desktop first
        + 'pcall(hl.layer_rule, { name = "chameleon-lock-pour", match = { namespace = "^(chameleon-(lock-pour|ink-flight|visuals|visuals-picture|skins))$" }, no_anim = true })'
}

function luaLines(hg, isLight, loadInLua, frost) {
    if (!hg) return []
    var enabled = hg.enabled === true
    var lines = []
    // Never emit hl.plugin.load into chameleon-runtime.lua by default: loading hyprglass.so
    // inside hyprland.lua during initial boot freezes Hyprland. tools/hypr-glass-apply.sh
    // loads it via hyprctl after the compositor is running.
    if (enabled && loadInLua === true) {
        lines.push('if not (hl.plugin and hl.plugin.hyprglass) then pcall(hl.plugin.load, os.getenv("HOME") .. "/.local/lib/hyprland/plugins/hyprglass.so") end')
    }
    var preset = PRESETS.indexOf(hg.preset) >= 0 ? hg.preset : "glass"
    var theme = isLight ? "light" : "dark"
    var layersOn = enabled && hg.layers !== false
    var cfg = "{ enabled = " + (enabled ? "true" : "false")
        + ', default_theme = "' + theme + '"'
        + ', default_preset = "' + preset + '"'
        + ", blur_strength = " + num(hg.blurStrength, 2.0, 0, 4.0)
        + ", blur_iterations = " + Math.round(num(hg.blurIterations, 3, 1, 5))
        + ", refraction_strength = " + num(hg.refractionStrength, 1.2, 0, 4.0)
        + ", chromatic_aberration = " + num(hg.chromaticAberration, 0.65, 0, 1.5)
        + ", specular_strength = " + num(hg.specularStrength, 0.85, 0, 1.5)
        + ", glass_opacity = " + num(hg.glassOpacity, 0.92, 0.2, 1.0)
        + ", noise_strength = " + num(hg.noiseStrength, 0.0, 0, 0.4)
        + ", layers = { enabled = " + (layersOn ? "true" : "false") + " } }"
    var block = "if hl.plugin and hl.plugin.hyprglass then local hg = hl.plugin.hyprglass; hg.config(" + cfg + ")"
    if (layersOn) {
        for (var i = 0; i < LAYER_NAMESPACES.length; i++) {
            block += '; hg.layer("' + LAYER_NAMESPACES[i][0] + '", { preset = "' + LAYER_NAMESPACES[i][1] + '", mask_threshold = ' + (new RegExp(SHADOW_NAMESPACE_REGEX).test(LAYER_NAMESPACES[i][0]) ? num(frost, 0.05, 0.05, 1) : 0.05) + ' })'
        }
    }
    block += " end"
    lines.push(block)
    return lines
}
