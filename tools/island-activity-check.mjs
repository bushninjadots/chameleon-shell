// node tools/island-activity-check.mjs — modules/bar/IslandActivity.js
import fs from 'fs'; import vm from 'vm'; import path from 'path'; import { fileURLToPath } from 'url'
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const src = fs.readFileSync(root + '/modules/bar/IslandActivity.js', 'utf8').replace(/^\.pragma library\s*$/m, '')
const A = vm.runInNewContext(src + ';({pick, clock, powerEvent})', { Math, Number, String })
let pass = 0, fail = 0
const eq = (name, a, b) => { const ok = JSON.stringify(a) === JSON.stringify(b); ok ? pass++ : fail++; console.log((ok ? 'ok   ' : 'FAIL ') + name + (ok ? '' : '  got ' + JSON.stringify(a) + ' want ' + JSON.stringify(b))) }
const ev = A.powerEvent(false, 0.54)
eq('nothing', A.pick({}), null)
eq('timer', A.pick({ timerText: '04:59' }), { kind: 'timer', text: '04:59', tone: 'nominal' })
eq('recording wins', A.pick({ recording: true, recElapsed: 83, event: ev, listening: true, timerText: '1:00' }), { kind: 'rec', text: 'Recording 01:23', tone: 'live' })
eq('recording hidden when Record module shows it', A.pick({ recording: true, recordShown: true, timerText: '1:00' }).kind, 'timer')
eq('event over listening and timer', A.pick({ event: ev, listening: true, timerText: '1:00' }), { kind: 'power', text: 'Charging 54%', tone: 'nominal' })
eq('listening over timer', A.pick({ listening: true, timerText: '1:00' }).kind, 'song')
eq('unplug is quiet', A.powerEvent(true, 0.2), { kind: 'power', text: 'On battery 20%', tone: 'quiet' })
eq('unknown pct', A.powerEvent(false, -1).text, 'Charging')
eq('clock', [A.clock(0), A.clock(59), A.clock(3600 + 5), A.clock(-3)], ['00:00', '00:59', '60:05', '00:00'])
console.log(`\n${pass} passed, ${fail} failed`); process.exit(fail ? 1 : 0)
