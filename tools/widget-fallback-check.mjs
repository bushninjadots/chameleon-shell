// Exercise real QML bindings with a minimal Theme in an isolated software scene.
import { mkdtempSync, mkdirSync, copyFileSync, writeFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import { skip } from './check-env.mjs'

const root = fileURLToPath(new URL('../', import.meta.url))
let missing = ''
const dir = mkdtempSync(join(tmpdir(), 'cham-widget-fallback-'))
try {
    for (const sub of ['qs/services', 'services/widgets', 'modules/widgets']) mkdirSync(join(dir, sub), {recursive:true})
    for (const file of ['services/widgets/WidgetVisuals.js','modules/widgets/WidgetVisualContext.qml'])
        copyFileSync(join(root, file), join(dir, file))
    writeFileSync(join(dir, 'qs/services/qmldir'), 'module qs.services\nsingleton Theme 1.0 Theme.qml\n')
    writeFileSync(join(dir, 'qs/services/Theme.qml'), 'pragma Singleton\nimport QtQuick\nQtObject { property color base: "black"; property bool reducedMotion: false }')
    writeFileSync(join(dir, 'tst_visual.qml'), `import QtQuick
import QtTest
import "modules/widgets"
TestCase {
    name: "WidgetFallback"
    WidgetVisualContext { id: a; widgetData: ({visual: "halftone"}) }
    WidgetVisualContext { id: b; gpu: true; widgetData: ({visual: "stencil"}) }
    Component { id: later; WidgetVisualContext { widgetData: ({visual: "halftone"}) } }
    function test_renderer() {
        verify(a.fallback.includes("Solid glyphs"))
        compare(a.visual, "halftone")
        a.gpu = true
        compare(a.fallback, "")
        b.draft = {visual: "halftone"}
        ignoreWarning(/Widget visual halftone.*/)
        a.reportFailure("halftone", "test error")
        compare(a.visual, "original")
        compare(b.visual, "original")
        compare(a.widgetData.visual, "halftone")
        verify(b.fallback.includes("halftone"))
        b.draft = null
        compare(b.visual, "stencil")
        compare(b.fallback, "")
        const c = createTemporaryObject(later, this)
        compare(c.visual, "original")
        verify(c.fallback.includes("halftone"))
    }
}`)
    const runner = process.env.QMLTESTRUNNER || '/usr/lib/qt6/bin/qmltestrunner'
    const run = spawnSync(runner, ['-input',dir,'-import',dir], {
        env: {...process.env, QT_QPA_PLATFORM:'offscreen', QT_QUICK_BACKEND:'software'}, stdio:'inherit', timeout:15000
    })
    if (run.error?.code === 'ENOENT') missing = runner
    else if (run.error) throw run.error
    else process.exitCode = run.status ?? 1
} finally {
    rmSync(dir, {recursive:true, force:true})
}
if (missing) skip('needs qmltestrunner (Qt 6 declarative tools), not found at ' + missing)
