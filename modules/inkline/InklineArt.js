.pragma library

// InklineArt — the pictures the ink makes in the bar's panels, on a 200 x 200 sheet. Flat shapes in the theme's colours; what stays
// clear gets no ink. k: { ink, soft, text, sub, faint, warn }.

var TAU = Math.PI * 2

function disc(c, k, x, y, r) { c.fillStyle = k; c.beginPath(); c.arc(x, y, r, 0, TAU); c.fill() }
function ring(c, k, w, x, y, r, a, b) { c.strokeStyle = k; c.lineWidth = w; c.lineCap = "round"; c.beginPath(); c.arc(x, y, r, a === undefined ? 0 : a, b === undefined ? TAU : b); c.stroke() }
function stroke(c, k, w, pts) { c.strokeStyle = k; c.lineWidth = w; c.lineCap = "round"; c.lineJoin = "round"; c.beginPath(); trace(c, pts); c.stroke() }
function shape(c, k, pts) { c.fillStyle = k; c.beginPath(); trace(c, pts); c.closePath(); c.fill() }
function trace(c, pts) { for (var i = 0; i < pts.length; i++) i ? c.lineTo(pts[i][0], pts[i][1]) : c.moveTo(pts[i][0], pts[i][1]) }
function box(c, k, x, y, w, h, r) { c.fillStyle = k; c.beginPath(); c.roundedRect(x, y, w, h, r, r); c.fill() }
function without(c, fn) { c.globalCompositeOperation = "destination-out"; fn(); c.globalCompositeOperation = "source-over" }
// ink that fills from the bottom, its surface a little uneven
function fill(c, k, y, lift) {
    c.fillStyle = k; c.beginPath(); c.moveTo(0, 200)
    for (var x = 0; x <= 200; x += 5) c.lineTo(x, y + Math.sin(x * 0.06 + y * 0.09) * lift)
    c.lineTo(200, 200); c.closePath(); c.fill()
}

function draw(c, kind, s, k) { if (pics[kind]) { c.save(); pics[kind](c, s, k); c.restore() } }

