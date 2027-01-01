.pragma library

// PlainWords — panels speak in sentence case (DESIGN.md, "Panels speak plainly"). Settings still names its choices in
// capitals in many places, where the same word is also a key or a badge: say() is what is drawn of them.
//   say("ON THE EDGE") "On the edge"; say("BLUR ON · ANIMATED") "Blur on · Animated"; say("RELAY is a bar") "Relay is a bar"
// Short names everybody writes in capitals stay, and so does anything with a digit or a dot in it (HDMI-A-1, SYS.CFG).
var KEEP = ("AI AM API ASCII AUR BT CPU CTRL DNS DP DND EDP ESC FPS GIF GPU GTK HDMI HDR HEX HSL HZ ID IP IPC JPG KDE LED MPD MPRIS OCR OK OKLCH OLED OS PC PDF PM PNG "
    + "QR QT RAM RGB SSH SSID SVG TAB TTY UI URL USB UTC VPN VRR XYZ").split(" ").reduce(function (o, k) { o[k] = true; return o }, {})

function say(text) {
    var s = String(text === undefined || text === null ? "" : text), run = false      // run: the word before was in capitals too
    return s.replace(/[A-Za-z\u00c0-\u024f0-9][A-Za-z\u00c0-\u024f0-9.'’_-]*|[·:/|\n(]|[.!?](?=\s|$)|[^\s]/g, function (w) {
        if (!/^[A-Za-z\u00c0-\u024f0-9]/.test(w)) { run = false; return w }
        var bare = w.replace(/[.'’_-]+$/, "")
        if (/^\d+$/.test(bare)) { run = true; return w }                                   // "25 CHANGED": the sentence has begun
        if (bare === "WI-FI") { run = true; return "Wi-Fi" }
        if (/[a-z\u00df-\u00f6\u00f8-\u00ff]/.test(bare) || /\d|[._]/.test(bare)) { run = false; return w }
        if (bare.length === 1 && !run) { run = bare === "A" && /^[^a-z]*$/.test(s); return w }
        if (KEEP[bare]) { run = true; return w }
        var low = w.toLowerCase()
        if (run) { run = !/\.$/.test(w); return low }
        run = !/\.$/.test(w)
        return low.charAt(0).toUpperCase() + low.slice(1)
    })
}
