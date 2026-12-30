pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import qs.modules.apart.hands
import "../../../services/settings/Corners.js" as Corners

// StartSheet — the screen as the START & MOUSE page changes it: what each corner opens (click one for the next), the pointer as
// large as it is, and the apps that start by themselves.
Item {
    id: root
    property var sheet: null
    readonly property string hint: qsTr("Click a corner to choose what it opens.")
    readonly property real k: width / 1000
    readonly property real px: sheet ? sheet.px : 1
    readonly property var cfg: (ShellState.layout || {}).hotCorners || ({})
    readonly property var apps: StartAppsService.ids
    readonly property string paper: { const p = String(WallpaperService.current || ""); return !p ? "" : p.startsWith("file://") ? p : "file://" + p.split("/").map(encodeURIComponent).join("/") }

    Rectangle { anchors.fill: parent; color: Theme.surface }
    Image { anchors.fill: parent; source: root.paper; sourceSize: Qt.size(960, 0); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: 0.35; Accessible.ignored: true }

    Repeater {
        model: Corners.PLACES
        Turn {
            id: spot
            required property var modelData
            readonly property bool upper: modelData.v[0] === "t"
            readonly property bool leftward: modelData.v[1] === "l"
            readonly property var does: Corners.action(root.cfg[modelData.v])
            readonly property bool idle: does.v === "none"
            sheet: root.sheet
            name: modelData.t; now: does.t
            onTurned: ShellState.set("layout", "hotCorners." + modelData.v, Corners.after(does.v))
            width: 250 * root.k; height: 130 * root.k
            x: leftward ? 24 * root.k : root.width - width - 24 * root.k
            y: upper ? 24 * root.k : root.height - height - 44 * root.k
            Rectangle { anchors.fill: parent; radius: Theme.corner(12) * root.k; antialiasing: true; color: Qt.alpha(Theme.base, spot.idle ? 0.45 : 0.85) }
            LineIcon { anchors.centerIn: parent; anchors.verticalCenterOffset: -6 * root.k; visible: !spot.idle; name: spot.does.icon || "region"; width: 52 * root.k; height: width; color: Theme.text }
        }
    }
    // the corners that do something are marked at the very edge of the screen
    Item {
        anchors.fill: parent; clip: true
        Repeater {
            model: Corners.PLACES
            Rectangle {
                required property var modelData
                visible: Corners.action(root.cfg[modelData.v]).v !== "none"
                width: 34 * root.k; height: width; radius: width / 2; antialiasing: true
                x: modelData.v[1] === "l" ? -width / 2 : root.width - width / 2; y: modelData.v[0] === "t" ? -height / 2 : root.height - height / 2
                color: Theme.text
            }
        }
    }

    Row {                                  // the pointer, as large on this screen as it really is
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.42 - height / 2
        spacing: 18 * root.k
        Shape {
            readonly property real u: PointerService.size * root.px / 24
            width: 17 * u; height: 24 * u
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Theme.base; strokeColor: Theme.text; strokeWidth: 1.5 * root.px; joinStyle: ShapePath.RoundJoin
                scale: Qt.size(PointerService.size * root.px / 24, PointerService.size * root.px / 24)
                PathSvg { path: "M 1 1 L 1 19.5 L 5.6 15.4 L 8.6 22.4 L 12 21 L 9 14.2 L 15.4 14.2 Z" }
            }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; text: qsTr("%1 px").arg(PointerService.size); color: Theme.text; font { family: Theme.font; pixelSize: Math.round(Theme.sizeXl * root.k) } }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.7
        spacing: 14 * root.k
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.apps.length ? qsTr("Opens after you log in") : qsTr("No app opens by itself")
            color: Theme.textSecondary
            font { family: Theme.font; pixelSize: Math.round(Theme.sizeLg * root.k) }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12 * root.k
            Repeater {
                model: root.apps.slice(0, 7)
                Rectangle {
                    id: app
                    required property string modelData
                    width: 48 * root.k; height: width; radius: Theme.corner(10) * root.k; antialiasing: true
                    color: Qt.alpha(Theme.base, 0.85)
                    Image { id: icon; anchors.centerIn: parent; width: 32 * root.k; height: width; sourceSize: Qt.size(96, 96); source: AppCatalog.iconFor(app.modelData); asynchronous: true; Accessible.ignored: true }
                    Text { anchors.centerIn: parent; visible: icon.status !== Image.Ready; textFormat: Text.PlainText; text: AppCatalog.labelFor(app.modelData).charAt(0).toUpperCase(); color: Theme.text; font { family: Theme.font; pixelSize: Math.round(Theme.sizeXl * root.k) } }
                }
            }
        }
    }
}
