pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services

// StudioFigures — the Studio's Ash figure page: drop a picture on the window (or select one) and it becomes the figure the
// ash gathers into on the desktop and the lock screen (lock/SleeperFigure.qml). tools/sleeper-figure.py makes it; one at a time.
StudioPage {
    id: root
    title: qsTr("Ash figure")
    about: qsTr("Turns a picture into the figure the ash gathers into on the desktop and the lock screen.")
    property var figures: []
    property string worn: ""
    property string error: ""
    property string note: ""
    property var firstEye: null              // one eye is placed, the other is still to come
    property bool helper: true               // the subject finder is installed (tools/subject-helper.sh)
    property bool over: false                // a picture hangs over the window
    readonly property bool making: tool.running && ["make", "again"].includes(tool.command[1])
    readonly property bool hasSleeper: root.figures.some(f => f.id === "original")
    readonly property var own: root.figures.find(f => f.id === root.worn && f.own) ?? null
    Component.onCompleted: if (visible) root.run(["list"])
    onVisibleChanged: if (visible) root.run(["list"])
    onWornChanged: root.firstEye = null
    Connections { target: WallpaperStudioService; function onFigureDropped(path) { root.run(["make", path]) } }

    function run(args) {
        if (tool.running) return
        root.error = ""; root.note = ""
        tool.command = [Quickshell.shellDir + "/tools/sleeper-figure.py"].concat(args)
        tool.running = true
    }
    Process {
        id: tool
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null
                try { j = JSON.parse(text) } catch (e) {}
                if (!j || !j.ok) { root.error = j && j.error ? String(j.error) : qsTr("That did not work"); return }
                root.figures = j.figures; root.worn = j.worn; root.helper = j.helper
                if (j.how === "whole" && root.own && root.own.cut !== "whole") root.note = qsTr("No clear subject was found, so the whole picture is used.")
                else if (j.made) root.note = qsTr("Done. Move the pointer along the bottom of the desktop to wake it.")
            }
        }
    }
    Process {
        id: fetch
        command: [WallpaperStudioService.toolDir + "/subject-helper.sh"]
        stdout: SplitParser { onRead: line => root.note = line }
        stderr: StdioCollector { id: trouble }
        onExited: code => {
            if (code !== 0) { root.note = ""; root.error = trouble.text.trim().split("\n").pop() || qsTr("That did not work"); return }
            root.helper = true; root.note = qsTr("Installed.")
            if (root.own && root.own.again && root.own.cut === "auto") root.run(["again", root.worn])
        }
    }
    component Line: Text {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap; textFormat: Text.PlainText
        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead
    }

    Rectangle {
        Layout.fillWidth: true; implicitHeight: 92
        radius: Theme.corner(4); color: root.over ? Theme.elevated : Theme.base
        border.width: root.over ? 2 : 1; border.color: root.over ? Theme.signal : Theme.textSecondary
        ColumnLayout {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 8 }
            spacing: 4
            Line { horizontalAlignment: Text.AlignHCenter; text: root.making ? qsTr("Making it…") : qsTr("Drop a picture here"); color: Theme.text; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
            Line { horizontalAlignment: Text.AlignHCenter; text: root.helper ? qsTr("Best is one clear subject. Its background is taken away.") : qsTr("Best is one clear subject on a plain or see-through background") }
        }
    }
    StudioBtn {
        Layout.fillWidth: true
        text: qsTr("Use the selected picture")
        enabledBtn: !tool.running && WallpaperStudioService.selectedPath !== ""
        onClicked: root.run(["make", WallpaperStudioService.selectedPath])
    }
    Line {
        visible: text.length > 0
        text: root.error ? "[!] " + root.error : root.note
        color: root.error ? Theme.warning : Theme.text
    }
    // ── the subject finder: offered until it is there ──
    Line { visible: !root.helper; text: qsTr("In a busy photo the subject is hard to tell from the background. The subject finder does that well. It is fetched once, takes up to 150 MB, and your pictures stay on this computer.") }
    StudioBtn {
        visible: !root.helper
        Layout.fillWidth: true
        text: fetch.running ? qsTr("Getting it…") : qsTr("Get the subject finder")
        enabledBtn: !fetch.running && !tool.running
        onClicked: { root.error = ""; root.note = ""; fetch.running = true }
    }
    // ── the chosen figure, when it is one of yours: its eyes, and removing it ──
    Line {
        visible: root.own !== null
        text: root.firstEye ? qsTr("Now click the other eye.") : root.own && root.own.eyes.length ? qsTr("The eyes glow. Click two new places to move them.") : qsTr("Click its two eyes to make them glow.")
    }
    Rectangle {
        id: face
        visible: root.own !== null
        Layout.fillWidth: true; Layout.preferredHeight: width * 0.6
        radius: Theme.corner(3); color: Theme.isLight ? Theme.text : Theme.base
        border.width: 1; border.color: Theme.outline
        Accessible.role: Accessible.Graphic
        Accessible.name: qsTr("The figure. Click its two eyes to make them glow.")
        Image { anchors.fill: parent; anchors.margins: 1; source: root.own ? WallpaperStudioService.imageUrl(root.own.thumb) : ""; asynchronous: true; sourceSize: Qt.size(500, 300) }
        Repeater {
            model: root.firstEye ? [root.firstEye] : root.own ? root.own.eyes : []
            Rectangle {
                required property var modelData
                x: modelData[0] * face.width - 5; y: modelData[1] * face.height - 5; width: 10; height: 10; radius: width / 2
                color: Theme.prismTertiary; border.width: 2; border.color: Theme.base
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.CrossCursor
            onClicked: event => {
                const e = [event.x / width, event.y / height]
                if (!root.firstEye) { root.firstEye = e; return }
                const all = [root.firstEye[0], root.firstEye[1], e[0], e[1]].map(v => Math.max(0, Math.min(1, v)).toFixed(4))
                root.run(["eyes", root.worn].concat(all)); root.firstEye = null
            }
        }
    }
    StudioChoice {
        visible: root.own !== null && root.own.again
        label: qsTr("How it is drawn")
        options: [ { k: "natural", t: qsTr("Natural"), hint: qsTr("Light and dark as in the picture") }, { k: "bright", t: qsTr("Bright"), hint: qsTr("More ash, for dark pictures") }, { k: "outline", t: qsTr("Outline"), hint: qsTr("Only its strong lines, the rest stays dark") } ]
        current: root.own ? root.own.look : ""
        enabledChoice: !tool.running
        onPicked: key => { if (key !== root.own.look) root.run(["again", root.worn, "--look", key]) }
    }
    StudioChoice {
        visible: root.own !== null && root.own.again
        label: qsTr("What is used")
        options: [ { k: "auto", t: qsTr("The subject") }, { k: "whole", t: qsTr("The whole picture") } ]
        current: root.own ? root.own.cut : ""
        enabledChoice: !tool.running
        onPicked: key => { if (key !== root.own.cut) root.run(["again", root.worn, "--cut", key]) }
    }
    RowLayout {
        visible: root.own !== null
        Layout.fillWidth: true
        spacing: 4
        StudioBtn {
            Layout.fillWidth: true
            text: qsTr("No eyes")
            enabledBtn: root.firstEye !== null || root.own !== null && root.own.eyes.length > 0
            onClicked: { root.firstEye = null; root.run(["eyes", root.worn]) }
        }
        StudioBtn {
            Layout.fillWidth: true
            text: root.hasSleeper ? qsTr("Back to the Sleeper") : qsTr("Remove")
            enabledBtn: !tool.running
            Accessible.description: qsTr("Removes this figure, not your picture")
            onClicked: root.run(["remove", root.worn])
        }
    }

    Line { text: qsTr("It stays on this computer. Switch the ash on or off in Settings, Desktop, Backdrops."); font.pixelSize: Theme.sizeRead }
}
