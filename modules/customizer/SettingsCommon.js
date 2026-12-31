.pragma library

// SettingsCommon — what people look for in Settings, by the names they use for it. A setting's own label is short because its
// card says the rest ("Height" in Top bar); in a list on its own it says nothing. So these are the names search shows, the
// short list over each layer (modules/apart/ApartOften.qml) and the whole list under the search line (ApartCommon.qml).
// n: the name · w: other words for it · at: its page · c: the card · l: the setting in the card ("" = the card itself)
// Between equal hits the one listed first wins.
// g: the group it is listed under (a layer of ApartMath.js) · top: also over the words of its layer · off: said when it is hidden
// Checked by tools/settings-find-check.mjs: every one leads to a setting that is there.
var LIST = [
    { g: "light", top: 1, n: "Light or dark", w: "dark mode light mode theme night black white", at: "look/colours", c: "Colours", l: "Light or dark" },
    { g: "light", top: 1, n: "Colours", w: "colors accent scheme palette theme matugen", at: "look/colours", c: "Colours", l: "Colours from" },
    { g: "light", top: 1, n: "Text size", w: "font bigger smaller scale zoom large", at: "look/colours", c: "Text size and font", l: "Text size" },
    { g: "light", top: 1, n: "Font", w: "typeface text letters", at: "look/colours", c: "Text size and font", l: "Shell font" },
    { g: "light", top: 1, n: "Rounded corners", w: "corner radius round square cut", at: "look/shape", c: "Corners", l: "Corner preset" },
    { g: "light", top: 1, n: "Borders on or off", w: "remove no outline outlines lines all bar windows widgets panels", at: "home", c: "Desktop style", l: "Borders around" },
    { g: "light", n: "Border colours", w: "color outline outlines line bar panel", at: "look/colours", c: "Borders & outlines", l: "" },
    { g: "light", top: 1, n: "Shadows", w: "shadow drop glow depth", at: "look/shadows", c: "Shadow look", l: "" },
    { g: "light", n: "Fewer animations", w: "reduced motion disable off animation calm", at: "look/motion", c: "Motion", l: "Reduced motion" },
    { g: "light", top: 1, n: "Night light", w: "blue light warm evening gamma eyes", at: "look/colours", c: "Night light", l: "Night light" },

    { g: "bar", top: 1, n: "Bar position", w: "top bottom move place side dock floating edge", at: "bar/layout", c: "Top bar", l: "Edge placement" },
    { g: "bar", top: 1, n: "Bar height", w: "size thickness thick thin tall big small", at: "bar/layout", c: "Top bar", l: "Height" },
    { g: "bar", n: "Bar shape", w: "islands full notch frameless style", at: "bar/layout", c: "Top bar", l: "Bar shape" },
    { g: "bar", n: "Bar style", w: "vertical left right sideways relay classic look theme", at: "bar/layout", c: "Bar style", l: "Bar style" },
    { g: "bar", n: "Space around the bar", w: "margin padding spacing distance float", at: "bar/layout", c: "Top bar", l: "Gap around the bar" },
    { g: "bar", top: 1, n: "Hide the bar", w: "autohide auto-hide show reveal automatically hidden", at: "bar/layout", c: "Auto-hide", l: "" },
    { g: "bar", top: 1, n: "Bar border", w: "outline line edge width thickness color colour islands", at: "bar/style", c: "Bar and island style", l: "Border thickness" },
    { g: "bar", top: 1, n: "Button style", w: "buttons modules pill pills border fill rounding round key cap segments outline shape", at: "bar/style", c: "Bar and island style", l: "Button style" },
    { g: "bar", n: "Bar transparency and fill", w: "opacity background glass see-through color colour transparent", at: "look/shape", c: "Shell glass", l: "Opacity" },
    { g: "bar", top: 1, n: "Add, move or remove modules", w: "icons tray title system battery wifi volume workspaces widgets items order buttons spacing", at: "bar/modules", c: "Bar modules", l: "" },
    { g: "bar", top: 1, n: "Clock and date format", w: "12 24 hour 24h seconds time timezone am pm", at: "bar/modules", c: "Clock", l: "Clock format" },
    { g: "bar", n: "Workspace style", w: "numbers names dots pills", at: "bar/modules", c: "Bar modules", l: "Workspace style" },
    { g: "bar", n: "Icons only, or with text", w: "module labels names density icon short full", at: "bar/style", c: "Module text and extras", l: "Module text" },
    { g: "bar", top: 1, n: "Screen frame on or off", w: "bezel around screen remove edge", at: "bar/frame", c: "Screen frame", l: "Screen frame" },
    { g: "bar", top: 1, n: "Screen frame border", w: "bezel outline line edge width thickness color colour", at: "bar/frame", c: "Screen frame", l: "Screen frame border", off: "Turn the screen frame on, then its border shows here." },
    { g: "bar", n: "Screen frame thickness", w: "bezel width size thick thin", at: "bar/frame", c: "Screen frame", l: "Left & right thickness", off: "Turn the screen frame on, then its thickness shows here." },
    { g: "bar", n: "Screen frame colour", w: "bezel color fill background opacity transparent", at: "bar/frame", c: "Screen frame", l: "Fill style", off: "Turn the screen frame on, then its colour shows here." },
    { g: "bar", n: "Notch", w: "dynamic island pill", at: "bar/notch", c: "Notches", l: "" },

    { g: "windows", top: 1, n: "Space between windows", w: "gaps gap margin padding spacing inner outer", at: "windows/look", c: "Window effects", l: "Gaps between windows" },
    { g: "windows", top: 1, n: "Window border", w: "outline line edge width thickness size remove", at: "windows/frames", c: "Window borders", l: "Window border thickness" },
    { g: "windows", n: "Window border colour", w: "color active inactive focused outline", at: "look/colours", c: "Borders & outlines", l: "Focused window border colour" },
    { g: "windows", top: 1, n: "Window corners", w: "rounded round rounding radius square", at: "windows/look", c: "Window effects", l: "Window rounding" },
    { g: "windows", top: 1, n: "Window transparency", w: "opacity see-through transparent inactive active", at: "windows/look", c: "Window effects", l: "Focused window opacity" },
    { g: "windows", top: 1, n: "Window blur", w: "blurry frosted background glass", at: "windows/look", c: "Window effects", l: "Blur" },
    { g: "windows", top: 1, n: "Window animations", w: "open close move effects swipe", at: "windows/look", c: "Window animations", l: "" },
    { g: "windows", n: "Animation speed", w: "faster slower duration", at: "windows/look", c: "Window effects", l: "Animation speed" },
    { g: "windows", top: 1, n: "How windows are arranged", w: "tiling layout master dwindle scrolling split", at: "windows/layout", c: "Window layout", l: "" },

    { g: "wall", n: "Drawn wallpaper", w: "procedural animated live moving koi silk ascii", at: "desktop/wallpaper", c: "Procedural wallpaper", l: "" },
    { g: "wall", n: "Which wallpaper picker opens", w: "switcher skwd view", at: "desktop/wallpaper", c: "Wallpaper picker", l: "" },

    { g: "widgets", top: 1, n: "Add or move widgets", w: "place resize edit new remove clock", at: "desktop/widgets", c: "Desktop widgets", l: "Move and resize widgets" },
    { g: "widgets", top: 1, n: "Widget background", w: "box surface panel frameless transparent fill opacity", at: "desktop/widgets", c: "Desktop widgets", l: "Widget surface" },
    { g: "widgets", n: "Widget colours", w: "color text", at: "desktop/widgets", c: "Desktop widgets", l: "Widget colours" },
    { g: "widgets", top: 1, n: "Widget borders", w: "outline line edge", at: "home", c: "Desktop style", l: "Borders around" },
    { g: "widgets", top: 1, n: "App dock", w: "taskbar apps pinned icons bottom", at: "desktop/dock", c: "App dock", l: "App dock" },
    { g: "widgets", n: "Desk pet", w: "chameleon cham animal", at: "desktop/dock", c: "Desk pet", l: "Desk pet" },

    { g: "panels", top: 1, n: "Launcher style", w: "app menu start search apps", at: "panels/launcher", c: "Launcher", l: "Launcher style" },
    { g: "panels", top: 1, n: "Control center style", w: "quick settings centre", at: "panels/control", c: "Control center", l: "Control center style" },
    { g: "panels", top: 1, n: "Music player", w: "inkwell media song cover", at: "panels/music", c: "Inkwell music player", l: "" },
    { g: "panels", n: "Panel transparency", w: "opacity see-through transparent glass background notifications", at: "look/shape", c: "Shell glass", l: "Opacity" },

    { g: "machine", top: 1, n: "When the screen locks", w: "lock time timeout minutes idle after lockscreen", at: "system/screen", c: "Screen & lock", l: "Lock the screen" },
    { g: "machine", top: 1, n: "When the screen turns off", w: "screen off time idle display sleep dpms", at: "system/screen", c: "Screen & lock", l: "Turn the screen off" },
    { g: "machine", n: "When the computer sleeps", w: "suspend sleep hibernate idle", at: "system/screen", c: "Screen & lock", l: "Suspend" },
    { g: "machine", top: 1, n: "Keep the screen awake", w: "caffeine never sleep lock presentation", at: "system/screen", c: "Screen & lock", l: "Keep awake until I turn this off" },
    { g: "machine", top: 1, n: "Apps that start with the computer", w: "autostart startup login boot launch open automatically program programs", at: "system/start", c: "Apps that start with the computer", l: "" },
    { g: "machine", top: 1, n: "Mouse pointer size", w: "cursor bigger larger smaller arrow", at: "system/start", c: "Mouse pointer", l: "Pointer size" },
    { g: "machine", n: "Mouse pointer look", w: "cursor theme style arrow", at: "system/start", c: "Mouse pointer", l: "" },
    { g: "machine", top: 1, n: "Hot corners", w: "corner screen edge mouse push trigger active", at: "system/start", c: "Hot corners", l: "" },
    { g: "machine", n: "Game, focus and battery modes", w: "gaming performance saver power context profile coding", at: "home", c: "Context profile", l: "" },
    { g: "machine", n: "Privacy", w: "history tracking online", at: "system/screen", c: "Activity privacy", l: "" },
    { g: "machine", n: "Screen recording", w: "record video microphone capture fps", at: "system/screen", c: "Screen recording", l: "" },
    { g: "machine", top: 1, n: "Undo and reset", w: "restore default defaults back history", at: "system/history", c: "Reset", l: "" },
    { g: "machine", top: 1, n: "Keyboard shortcuts", w: "screenshot keybinds keys hotkeys binds super", at: "system/about", c: "Keyboard shortcuts and updates", l: "" },
    { g: "machine", n: "Update Chameleon", w: "updates upgrade version", at: "system/about", c: "Keyboard shortcuts and updates", l: "" }
]

