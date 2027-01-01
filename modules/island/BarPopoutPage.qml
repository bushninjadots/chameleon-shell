pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.bento

// BarPopoutPage — crossfading page wrapper inside BarPopoutStage with lazy body loading.
Item {
    id: page
    required property string name
    required property var popouts
    required property Component bodyComponent
    property real maxBodyH: 460
    property real maxPanelH: 100000            // the stage's window room: the whole page must fit inside it
    readonly property bool here: popouts.open && popouts.shownName === name
    property bool prepared: false            // built once (first hover or open), then kept warm: reopening never rebuilds
    onHereChanged: if (here) prepared = true
    readonly property var body: bodyLoader.item
    readonly property real panelW: body ? (body.panelW || 360) : 360
    readonly property string titleText: body && body.title ? String(body.title) : ""
    readonly property string metaText: body && body.meta ? String(body.meta) : ""
    readonly property color metaCol: body && body.metaColor ? body.metaColor : Theme.textSecondary
    readonly property real notchPad: (popouts.notchHosted && !popouts.isBottom && popouts.bar && popouts.bar.notchDepth > 0)
        ? Math.min(12, Math.round(popouts.bar.notchDepth * 0.5)) : 0
    // chrome: header row (10 + 18) and rule gap (12) above the body, or a 10px top pad; a 12px pad below, matching the sides
    readonly property real topChrome: (titleText.length > 0 ? 40 : 10) + notchPad
    readonly property real bodyH: body ? Math.max(0, body.implicitHeight) : 0
    readonly property real flickH: Math.max(0, Math.min(maxBodyH, maxPanelH - topChrome - 12, bodyH))

    // Inkline draws a picture beside the body (modules/inkline); 0 while it is off
    readonly property real inkW: popouts.bar && popouts.bar.ink ? popouts.bar.ink.room(name) : 0

    implicitWidth: panelW + inkW
    implicitHeight: Math.max(flickH + topChrome + 12, inkW > 0 ? inkW + 10 + notchPad : 0)
    width: implicitWidth
    height: implicitHeight
    anchors.top: popouts.isBottom ? undefined : parent.top
    anchors.bottom: popouts.isBottom ? parent.bottom : undefined
    anchors.horizontalCenter: parent.horizontalCenter
    // The panel flows from island to island (PopoutTravel): the page that leaves goes with it and fades first, the next one comes in after it.
    readonly property bool mine: popouts.shownName === name
    opacity: 0
    visible: opacity > 0
    onMineChanged: turn()
    Component.onCompleted: turn()
    function turn() {
        fade.stop()
        if (popouts.instant || popouts.reveal <= 0 || Theme.reducedMotion) { opacity = mine ? 1 : 0; return }
        wait.duration = mine ? Theme.animMs(50) : 0
        shade.to = mine ? 1 : 0; shade.duration = Theme.animMs(mine ? 150 : 90)
        fade.start()
    }
    SequentialAnimation {
        id: fade
        PauseAnimation { id: wait }
        NumberAnimation { id: shade; target: page; property: "opacity"; easing.type: Easing.OutCubic }
    }
    enabled: here

    transform: Translate {
        y: page.mine ? 0 : (page.popouts.isBottom ? -4 : 4)     // enter away from the bar edge so the header never sits outside the panel clip
        Behavior on y {
            enabled: page.popouts.open && !page.popouts.instant && !Theme.reducedMotion
            NumberAnimation {
                duration: Theme.animMs(150)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.emphasizedDecel
            }
        }
    }
    RowLayout {
        id: header
        visible: page.titleText.length > 0
        x: 12 + page.inkW; y: 10 + page.notchPad
        width: parent.width - 24 - page.inkW
        height: visible ? 18 : 0
        BentoLabel { text: page.titleText; font.pixelSize: Theme.sizeMd }
        Item { Layout.fillWidth: true }
        BentoLabel { text: page.metaText; color: page.metaCol; font.pixelSize: Theme.sizeRead }
    }
    Rectangle {
        visible: header.visible
        x: 12 + page.inkW; y: header.y + header.height + 5
        width: parent.width - 24 - page.inkW; height: 1
        color: Theme.hairline
    }

    Loader {
        active: page.inkW > 0
        x: 12; y: 12 + page.notchPad; width: page.inkW - 14; height: width
        Component.onCompleted: if (active) setSource("../inkline/InklinePictureArea.qml", { popouts: page.popouts, page: page.name })
        onActiveChanged: if (active) setSource("../inkline/InklinePictureArea.qml", { popouts: page.popouts, page: page.name })
    }

    Flickable {
        id: flick
        x: 12 + page.inkW
        y: header.visible ? header.y + header.height + 12 : (10 + page.notchPad)
        width: parent.width - 24 - page.inkW
        height: page.flickH
        contentHeight: page.bodyH
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: interactive

        Loader {
            id: bodyLoader
            width: flick.width
            active: page.prepared || page.here || (page.visible && page.popouts.reveal > 0)
            sourceComponent: page.bodyComponent
        }
    }
}
