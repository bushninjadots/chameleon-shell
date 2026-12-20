pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.bento

// BarPopoutPage — crossfading/sliding page wrapper inside BarPopoutStage with lazy body loading.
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

    implicitWidth: panelW
    implicitHeight: flickH + topChrome + 12
    width: implicitWidth
    height: implicitHeight
    anchors.top: popouts.isBottom ? undefined : parent.top
    anchors.bottom: popouts.isBottom ? parent.bottom : undefined
    anchors.horizontalCenter: parent.horizontalCenter
    opacity: popouts.shownName === name ? 1 : 0
    // The host resizes immediately. Never paint the outgoing body inside the new page.
    visible: popouts.shownName === name && opacity > 0
    enabled: here

    transform: Translate {
        y: page.popouts.shownName === page.name ? 0 : (page.popouts.isBottom ? -4 : 4)     // enter away from the bar edge so the header never sits outside the panel clip
        Behavior on y {
            enabled: page.popouts.open && !page.popouts.instant && !Theme.reducedMotion
            NumberAnimation {
                duration: Theme.animMs(150)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.emphasizedDecel
            }
        }
    }
    Behavior on opacity {
        enabled: page.popouts.open && !page.popouts.instant && !Theme.reducedMotion
        NumberAnimation {
            duration: Theme.animMs(145)
            easing.type: Easing.OutCubic
        }
    }

    RowLayout {
        id: header
        visible: page.titleText.length > 0
        x: 12; y: 10 + page.notchPad
        width: parent.width - 24
        height: visible ? 18 : 0
        BentoLabel { text: page.titleText; font.pixelSize: Theme.sizeMd }
        Item { Layout.fillWidth: true }
        BentoLabel { text: page.metaText; color: page.metaCol; font.pixelSize: Theme.sizeXs }
    }
    Rectangle {
        visible: header.visible
        x: 12; y: header.y + header.height + 5
        width: parent.width - 24; height: 1
        color: Theme.hairline
    }

    Flickable {
        id: flick
        x: 12
        y: header.visible ? header.y + header.height + 12 : (10 + page.notchPad)
        width: parent.width - 24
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
