#!/usr/bin/env node
// album-ink-check — cases for services/media/AlbumInk.js: when the album cover in ink is there, how it changes with the song, and
// what is drawn; and that the shell offers it, off until chosen.
// Run: node tools/album-ink-check.mjs   (exit 1 on any failure)
import { readFileSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const A = {}
vm.runInNewContext(read("services/media/AlbumInk.js").replace(/^\.pragma library\s*$/m, ""), A)
let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
// the figure's side of it: a new cover is read into the picture that is not shown, and the song grows older
const play = (s, secs, o) => {
    let state = 0
    for (let t = 0; t < secs; t += 1 / 60) {
        if (o.cover && s.morph === 0 && s.have[s.face] !== o.cover) s.have[1 - s.face] = o.cover
        o.age += 1 / 60
        state = A.step(s, 1 / 60, o)
    }
    return state
}
const song = more => ({ ...A.tidy({}), cover: "a", playing: true, age: 0, progress: 0, level: 0, still: false, ...more })
const shown = s => s.have[s.face]

let s = A.make(4), o = song({ cover: "" })
check("without a song nothing moves and nothing is drawn", play(s, 2, o) === 0 && s.form === 0, s.form)
o = song()
check("a song starts: its cover gathers, then only drifts", play(s, 4, o) === 1 && s.form === 1 && shown(s) === "a", [s.form, shown(s)])
play(s, 100, o)
check("until the next song it stays", s.form === 1, s.form)
o.cover = "b"; o.age = 0; play(s, 1, o)
check("the next song: it turns into the next cover while it stays whole", s.form === 1 && s.morph > 0.3 && s.morph < 0.7 && shown(s) === "a", [s.form, s.morph])
o.cover = "c"; play(s, 0.5, o)
check("a song skipped in the middle of that waits for its turn", shown(s) === "a" || shown(s) === "b", shown(s))
play(s, 5, o)
check("and is there in the end", shown(s) === "c" && s.morph === 0 && s.form === 1, [shown(s), s.morph])
o.swap = "leave"; o.cover = "d"; let low = 1, early2 = false
for (let i = 0; i < 400; i++) { play(s, 0.02, o); low = Math.min(low, s.form); if (low > 0.03 && shown(s) === "d") early2 = true }
check("leaves first: gone before the next cover comes", low < 0.03 && !early2 && shown(s) === "d" && s.form === 1, [low, shown(s), s.form])
o.cover = ""
check("the music is over: it leaves and drawing stops", play(s, 4, o) === 0 && s.form === 0, s.form)

s = A.make(4); o = song({ stay: "while", secs: 10 })
play(s, 9, o); const early = s.form; play(s, 5, o)
check("for a while: there at first, then gone", early === 1 && s.form === 0, [early, s.form])
A.call(s); play(s, 3, o); const back = s.form; play(s, 6, o)
check("the bottom edge calls it back for a moment", back === 1 && s.form === 0, [back, s.form])
o.cover = "b"; o.age = 0; play(s, 3, o)
check("and the next song shows it again, with its own cover", s.form === 1 && shown(s) === "b", [s.form, shown(s)])

s = A.make(4); o = song({ stay: "call" })
check("only when called: a song alone shows nothing", play(s, 3, o) === 0 && s.form === 0, s.form)
A.call(s); play(s, 3, o)
check("called, it comes", s.form === 1, s.form)

s = A.make(4); o = song({ stay: "wear" }); play(s, 3, o)
const whole = s.wear; o.progress = 0.5; play(s, 3, o); const half = s.wear; o.progress = 1; play(s, 4, o)
check("worn away with the song", whole === 0 && Math.abs(half - 0.5) < 0.01 && s.wear === 1, [whole, half, s.wear])
o.progress = 0; o.cover = "b"; play(s, 0.1, o)
check("the next one starts from its own cover, not from the worn one", shown(s) === "b" && s.morph === 0, [shown(s), s.morph])
play(s, 6, o)
check("and is whole again", s.wear === 0, s.wear)

s = A.make(4); o = song({ rest: true }); play(s, 3, o); o.playing = false; play(s, 4, o)
check("goes away while paused, if asked", s.form === 0, s.form)
o.rest = false; play(s, 4, o)
check("and stays while paused if not", s.form === 1, s.form)
o.shape = "record"; const at = s.spin; play(s, 1, o); const paused = s.spin; o.playing = true; play(s, 1, o)
check("the record turns only while the song plays", paused === at && s.spin > at, [at, paused, s.spin])

s = A.make(4); o = song({ still: true })
check("reduced motion: it is simply there, and nothing moves", play(s, 0.1, o) === 0 && s.form === 1 && shown(s) === "a", s.form)
o.cover = "b"; play(s, 0.1, o)
check("with the next cover at once", s.form === 1 && shown(s) === "b" && s.morph === 0, shown(s))

s = A.make(4); o = song({ beat: true }); play(s, 3, o)
let beats = 0
for (let i = 0; i < 480; i++) { o.level = i % 30 < 4 ? 0.8 : 0.2; const r = s.ring; A.step(s, 1 / 60, o); if (s.ring < r) beats++ }
check("sixteen beats in eight seconds are sixteen rings", beats >= 15 && beats <= 17, beats)
o.level = 0.6; play(s, 3, o); beats = 0
for (let i = 0; i < 240; i++) { const r = s.ring; A.step(s, 1 / 60, o); if (s.ring < r) beats++ }
check("an even loud sound is no beat", beats === 0, beats)

// ── what is drawn ──
const sum = l => l.reduce((a, m) => a + m.count, 0)
for (const [w, h] of [[1366, 768], [1920, 1080], [3840, 2160]]) for (const size of [0.15, 0.46, 0.75]) for (const grain of [1, 1.6, 4]) for (const part of [1, 0.5]) {
    const px = A.side(size, w, h), g = A.grains(px, grain, part), m = A.meshes(g.per)
    const ok = sum(m) === g.per * g.per && m.every(x => x.count > 0 && x.count <= 10922) && sum(m) <= A.MOST * part * 1.02 && g.per * g.per * g.grain * g.grain > px * px * 2.2
    if (!ok) check(`${w}x${h} size ${size} grain ${grain} part ${part}: fits its meshes and leaves no holes`, false, [g, sum(m)])
}
check("light ink draws half the grains", Math.abs(A.grains(500, 1.6, 0.5).per ** 2 / A.grains(500, 1.6, 1).per ** 2 - 0.5) < 0.02)
const corner = A.within(-3, 9, 500, 1920, 1080)
check("dragged out of the screen, some of it stays on", corner.x > 0 && corner.x < 0.2 && corner.y < 1 && corner.y > 0.8, corner)

// ── the shell ──
const odd = A.tidy({ stay: "x", size: 99, secs: "7", loose: NaN, from: null, x: -4 })
check("odd settings are put right", odd.stay === "song" && odd.size === 0.75 && odd.secs === 10 && odd.loose === 0.35 && odd.from === "player" && odd.x === 0 && !odd.enabled, odd)
const hud = read("services/state/HudState.qml").match(/albumInk: (\{[^}]*\})/)
const given = hud ? vm.runInNewContext("(" + hud[1] + ")") : {}
check("off until chosen, and the saved defaults are the used ones", given.enabled === false && JSON.stringify(A.tidy(given)) === JSON.stringify(A.tidy({})) && Object.keys(A.tidy({})).every(k => k in given), given)
const card = read("modules/customizer/AlbumInkCard.qml")
check("every setting has its place in Settings", Object.keys(given).filter(k => k !== "x" && k !== "y").every(k => card.includes(`"albumInk.${k}"`)), Object.keys(given).filter(k => !card.includes(`"albumInk.${k}"`)))
for (const [k, list] of [["stay", A.STAYS], ["swap", A.SWAPS], ["from", A.WAYS], ["shape", A.SHAPES]]) check(`every choice of ${k} is offered`, list.every(v => card.includes(`v: "${v}"`)), list)
check("drawn on every screen, only while it is on", /active: AlbumInk\.on; Variants \{ model: Quickshell\.screens; AlbumInkLayer/.test(read("shell.qml")))
console.log(fails ? `${fails} failed` : "album-ink-check: ok")
process.exit(fails ? 1 : 0)
