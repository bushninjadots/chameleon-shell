// oklch-check.mjs — services/theme/Oklch.js: round trip, gamut, the chassis ladder, signal vs prism, prism hue gaps.
import { readFileSync } from "node:fs"
import vm from "node:vm"
const src = readFileSync(new URL("../services/theme/Oklch.js", import.meta.url), "utf8").replace(/^\.pragma library/m, "")
const ctx = {}; vm.createContext(ctx); vm.runInContext(src, ctx)
const K = ctx
let fails = 0
const ok = (c, m) => { if (!c) { fails++; console.error("FAIL", m) } }
const hex = h => ({ r: parseInt(h.slice(1, 3), 16) / 255, g: parseInt(h.slice(3, 5), 16) / 255, b: parseInt(h.slice(5, 7), 16) / 255, a: 1 })
const near = (a, b, e = 0.004) => Math.abs(a.r - b.r) < e && Math.abs(a.g - b.g) < e && Math.abs(a.b - b.b) < e

for (const h of ["#FF4D29", "#B8FF2C", "#111214", "#F2F2F0", "#3355FF", "#FFB4AB", "#000000", "#FFFFFF"]) {
  const c = hex(h); ok(near(K.fromOklch(K.toOklch(c)), c), "round trip " + h)
}
const wild = K.fromOklch({ l: 0.7, c: 0.4, h: 150 })
ok(["r", "g", "b"].every(k => wild[k] >= 0 && wild[k] <= 1), "gamut clamp stays in sRGB")
ok(Math.abs(K.toOklch(wild).h - 150) < 3, "gamut clamp keeps hue")

for (const h of ["#2A1412", "#101830", "#202008"]) {
  const lad = K.ladder(hex(h)).map(c => K.toOklch(c))
  ok(Math.abs((lad[1].l - lad[0].l) - (lad[2].l - lad[1].l)) < 0.01, "ladder even steps " + h)
  ok(lad[0].l < lad[1].l && lad[1].l < lad[2].l, "ladder rises " + h)
}

for (const light of [false, true]) {
  for (const contrast of [-1, -0.5, 0, 0.18, 0.5, 1]) {
    const ramp = K.ladder(hex("#101114"), light, { contrast }).map(c => K.toOklch(c).l)
    const [a, b, c] = ramp
    ok(a < b && b < c && Math.abs((b - a) - (c - b)) < 0.012,
       "distinct surface steps at contrast " + contrast + " light=" + light)
  }
}

// Match / Image use the original seed even when the palette has no prism tokens.
const seeded = seed => K.accents({ signal: hex("#ff8575"), seed: hex(seed),
  adjustments: { saturation: 0.55, contrast: 0.18 } }, false)
const red = seeded("#a80e0f"), blue = seeded("#0033ff"), pastel = seeded("#ffb4ab")
ok(near(red.primary, hex("#db000d"), 0.015), "deep red rim stays red")
ok(red.signal.r > 0.95 && red.signal.g < 0.3 && red.signal.b < 0.3, "red selection before contrast floor")
ok(blue.primary.b > 0.95 && blue.primary.r < 0.25, "blue rim stays saturated")
ok(pastel.primary.g > 0.6 && pastel.primary.b > 0.6, "pastel rim stays light")

// Matugen-like salmon palette: signal == primary, secondary / tertiary within a few degrees
const pri = hex("#FFB4AB"), sec = hex("#E7BDB7"), ter = hex("#E0C38C")
const r = K.accents({ signal: pri, primary: pri, secondary: sec, tertiary: ter })
const S = K.toOklch(r.signal), P = K.toOklch(r.primary), Se = K.toOklch(r.secondary), T = K.toOklch(r.tertiary)
ok(S.c > P.c * 1.6, "signal clearly more vivid than the prism (" + S.c.toFixed(3) + " vs " + P.c.toFixed(3) + ")")
ok(Math.abs(P.l - K.toOklch(pri).l) < 0.01, "prism keeps its lightness")
ok(K.hueDist(Se.h, P.h) >= K.MIN_GAP - 1, "secondary >= MIN_GAP from primary (" + K.hueDist(Se.h, P.h).toFixed(1) + ")")
ok(K.hueDist(T.h, P.h) >= K.MIN_GAP - 1 && K.hueDist(T.h, Se.h) >= K.MIN_GAP - 1, "tertiary apart from both")

