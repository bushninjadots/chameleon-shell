#!/usr/bin/env node
// weather-check — unit tests for services/weather/WeatherMath.js and the weather wiring contracts.
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const src = readFileSync(root + "services/weather/WeatherMath.js", "utf8").replace(/^\.pragma library\s*$/m, "")
const M = {}
vm.runInNewContext(src + "\n;Object.assign(M, { kind, label, icon, severe, temp, hour, clock, dayName, weekSpan, rangeBar, uvWord })", { M, Math, Date, Number, String, isFinite, Infinity })

let fails = 0, n = 0
const ok = (name, cond, got) => { n++; if (!cond) { fails++; console.log("FAIL " + name + (got === undefined ? "" : " got=" + JSON.stringify(got))) } }

ok("0 clear", M.kind(0) === "clear")
ok("2 partly", M.kind(2) === "partly")
ok("3 cloud", M.kind(3) === "cloud")
ok("45 fog", M.kind(45) === "fog")
ok("53 drizzle", M.kind(53) === "drizzle")
ok("63 rain", M.kind(63) === "rain")
ok("81 showers = rain", M.kind(81) === "rain" && M.label(81) === "Showers")
ok("73 snow", M.kind(73) === "snow")
ok("95 storm", M.kind(95) === "storm" && M.severe(95) && !M.severe(63))
ok("junk unknown", M.kind(null) === "unknown" && M.kind("x") === "unknown" && M.kind(42) === "unknown")
ok("night moon", M.icon(0, false) === "moon" && M.icon(0, true) === "sun" && M.icon(2, false) === "moon")
ok("drizzle icon rain", M.icon(51, true) === "rain")
ok("temp rounds", M.temp(9.3) === "9°" && M.temp(-0.4) === "0°" && M.temp(-2.6) === "-3°", M.temp(-0.4))
ok("temp missing", M.temp(null) === "--°" && M.temp(undefined) === "--°")
ok("hour 24", M.hour("2026-12-14T07:00") === "07")
ok("hour 12", M.hour("2026-12-14T00:00", true) === "12A" && M.hour("2026-12-14T19:00", true) === "7P")
ok("clock", M.clock("2026-12-14T08:31") === "08:31" && M.clock("") === "--:--")
ok("today", M.dayName("2026-12-14", 0) === "TODAY")
ok("weekday", M.dayName("2026-12-15", 1) === "TUE", M.dayName("2026-12-15", 1))
const days = [{ min: 2, max: 12 }, { min: 0, max: 10 }, { min: 5, max: 20 }]
const sp = M.weekSpan(days)
ok("span", sp.lo === 0 && sp.hi === 20, sp)
const rb = M.rangeBar(days[0], sp)
ok("range bar", Math.abs(rb.x - 0.1) < 1e-9 && Math.abs(rb.w - 0.5) < 1e-9, rb)
ok("range flat day", M.rangeBar({ min: 5, max: 5 }, sp).w >= 0.04)
ok("span empty", M.weekSpan([]).hi > M.weekSpan([]).lo)
ok("uv", M.uvWord(2) === "2 LOW" && M.uvWord(7.4) === "7 HIGH" && M.uvWord(null) === "--")

// wiring
const read = p => readFileSync(root + p, "utf8")
const cat = read("modules/bar/ModuleCatalog.js")
ok("catalog name", /weather: "WEATHER"/.test(cat))
ok("catalog registry", /weather: "bar\/WeatherModule.qml"/.test(cat))
ok("popout page", /weatherPage/.test(read("modules/island/BarPopoutPages.qml")))
const icon = read("components/LineIcon.qml")
for (const k of ["cloud", "partly", "rain", "snow", "storm", "fog"]) ok("icon " + k, new RegExp("\\b" + k + ": \"M").test(icon))
ok("validator weather", /weather/.test(read("services/state/StateValidator.js")))

console.log(fails ? fails + " of " + n + " weather checks FAILED" : "weather-check: " + n + "/" + n + " checks passed")
process.exit(fails ? 1 : 0)
