import QtQuick

QtObject {
    id: root

    readonly property var defaults: ({
        bars: {
            top: {
                enabled: true,
                edge: "top",
                mode: "normal",
                shape: "islands",      // frameless | islands | pill | notch | full | cutout | pill-only
                height: 30,
                gapsOut: 6,            // inset from screen edges (islands / pill / notch)
                islandGap: 8,
                exclusiveZone: true,
                notches: [],           // [{ edge:"bottom", pos:0.5, width:300, depth:28, slope:28, radius:0 }]
                left: ["workspaces", "pinned"],
                center: ["bento", "clock"],
                right: ["net", "volume"],
                reveal: {
                    mode: "all",             // all | none (hides altogether, bar/BarAway.qml) | center | left | right | center-left | center-right | edges
                    byPointer: true,         // none: the pointer at the edge brings it out, `reach` px away from it
                    reach: 8,
                    trigger: "pinned",       // pinned | module | edge
                    triggerModule: "clock",
                    origin: "center",        // center | edge | slide-y
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    clickPin: true,
                    peekOnEvents: []         // notifications | volume | music | workspace
                },
                prism: {                     // chameleon-66b: centre section as a rolling prism island (PrismStrip)
                    enabled: false,
                    faces: [],               // [{ name: "SYS", keys: ["net", "volume"] }]; empty = PrismMath.DEFAULT_FACES
                    home: 0,
                    feel: "snappy",          // snappy | dial | heavy | wobbly
                    homeDelay: 6,            // s back to the home face; 0 = stay
                    tilt: 6,                 // degrees of hover tilt
                    react: true,             // answer events (music, workspace, volume, alerts, battery, net, updates)
                    eventAction: "flash",    // flash (tile pop-in) | roll (roll the prism to that face)
                    reactEvents: ["music", "workspace", "volume", "notifications", "battery", "net", "updates"],
                    showTag: true,           // show the face label ("NOW", "GO", "ALERTS")
                    showPips: true,          // subtle clickable face indicator
                    pipStyle: "dots",        // bars | dots | fraction | ticks
                    pipPos: "side",          // bottom | side
                    sheen: true,             // directional glass sheen sweeping across rolling faces
                    flashSec: 3.5,           // how long an event flash stays up
                    pad: 16,                 // horizontal end padding inside each prism island (px)
                    slant: 0                 // px its free ends lean in, where the bar touches the screen's edge
                },
                notchMotion: {
                    behavior: "static",      // static | fold-in | extend | fold-away
                    trigger: "hover+click",  // hover | click | hover+click | event
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    extendDepth: 22,
                    extendWidth: 140,
                    modules: [],
                    peekOnEvents: ["notifications", "volume", "music"],
                    peekHoldMs: 3000,
                    ticker: { notifications: true, music: true, lyrics: false, style: "fade", depth: 8 }   // one-line note in the first bay (NotchTicker)
                }
            },
            bottom: {
                enabled: true,
                edge: "bottom",
                mode: "off",           // off | ruler | islands | dock | notched
                shape: "islands",
                attach: "flush",       // floating | flush | center-flush
                height: 22,
                gapsOut: 6,
                islandGap: 8,
                exclusiveZone: true,
                notches: [
                    { edge: "top", pos: 0.5, width: 260, depth: 12, slope: 12, radius: 0 }
                ],
                left: [],
                center: ["visualizer"],
                right: [],
                reveal: {
                    mode: "all",
                    byPointer: true, reach: 8,
                    trigger: "pinned",
                    triggerModule: "visualizer",
                    origin: "center",
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    clickPin: true,
                    peekOnEvents: []
                },
                notchMotion: {
                    behavior: "static",
                    trigger: "hover+click",
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    extendDepth: 20,
                    extendWidth: 140,
                    modules: [],
                    peekOnEvents: ["notifications", "volume", "music"],
                    peekHoldMs: 3000,
                    ticker: { notifications: true, music: true, lyrics: false, style: "fade", depth: 8 }   // one-line note in the first bay (NotchTicker)
                }
            },
            left: {
                enabled: true,
                edge: "left",
                shape: "islands",
                attach: "floating",
                width: 38,
                gapsOut: 6,
                islandGap: 8,
                exclusiveZone: true,
                reveal: { mode: "all", byPointer: true, reach: 8, openDelayMs: 60, closeDelayMs: 650 },     // all | none
                notches: [],
                top: [],
                center: [],
                bottom: []
            },
            right: {
                enabled: true,
                edge: "right",
                shape: "islands",
                attach: "floating",
                width: 38,
                gapsOut: 6,
                islandGap: 8,
                exclusiveZone: true,
                reveal: { mode: "all", byPointer: true, reach: 8, openDelayMs: 60, closeDelayMs: 650 },     // all | none
                notches: [],
                top: [],
                center: [],
                bottom: []
            }
        },
        corners: { tl: [], tr: [], bl: [], br: [] },
        // pen.dev sandbox ports: themed bars replace the top DynamicBar (presets set bars.top.enabled false)
        barStyle: "classic",            // classic | relay (Overcast Relay console)
        appImageAutoRegister: false,    // explicit consent for automatic AppImage desktop entries
        translationMyMemory: false,
        look: "",                      // the look last applied (presets/<id>.json); "" = none
        launcherStyle: "inkform",       // classic | inkform (Arrival living-ink launcher)
        inkLevel: "full",               // full | light | off: all the ink in the shell at once (services/InkLevel.qml)
        inkBackdrop: "ribbons",
        pointerInk: "subtle",
        inkGlyph: "morph",
        arrivalMode: "hybrid",
        arrivalIntensity: 0.8,
        textSize: "normal",             // normal | large | larger: every text size x1, x1.15, x1.3 (Theme.textScale)
        launcherSilk: "on",             // off | on | music: SilkField under the Inkform launcher (modules/launcher/InkformSilk.qml)
        launcherBackdrop: "backdrop",   // Inkform launcher backdrop: backdrop (dim + SilkField) | transparent
        wallpaperPicker: "chameleon",  // skwd | chameleon
        wallView: "darkroom",           // darkroom | slices | depth | hex | wall | sandy | hand | collection
        wallBackdrop: "backdrop",       // wallpaper switcher backdrop: backdrop (dim + SilkField) | transparent
        overviewInk: "full",            // off | subtle | full (Spatial overview living-ink particles & tendrils)
        settingsLook: "apart",          // how Settings opens: apart (the desktop comes apart into layers, modules/apart) | window
        overviewLook: "room",           // the workspace overview (Super+Tab): room (windows in depth, modules/overview/room) | canvas (cards around a spine)
        skin: "none",                   // none | relay
        penBar: {},                     // themed bar geometry { edge, height, inset, length }; unset keys = the look's own (modules/PenBar.js)
        activityTracking: true,         // local estimated active minutes
        activityTrackApps: true,        // local app-class attribution, optional
        mediaOnline: true,              // look up missing cover art (iTunes/Deezer/MusicBrainz) and lyrics (LRCLIB); load https player art
        notifKeep: true,                // the last 50 notifications stay after a restart (services/notify/NotifStore.qml)
        contextProfile: "off",
        contextAdaptVisuals: true,
        contextAutoPower: false,
        batterySaver: true,             // on battery without a mode of your own: as the battery mode
        contextOverrides: ({}),
        activityPill: {
            enabled: false,
            magneticLean: true,
            lyrics: false,
            visualiser: "off",          // off | lightning | storm | the desktop visualiser's styles
            visualiserSize: "medium",   // small | medium | large
            visualiserStays: true,      // keeps a notch open while music plays
            holdMs: 3000,
            events: ["music", "notifications", "volume", "charging", "workspace", "herdr", "recording", "timer"]
        },
        switcherStyle: "overview",      // workspace switcher (Super+W): overview (miniatures) | index (typographic list, sandbox wsindex.js)
        profile: { name: "" },          // Control Hub display name (the banner image is ControlCenterService.bannerPath, shared with Bento)
        deskWidgets: { enabled: false, x: 64, y: 120 },   // plain desktop clock/date/sparklines on the wallpaper (sandbox widgets.js)
        appDock: { enabled: false, autoHide: true, iconSize: 38, magnification: true, showRunning: true },   // auto-hide bottom floating app dock
        shadows: { look: "auto", size: 1, strength: 1, drop: 1, focusedOnly: false, side: 0, skip: [], lines: false, light: "mouse", part: true, rise: true, music: false, parts: {}, edges: {} },   // the shadow of app windows (services/shadow/ShadowLook.js; on or off: hypr decoration.shadow_enabled). look: auto (as the wallpaper) | soft | halo | hard; size, strength, drop: times the look's own; skip: window classes without one; light: above | mouse | day, part, rise, music: how alive the widgets' shadows are (services/ShadowLight.qml); lines: borders everywhere, edges: { bar, frame, windows, widgets, panels }: or only there (services/shadow/DeskStyle.js); parts: { bar: { look, size, strength, drop, side } }, what one part has on top of that (ShadowLook.PARTS); side: how far to the right, -2 to 2; lines: true brings back the borders of windows, widgets, bars and panels
        deskHud: false,                 // Overcast Relay desktop widgets (dot-matrix clock, dial, readouts)
        inkwell: { enabled: false, place: "bottom-left", closed: "well", size: 150, openSize: 480, trigger: "click", cover: "sharp", show: "cover", look: "tunnel" },   // Inkwell, the music player. place: a corner, top or bottom; closed: well | drop | hidden; size / openSize: its circle (px); cover: sharp | ink | theme; show: cover | visuals (the visualiser in the round cover, its look: a visuals look, or change)
        player: { look: "record" },     // the full-screen music player (modules/music). look: record | water | glass
        visuals: { look: "tunnel", auto: true, every: 25, colours: "wallpaper", calm: false },   // the visualiser screen (modules/visuals). every: seconds before the look changes by itself; colours: wallpaper | all
        inkline: { enabled: false, show: true, line: "song", sound: true, pictures: true, news: true, search: "bar" },   // Inkline, the ink line along the bar. show: the line itself, false leaves all the rest. line: song | day | none; search: bar (the Inkform launcher hangs from the bar) | own
        wallProcedural: "",             // "" (image wallpaper) | faultline | silk | koi | ascii (old names resolve to null)
        recording: { sound: true, mic: false, cursor: true, fps: 60 },   // screen recordings (tools/record.sh)
        pointer: { size: 0, theme: "", was: 0 },   // the mouse pointer (PointerService): 0 and "" = as your Hyprland settings have it; was: the size before the first change
        hotCorners: { tl: "none", tr: "none", bl: "none", br: "none", wait: "short" },   // what a corner opens (services/settings/Corners.js)
        startApps: [],                  // desktop entries opened once after a login (StartAppsService)
        games: { pause: true, apps: [], pins: [], folders: [], placed: false },   // placed: the gamepad was put on the bar once; pins and folders: services/GameLibrary.qml; full-screen games pause the wallpaper and effects; apps: window classes you added (GameService)
        cornerStyles: ({}),             // { tl: { style: "auto"|"quarter"|"bracket"|"wedge"|"island" }, room: true } (room: windows keep clear of the pieces, bar/CornerRoom.qml)
        clockFormat: "hh:mm AP",        // Qt date format for every bar clock (HH:mm = 24h, add :ss for seconds)
        clockTimezone: "",             // "" = local system time, or a zoneinfo name: "UTC", "Europe/Madrid"
        weather: { place: "", units: "metric" },   // weather module: place = city or "lat,lon" ("" = the timezone's city); metric | imperial
        wallTransition: "wipe",         // wallpaper switch effect (services/wallpaper/WallTransition.js)
        wallTransitionMs: 700,          // its length
        moduleOverrides: {},            // { "top.right.net": { fill:"glass", border:"hairline", chamferSize:12, shapeOverride:"parallelogram" } }
        screenProfiles: {}             // { "DP-1": { barShape: "islands" } }
    })

    property var data: defaults

    function bar(barId) { return (data.bars || {})[barId] || {} }
    function screenProfile(outputName) { return (outputName && data.screenProfiles && data.screenProfiles[outputName]) || ({}) }
}