var pics = {
    time: function (c, s, k) {
        if (s.sand >= 0) return hourglass(c, s.sand, k)
        ring(c, k.sub, 4, 100, 100, 94)
        for (var i = 0; i < 12; i++) {
            var a = i / 12 * TAU, q = i % 3 ? 78 : 68
            stroke(c, k.text, i % 3 ? 5 : 8, [[100 + Math.sin(a) * q, 100 - Math.cos(a) * q], [100 + Math.sin(a) * 84, 100 - Math.cos(a) * 84]])
        }
        var M = s.m / 60 * TAU, H = ((s.h % 12) + s.m / 60) / 12 * TAU
        stroke(c, k.text, 13, [[100, 100], [100 + Math.sin(H) * 42, 100 - Math.cos(H) * 42]])
        stroke(c, k.ink, 9, [[100, 100], [100 + Math.sin(M) * 62, 100 - Math.cos(M) * 62]])
        disc(c, k.ink, 100, 100, 10)
    },
    volume: function (c, s, k) {
        var v = s.muted ? 0 : s.v
        ring(c, k.sub, 4, 100, 100, 94)
        c.save(); c.beginPath(); c.arc(100, 100, 86, 0, TAU); c.clip()
        if (v > 0.005) fill(c, k.ink, 187 - 174 * v, 5 * Math.min(1, v * 8))
        c.restore()
        shape(c, k.text, [[50, 84], [68, 84], [92, 62], [92, 138], [68, 116], [50, 116]])
        if (s.muted) { stroke(c, k.text, 9, [[112, 86], [140, 114]]); stroke(c, k.text, 9, [[140, 86], [112, 114]]) }
        else for (var i = 0; i < 3; i++) if (v > i * 0.33 + 0.01) ring(c, k.text, 8, 94, 100, 24 + i * 19, -0.72, 0.72)
    },
    net: function (c, s, k) {
        disc(c, s.on ? k.ink : k.sub, 100, 160, 14)
        for (var i = 0; i < 3; i++) ring(c, s.on && s.bars > i * 0.33 ? k.ink : k.faint, 17, 100, 160, 42 + i * 38, -Math.PI * 0.76, -Math.PI * 0.24)
        if (!s.on) stroke(c, k.warn, 11, [[40, 40], [160, 170]])
    },
    battery: function (c, s, k) {
        box(c, k.sub, 78, 4, 44, 16, 5)
        box(c, k.text, 44, 18, 112, 178, 18)
        without(c, function () { box(c, k.text, 52, 26, 96, 162, 12) })
        c.save(); c.beginPath(); c.roundedRect(56, 30, 88, 154, 10, 10); c.clip()
        var y = 184 - 154 * s.f
        if (!s.has) stroke(c, k.sub, 9, [[74, 140], [126, 74]])
        else if (s.low) for (var i = -10; i < 12; i++) shape(c, k.warn, [[40 + i * 22, 190], [51 + i * 22, 190], [51 + i * 22 + (190 - y) * 0.6, y], [40 + i * 22 + (190 - y) * 0.6, y]])
        else fill(c, k.ink, y, 4)
        c.restore()
        if (s.charging) shape(c, k.text, [[108, 64], [74, 116], [98, 116], [90, 156], [126, 102], [101, 102]])
    },
    weather: function (c, s, k) {
        var i, icon = s.icon
        function sun(x, y, r) {
            disc(c, k.ink, x, y, r)
            for (var i = 0; i < 12; i++) { var a = i / 12 * TAU; stroke(c, k.ink, 7, [[x + Math.cos(a) * (r + 14), y + Math.sin(a) * (r + 14)], [x + Math.cos(a) * (r + 28), y + Math.sin(a) * (r + 28)]]) }
        }
        function moon(x, y, r) { disc(c, k.text, x, y, r); without(c, function () { disc(c, k.text, x + r * 0.46, y - r * 0.3, r * 0.88) }) }
        function cloud(f, x, y, z) { disc(c, f, x, y, 30 * z); disc(c, f, x + 34 * z, y - 16 * z, 36 * z); disc(c, f, x + 72 * z, y, 28 * z); box(c, f, x - 4 * z, y, 80 * z, 29.5 * z, 10) }
        if (icon === "sun") return sun(100, 100, 46)
        if (icon === "moon") { moon(92, 100, 68); [[150, 60, 5], [172, 110, 4], [160, 160, 5], [120, 26, 3]].forEach(function (d) { disc(c, k.ink, d[0], d[1], d[2] + 1) }); return }
        if (icon === "fog") { for (i = 0; i < 5; i++) stroke(c, i % 2 ? k.ink : k.text, 12, [[28 + (i % 2) * 18, 48 + i * 27], [172 - (i % 3) * 14, 48 + i * 27]]); return }
        var wet = icon === "rain" || icon === "snow" || icon === "storm", top = wet ? 82 : 116
        if (icon === "partly") {
            s.day ? sun(134, 64, 32) : moon(134, 66, 40)
            without(c, function () { cloud(k.text, 42, top - 2, 1.28) })
        }
        cloud(wet ? k.sub : k.text, 46, top, 1.18)
        if (icon === "storm") shape(c, k.warn, [[112, 118], [82, 158], [102, 158], [92, 192], [128, 146], [106, 146]])
        else if (icon === "rain") for (i = 0; i < 15; i++) { var x = 44 + (i % 5) * 28 + Math.floor(i / 5) * 8, y = 132 + Math.floor(i / 5) * 23; stroke(c, k.ink, 6, [[x, y], [x - 5, y + 13]]) }
        else if (icon === "snow") for (i = 0; i < 15; i++) disc(c, k.ink, 42 + (i % 5) * 28 + Math.floor(i / 5) * 9, 138 + Math.floor(i / 5) * 23, 5.5)
    },
    bell: function (c, s, k) {
        var f = s.count > 0 && !s.dnd ? k.ink : k.sub
        c.fillStyle = f; c.beginPath(); c.moveTo(24, 146)
        c.bezierCurveTo(52, 124, 40, 92, 48, 70); c.bezierCurveTo(56, 36, 144, 36, 152, 70); c.bezierCurveTo(160, 92, 148, 124, 176, 146)
        c.closePath(); c.fill()
        disc(c, k.text, 100, 166, 15); disc(c, f, 100, 34, 11)
        if (s.dnd) { without(c, function () { stroke(c, k.text, 26, [[36, 26], [166, 176]]) }); stroke(c, k.text, 10, [[36, 26], [166, 176]]) }
    },
    power: function (c, s, k) {
        ring(c, k.sub, 16, 100, 106, 70, -Math.PI * 0.3, Math.PI * 1.3)
        if (s.hold > 0) ring(c, k.ink, 16, 100, 106, 70, -Math.PI * 0.3, -Math.PI * 0.3 + 1.6 * Math.PI * s.hold)
        stroke(c, k.ink, 17, [[100, 18], [100, 92]])
    }
}

function hourglass(c, left, k) {
    box(c, k.text, 42, 8, 116, 14, 6); box(c, k.text, 42, 178, 116, 14, 6)
    var glass = [[54, 26], [146, 26], [146, 48], [108, 100], [146, 152], [146, 174], [54, 174], [54, 152], [92, 100], [54, 48]]
    c.save(); c.beginPath(); trace(c, glass); c.closePath(); c.clip()
    c.fillStyle = k.ink
    c.fillRect(40, 100 - 70 * left, 120, 70 * left)
    c.beginPath(); trace(c, [[30, 200], [170, 200], [140, 176 - 60 * (1 - left)], [100, 168 - 62 * (1 - left)], [60, 176 - 60 * (1 - left)]]); c.closePath(); c.fill()
    if (left > 0.01) c.fillRect(97, 96, 6, 80)
    c.restore()
    glass.push(glass[0])
    stroke(c, k.sub, 5, glass)
}