// a preset with its own distinct signal and prism: left alone
const p2 = K.accents({ signal: hex("#FF4D29"), primary: hex("#3355FF"), secondary: hex("#33FFAA"), tertiary: hex("#FFDD33") })
ok(near(p2.signal, hex("#FF4D29")) && near(p2.primary, hex("#3355FF")), "distinct preset accents unchanged")
ok(near(p2.secondary, hex("#33FFAA")) && near(p2.tertiary, hex("#FFDD33")), "already-separated prism unchanged")

const sh = K.shift(hex("#FF4D29"), { hue: 0, saturation: 0, contrast: 0 })
ok(near(sh, hex("#FF4D29")), "zero shift is identity")
const sh2 = K.toOklch(K.shift(hex("#FF4D29"), { hue: 120, saturation: 0, contrast: 0 }, true))
ok(K.hueDist(sh2.h, (K.toOklch(hex("#FF4D29")).h + 120) % 360) < 3, "hue shift turns in OKLCH")

// a green palette: the signal sits on chartreuse; nominal moves to mint and keeps a lightness gap
const gs = hex("#4DCA00"), sem = K.semantics({ signal: gs, nominal: hex("#B8FF2C"), warning: hex("#FFB800") })
const N = K.toOklch(sem.nominal), G = K.toOklch(gs)
ok(K.hueDist(N.h, G.h) >= 30 && N.h >= 117 && N.h <= 179, "nominal leaves the signal, stays in its band (h " + N.h.toFixed(0) + ")")
ok(Math.abs(N.l - G.l) >= 0.11, "nominal keeps a lightness gap from the signal")
ok(near(sem.warning, hex("#FFB800")), "warning untouched when already apart")
// an amber palette: warning moves to the other end of its band
const as = hex("#E8A33A"), sem2 = K.semantics({ signal: as, nominal: hex("#B8FF2C"), warning: hex("#FFB800") })
const W = K.toOklch(sem2.warning)
ok(W.h >= 61 && W.h <= 96 && K.hueDist(W.h, K.toOklch(as).h) > K.hueDist(K.toOklch(hex("#FFB800")).h, K.toOklch(as).h), "warning moves away within amber")
// the default vermilion: nothing moves
const sem3 = K.semantics({ signal: hex("#FF4D29"), nominal: hex("#B8FF2C"), warning: hex("#FFB800") })
ok(near(sem3.nominal, hex("#B8FF2C")) && near(sem3.warning, hex("#FFB800")), "vermilion signal leaves semantics alone")

// a dark teal wallpaper in light mode: Matugen's own light accent is grey, so the hue comes from the wallpaper; a grey wallpaper stays grey
const pale = (hint, adjustments = {}, signal = "#6b6b6b") => K.accents({ signal: hex(signal), primary: hex("#737373"), hint: hint && hex(hint), adjustments }, true)
const teal = K.toOklch(pale("#091d22").signal), rim = K.toOklch(pale("#091d22").primary)
ok(teal.c > 0.07 && K.hueDist(teal.h, K.toOklch(hex("#091d22")).h) < 12 && rim.c < teal.c, "a light accent without a hue takes the wallpaper's")
ok(K.toOklch(pale("#202020").signal).c < 0.01 && K.toOklch(pale(null).signal).c < 0.01, "a grey wallpaper keeps a grey accent")
ok(near(pale("#091d22", {}, "#00687a").signal, hex("#00687a")), "an accent with a hue of its own stays")
ok(K.toOklch(pale("#091d22", { saturation: -1 }).signal).c < 0.01, "the saturation slider still takes the colour away")

const ma = hex("#FF4D29"), mb = hex("#3355FF")
ok(near(K.mix(ma, mb, 0), ma) && near(K.mix(ma, mb, 1), mb), "mix endpoints")
const mid = K.toOklch(K.mix(ma, mb, 0.5)), la = K.toOklch(ma).l, lb = K.toOklch(mb).l
ok(Math.abs(mid.l - (la + lb) / 2) < 0.01, "mix midpoint at the mean lightness")

if (fails) { console.error(fails + " failed"); process.exit(1) }
console.log("oklch-check: all passed")
