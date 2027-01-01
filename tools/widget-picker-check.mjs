// Real picker with disposable state and a software-rendered window. No live desktop IPC.
import { mkdtempSync, mkdirSync, copyFileSync, writeFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import { skip } from './check-env.mjs'

const root = fileURLToPath(new URL('../', import.meta.url))
let missing = ''
const dir = mkdtempSync(join(tmpdir(), 'cham-widget-picker-'))
try {
    for (const sub of ['components','qs/services','qs/components','services/widgets','modules/widgets/content'])
        mkdirSync(join(dir,sub), { recursive:true })
    for (const file of ['components/PlainWords.js','services/widgets/WidgetVisuals.js','modules/widgets/WidgetVisualContext.qml',
        'modules/widgets/WidgetVisualPicker.qml','modules/widgets/content/WidgetAction.qml'])
        copyFileSync(join(root,file),join(dir,file))
    copyFileSync(join(root,'components/WidgetGlyph.qml'),join(dir,'qs/components/WidgetGlyph.qml'))
    writeFileSync(join(dir,'qs/components/qmldir'),'module qs.components\nWidgetGlyph 1.0 WidgetGlyph.qml\n')
    const services = {
        ContextProfile: 'property string current: "coding"',
        Theme: `property color base: "black"; property color signal: "red"; property color surface: "black"
        property color text: "white"; property color textSecondary: "gray"; property color hairline: "gray"
        property string fontMono: "monospace"; property string fontDisplay: fontMono; property var fontFeatures: ({})
        property bool reducedMotion: false; property int sizeXl: 18; property int sizeXs: 8
        property color prismSecondary: "red"; property color prismTertiary: "blue"`,
        WidgetLayoutService: `property bool editMode: true; property int writes: 0; property var patch: null
        function update(output,id,fields,bounds) { writes++; patch = fields }
        function applyVisualToOutput(output,field,value) { writes++; patch = { visual:value } }`
    }
    writeFileSync(join(dir,'qs/services/qmldir'),'module qs.services\n'+Object.keys(services).map(n=>'singleton '+n+' 1.0 '+n+'.qml\n').join(''))
    for (const [name,props] of Object.entries(services))
        writeFileSync(join(dir,'qs/services/'+name+'.qml'),'pragma Singleton\nimport QtQuick\nQtObject { '+props+' }')
    writeFileSync(join(dir,'tst_picker.qml'), `import QtQuick
import QtTest
import qs.services
import "modules/widgets"
Item {
    width: 420; height: 320
    id: scene
    property string outputName: "QA"
    property var bounds: ({x:0,y:0,w:420,h:320})
    property var widgetData: ({id:"demo", visual:"original", fill:"frameless", opacity:0})
    WidgetVisualContext { id: ctx; widgetData: scene.widgetData }
    WidgetVisualPicker { id: picker; host: scene; visualCtx: ctx }
    Item { id: outside }
    TestCase {
        name: "WidgetPicker"
        when: windowShown
        function init() { picker.discard(); WidgetLayoutService.writes=0; picker.show(); wait(30) }
        function test_escape() {
            mouseMove(picker, 70, 26)
            tryCompare(ctx,"visual","inkform")
            keyClick(Qt.Key_Tab)
            verify(picker.open)
            keyClick(Qt.Key_Escape)
            tryCompare(picker,"open",false)
            compare(ctx.draft,null)
            compare(WidgetLayoutService.writes,0)
        }
        function test_focus() {
            picker.preview("particle")
            outside.forceActiveFocus()
            tryCompare(picker,"open",false)
            compare(ctx.draft,null)
        }
        function test_profile() {
            picker.preview("stencil")
            ContextProfile.current="off"
            compare(ctx.draft,null)
            compare(WidgetLayoutService.writes,0)
        }
        function test_apply() {
            picker.preview("technical")
            picker.cycle("typeScale")
            picker.cycle("motion")
            picker.cycle("detail")
            compare(ctx.motionOn,false)
            verify(ctx.compact)
            compare(ctx.typeScale,0.86)
            picker.apply(false)
            compare(WidgetLayoutService.writes,1)
            compare(WidgetLayoutService.patch, {visual:"technical",typeScale:"compact",motion:"off",detail:"low"})
            compare(ctx.draft,null)
        }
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
