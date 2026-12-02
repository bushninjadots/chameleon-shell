import QtQuick

QtObject {
    id: root

    readonly property var defaults: ({
        bars: {
            top: {
                enabled: true,
                edge: "top",
                mode: "normal",
                shape: "islands",      // frameless | islands | pill | notch | full
                height: 30,
                gapsOut: 6,            // inset from screen edges (islands / pill / notch)
                islandGap: 8,
                exclusiveZone: true,
                notches: [],           // [{ edge:"bottom", pos:0.5, width:300, depth:28, slope:28, radius:0 }]
                left: ["workspaces"],
                center: ["bento", "clock"],
                right: ["net", "volume"],
                unused: ["settings"],
                reveal: {
                    mode: "all",             // all | center | left | right | center-left | center-right | edges
                    trigger: "pinned",       // pinned | module | edge
                    triggerModule: "clock",
                    origin: "center",        // center | edge | slide-y
                    openDelayMs: 60,
                    closeDelayMs: 650,
                    clickPin: true,
                    peekOnEvents: []         // notifications | volume | music | workspace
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
                    peekHoldMs: 3000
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
                    peekHoldMs: 3000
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
                notches: [],
                top: [],
                center: [],
                bottom: []
            }
        },
        corners: { tl: [], tr: [], bl: [], br: [] },
        cornerStyles: ({}),             // { tl: { style:"auto"|"chamfer"|"round"|"semicircle"|"concave", radius:28 } }
        clockFormat: "hh:mm AP",        // Qt date format for every bar clock (HH:mm = 24h, add :ss for seconds)
        clockTimezone: "",             // "" = local system time, or a zoneinfo name: "UTC", "Europe/Madrid"
        wallTransition: "wipe",         // wallpaper switch effect (services/wallpaper/WallTransition.js)
        wallTransitionMs: 700,          // its length
        moduleOverrides: {},            // { "top.right.net": { fill:"glass", border:"brackets", chamferSize:12, shapeOverride:"parallelogram" } }
        screenProfiles: {},            // { "DP-1": { barShape: "islands" } }
        weather: { city: "TARRAGONA", lat: 41.1189, lon: 1.2445 }
    })

    property var data: defaults

    function bar(barId) { return (data.bars || {})[barId] || {} }
    function screenProfile(outputName) { return (outputName && data.screenProfiles && data.screenProfiles[outputName]) || ({}) }
}