// not settings, but people look here for them: search says where they are and opens it. act: SettingsSearchPopup.openDoor
var DOORS = [
    { g: "wall", n: "Change the wallpaper", w: "background picture image random choose", act: "wallpaper" },
    { g: "light", n: "Save or switch the whole look", w: "skins theme preset backup export setup", act: "skins" },
    { g: "bar", n: "Drag things on the bar", w: "edit bar move modules", act: "editBar" },
    { g: "machine", n: "Wi-Fi", w: "wifi network internet wireless vpn connection", act: "control", place: "Control center" },
    { g: "machine", n: "Bluetooth", w: "headphones devices pair", act: "control", place: "Control center" },
    { g: "machine", n: "Sound volume", w: "audio output speaker microphone mute mixer", act: "control", place: "Control center" },
    { g: "machine", n: "Screen brightness", w: "backlight display", act: "control", place: "Control center" },
    { g: "machine", n: "Displays and resolution", w: "monitor monitors scale scaling refresh rate hz", act: "displays", place: "Displays" },
    { g: "panels", n: "Notifications", w: "do not disturb dnd alerts toast", act: "notifs", place: "Notifications" },
    { g: "panels", n: "Equaliser", w: "equalizer bass treble eq", act: "music", place: "Full-screen player" },
    { g: "panels", n: "Clipboard", w: "copy paste history", act: "clipboard", place: "Launcher" },
    { g: "panels", n: "Notes", w: "note todo", act: "notes", place: "Notes" },
    { g: "machine", n: "Power off or restart", w: "power menu shutdown shut down reboot log out logout", act: "power", place: "Power menu" }
]

function of(g, topOnly) { return LIST.filter(function (c) { return c.g === g && (!topOnly || c.top) }) }
function doors(g) { return DOORS.filter(function (d) { return d.g === g }) }

// how well the words typed fit: 0 = not at all. Every word must begin a word of the name, or of its other words
function fit(q, c) {
    var name = c.n.toLowerCase().replace(/-/g, "").split(/[^a-z0-9]+/), more = c.w.split(" "), terms = q.replace(/(\w)-/g, "$1").split(" "), named = 0
    if (!q) return 0
    if (c.n.toLowerCase() === q) return 1500
    for (var i = 0; i < terms.length; i++) {
        var t = terms[i], one = t.length > 3 && t.charAt(t.length - 1) === "s" ? t.slice(0, -1) : t      // "borders" finds border
        var starts = function (w) { return w.indexOf(one) === 0 }
        if (name.some(starts)) named++
        else if (t.length < 2 || !more.some(starts)) return 0
    }
    // "screen off" as it stands beats the two words apart ("Screen frame on or off")
    var whole = terms.length > 1 && (" " + c.n.toLowerCase() + " " + c.w + " ").indexOf(" " + q) >= 0
    return 1100 + 200 * named / terms.length + (whole ? 150 : 0)
}
