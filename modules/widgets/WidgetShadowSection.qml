pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.editor
import "../../services/shadow/ShadowLook.js" as SL
import "../../components/PlainWords.js" as Plain

// WidgetShadowSection — SHADOW in a widget's options (WidgetInspector): its look, then how wide, how dark and how far down, and
// one press to give every widget here the same. On top of the look for all (Settings, THEME › SHADOWS).
Column {
    id: sec
    required property var insp          // WidgetInspector
    readonly property var wd: insp.wd
    readonly property string look: SL.look(wd.shadow)
    readonly property bool hung: insp.host.hung
    readonly property string shared: SL.look(insp.host.want.shadow)      // "auto" here is the one look for all (Settings, THEME › SHADOWS)
    readonly property string drawn: SL.kind(shared, insp.host.wallStats.mean)
    readonly property bool shown: !hung && shared !== "off"
    width: parent ? parent.width : 0
    spacing: 8

    EditorOptionRow {
        opacity: sec.hung ? 0.45 : 1
        enabled: !sec.hung
        title: qsTr("Shadow")
        choices: [{ v: "auto", t: qsTr("Same as all"), hint: sec.hung ? qsTr("A widget in the frame has none") : qsTr("The look you chose for everything: Settings, Theme › Shadows") },
                  { v: "soft", t: qsTr("Soft"), hint: qsTr("Dark, wide, falling down") }, { v: "halo", t: qsTr("Halo"), hint: qsTr("A glow all around, in the wallpaper's colour") },
                  { v: "hard", t: qsTr("Hard"), hint: qsTr("A sharp copy, down and to the right") }, { v: "off", t: qsTr("None") }]
        current: sec.look
        onPicked: v => sec.insp.put({ shadow: v })
    }
    component Dial: Item {
        id: dial
        required property string name       // size | strength | drop
        required property string caption
        readonly property string key: "shadow" + Plain.say(name[0].toUpperCase()) + name.slice(1)
        readonly property real now: SL.dial(name, sec.wd[key])
        width: sec.width; height: 20
        EditorLabel { anchors.verticalCenter: parent.verticalCenter; text: Plain.say(dial.caption.toUpperCase()); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        ParametricSlider {
            anchors.verticalCenter: parent.verticalCenter
            x: 58; width: parent.width - x - 44
            label: qsTr("Shadow: %1").arg(dial.caption); showHeader: false
            trackTouched: false
            from: SL.LIMITS[dial.name][0]; to: SL.LIMITS[dial.name][1]; step: 0.05
            value: dial.now
            onMoved: v => sec.insp.put({ [dial.key]: v })
        }
        EditorLabel {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: Math.round(dial.now * 100) + "%"
            color: Theme.text; font.pixelSize: Theme.sizeRead
        }
    }
    Dial { visible: sec.shown; name: "size"; caption: qsTr("Size") }
    Dial { visible: sec.shown; name: "strength"; caption: qsTr("Strength") }
    Dial { visible: sec.shown; name: "drop"; caption: sec.drawn === "hard" ? qsTr("Offset") : qsTr("Drop") }
    Dial { visible: sec.shown; name: "side"; caption: qsTr("Sideways") }
    EditorChip {
        x: 58
        visible: !sec.hung && WidgetLayoutService.savedWidgets(sec.insp.host.outputName).length > 1
        width: captionWidth + 16
        text: qsTr("Same on all widgets"); hint: qsTr("Gives every widget on this display this shadow")
        onPicked: WidgetLayoutService.setAllShadow(sec.insp.host.outputName, sec.wd)
    }
}
