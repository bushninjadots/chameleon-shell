pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.editor
import "../../services/widgets/WidgetLayoutMath.js" as WM
import "../../services/widgets/WidgetVisuals.js" as WV
import "../../components/PlainWords.js" as Plain

// WidgetInspector — the selected desktop widget's options, beside it (WidgetEditOverlay): layout, visual, colour, fill,
// opacity, then duplicate / bring to front / remove. Every choice is listed, the current one is lit, and a click applies
// it at once (EditHistory can take it back).
Item {
    id: insp
    required property var host            // WidgetFrame
    signal visualsAsked()
    signal shapeAsked()
    readonly property var wd: host.widgetData
    readonly property bool isVis: wd.type === "visualizer"
    readonly property bool isLyrics: wd.type === "lyrics"
    readonly property bool isGames: wd.type === "games"
    readonly property bool isWeek: wd.type === "week"
    readonly property bool isSongs: wd.type === "songs"
    readonly property bool isWiki: wd.type === "wiki"
    readonly property bool plainFace: isLyrics || isGames || isWeek || isSongs || isWiki      // words, covers and dots have no Visual: they are plain at every size
    readonly property bool isFull: isVis && Math.abs(host.width - host.bounds.w) <= WM.GRID
    width: 320
    height: col.implicitHeight + 24
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("%1 widget options").arg(host.spec.label)

    function put(patch) { WidgetLayoutService.update(host.outputName, wd.id, patch, host.bounds) }

    AdaptiveContainer {
        barId: "top"
        anchors.fill: parent
        panelOpacity: Math.max(0.94, inh("opacity", 0.94))   // it can sit over other widgets: keep the text readable
        fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
        radius: Theme.corner(10)
        chamfer: Math.min(inh("chamferSize", 0), 8)
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: w => { w.accepted = true } }   // presses stay on the panel

    Column {
        id: col
        x: 12; y: 12; width: parent.width - 24
        spacing: 8

        Item {
            width: parent.width; height: 18
            EditorLabel { anchors.verticalCenter: parent.verticalCenter; text: Plain.say(insp.host.spec.label.toUpperCase()); color: Theme.text; font.pixelSize: Theme.sizeMd }
            EditorLabel {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: Math.round(insp.host.width) + " × " + Math.round(insp.host.height)
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
        }
        EditorOptionRow {
            readonly property var styles: WM.stylesFor(insp.wd.type)
            visible: styles.length > 0
            title: qsTr("Layout")
            choices: styles.map(s => ({ v: s, t: Plain.say(s.toUpperCase()) }))
            current: WM.displayStyle(insp.wd.type, insp.wd.style)
            onPicked: v => insp.put(WM.restyled(insp.wd, v))
        }
        EditorOptionRow {
            visible: !insp.plainFace
            title: qsTr("Visual")
            choices: [{ v: "open", t: Plain.say(WV.normalize("visual", insp.wd.visual).toUpperCase()) + " ▸", hint: qsTr("Preview and choose a visual (or double-click the widget)") }]
                .concat(insp.isVis ? [{ v: "shape", t: qsTr("Shape") + " ▸", hint: qsTr("Bars, thickness, lean, bend and caps") }] : [])
            onPicked: v => { if (v === "shape") insp.shapeAsked(); else insp.visualsAsked() }
        }
        EditorOptionRow {
            title: qsTr("Colour")
            choices: [{ v: "prism", t: qsTr("Wallpaper"), hint: qsTr("Two colours from the wallpaper") },
                      { v: "signal", t: qsTr("Accent"), hint: qsTr("The theme's accent colour") },
                      { v: "mono", t: qsTr("Plain"), hint: qsTr("Text colour only") }]
            current: insp.host.toneType
            onPicked: v => insp.put({ tone: v })
        }
        EditorOptionRow {
            title: qsTr("Fill")
            choices: WM.FILLS.map(f => ({ v: f, t: f === "frameless" ? qsTr("None") : Plain.say(f.toUpperCase()) }))
            current: insp.host.fillType
            onPicked: v => insp.put({ fill: v })
        }
        Item {
            width: parent.width; height: 20
            opacity: insp.host.isFrameless ? 0.45 : 1
            EditorLabel { anchors.verticalCenter: parent.verticalCenter; text: qsTr("Opacity"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            ParametricSlider {
                anchors.verticalCenter: parent.verticalCenter
                x: 58; width: parent.width - x - 44
                label: qsTr("Opacity"); showHeader: false
                trackTouched: false
                enabled: !insp.host.isFrameless      // kept while there is no fill, back exactly when one returns
                from: 0; to: 1; step: 0.02
                value: Number(insp.wd.opacity ?? 0.88)
                onMoved: v => insp.put({ opacity: v })
            }
            EditorLabel {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: Math.round(Number(insp.wd.opacity ?? 0.88) * 100) + "%"
                color: Theme.text; font.pixelSize: Theme.sizeRead
            }
        }
        WidgetShadowSection { insp: insp }
        EditorOptionRow {
            title: qsTr("Place")
            choices: [{ v: "desktop", t: qsTr("On the desktop"), hint: qsTr("Stays where you put it") },
                      { v: "frame", t: qsTr("In the frame"), hint: WidgetLayoutService.frameThere ? qsTr("Grows out of the screen frame at the nearest edge. Dragging it to an edge does the same") : qsTr("Needs the screen frame: Settings, Bar, Screen frame") }]
            current: insp.wd.place === "frame" ? "frame" : "desktop"
            onPicked: v => insp.put({ place: v })
        }
        EditorOptionRow {
            visible: insp.isVis
            title: qsTr("Width")
            choices: [{ v: "own", t: qsTr("Free") }, { v: "full", t: qsTr("Full display") }]
            current: insp.isFull ? "full" : "own"
            onPicked: v => { if ((v === "full") !== insp.isFull) WidgetLayoutService.setVisFullWidth(insp.host.outputName, v === "full", insp.host.bounds) }
        }
        EditorOptionRow {
            visible: insp.isLyrics
            title: qsTr("Song")
            choices: [{ v: "show", t: qsTr("Show name"), hint: qsTr("Cover, title and artist above the words") }, { v: "hide", t: qsTr("Only words") }]
            current: insp.wd.songName === "hide" ? "hide" : "show"
            onPicked: v => insp.put({ songName: v })
        }
        EditorOptionRow {
            visible: insp.isGames
            title: qsTr("Beside")
            choices: [{ v: "recent", t: qsTr("Recent"), hint: qsTr("The games you played before this one") }, { v: "pinned", t: qsTr("Pinned"), hint: qsTr("The games with a star in your games panel") },
                      { v: "none", t: qsTr("Nothing"), hint: qsTr("Only your last game") }]
            current: ["pinned", "none"].includes(insp.wd.beside) ? insp.wd.beside : "recent"
            onPicked: v => insp.put({ beside: v })
        }
        EditorOptionRow {
            visible: insp.isWeek
            title: qsTr("Count")
            choices: [{ v: "both", t: qsTr("Both"), hint: qsTr("Games above the days, music below") }, { v: "games", t: qsTr("Games"), hint: qsTr("Only what you played") }, { v: "music", t: qsTr("Music"), hint: qsTr("Only what you listened to") }]
            current: ["games", "music"].includes(insp.wd.count) ? insp.wd.count : "both"
            onPicked: v => insp.put({ count: v })
        }
        EditorOptionRow {
            visible: insp.isWeek && insp.wd.count !== "games" || insp.isSongs || insp.isWiki
            title: qsTr("Browser")
            choices: insp.isWiki ? [{ v: "skip", t: qsTr("Leave out"), hint: qsTr("Only music players turn the page") }, { v: "count", t: qsTr("Include"), hint: qsTr("Looks up what a browser plays too, which can be a channel's name") }]
                : [{ v: "skip", t: qsTr("Leave out"), hint: qsTr("Only music players count") }, { v: "count", t: qsTr("Count it"), hint: qsTr("Music in a browser counts too, and so do its videos") }]
            current: insp.wd.browsers === "count" ? "count" : "skip"
            onPicked: v => insp.put({ browsers: v })
        }
        Rectangle { width: parent.width; height: 1; color: Theme.hairline; opacity: 0.6; Accessible.ignored: true }
        Row {
            spacing: 4
            EditorChip { width: captionWidth + 18; text: qsTr("Duplicate"); hint: qsTr("Ctrl+D"); onPicked: WidgetLayoutService.duplicate(insp.host.outputName, insp.wd.id, insp.host.bounds) }
            EditorChip { width: captionWidth + 18; text: qsTr("To front"); hint: qsTr("Draw above the other widgets"); onPicked: WidgetLayoutService.raise(insp.host.outputName, insp.wd.id) }
            EditorChip { width: captionWidth + 18; text: qsTr("Remove"); hint: qsTr("Delete"); onPicked: WidgetLayoutService.remove(insp.host.outputName, insp.wd.id) }
        }
    }
}
