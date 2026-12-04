// node tools/side-fit-check.mjs — modules/bar/SideFit.js
import fs from 'fs'; import vm from 'vm'; import path from 'path'; import { fileURLToPath } from 'url'
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const src = fs.readFileSync(root + '/modules/bar/SideFit.js', 'utf8').replace(/^\.pragma library\s*$/m, '')
const F = vm.runInNewContext(src + ';({budgets, hidden})', { Math, Number })
let pass = 0, fail = 0
const eq = (name, a, b) => { const ok = JSON.stringify(a) === JSON.stringify(b); ok ? pass++ : fail++; console.log((ok ? 'ok   ' : 'FAIL ') + name + (ok ? '' : '  got ' + JSON.stringify(a) + ' want ' + JSON.stringify(b))) }
eq('fits: no limits', F.budgets(800, 300, 400, false), { left: -1, right: -1 })
eq('left small: right gets the rest', F.budgets(800, 200, 700, false), { left: -1, right: 600 })
eq('right small: left gets the rest', F.budgets(800, 750, 100, false), { left: 700, right: -1 })
eq('both big: halves', F.budgets(800, 500, 500, false), { left: 400, right: 400 })
eq('fixed centre: half each', F.budgets(800, 500, 300, true), { left: 400, right: -1 })
eq('bad input', F.budgets(NaN, -5, undefined, false), { left: -1, right: -1 })
const ws = { a: 50, b: 50, c: 50, viz: 0, d: 50 }
eq('no budget', F.hidden(['a', 'b'], ws, -1, 8, 30, false), [])
eq('fits exactly', F.hidden(['a', 'b', 'c'], ws, 166, 8, 30, false), [])
eq('left trims its inner end', F.hidden(['a', 'b', 'c', 'd'], ws, 165, 8, 30, false), ['c', 'd'])
eq('right trims its inner end', F.hidden(['a', 'b', 'c', 'd'], ws, 165, 8, 30, true), ['a', 'b'])
eq('folded never hidden', F.hidden(['a', 'viz', 'b', 'c', 'd'], ws, 165, 8, 30, false), ['c', 'd'])
eq('zero budget hides all', F.hidden(['a', 'b'], ws, 0, 8, 30, false), ['a', 'b'])
eq('order kept', F.hidden(['d', 'c', 'b', 'a'], ws, 110, 8, 30, true), ['d', 'c', 'b'])
console.log(`\n${pass} passed, ${fail} failed`); process.exit(fail ? 1 : 0)
