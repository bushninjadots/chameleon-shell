import QtQuick

// BentoPage — one view in the panel's clipped content area. Shows while current, or while sliding out.
// Incoming: opacity 0 -> 1 and Translate.x from ±24 (forward from the right, back from the left), driven by
// the panel's slideT. Outgoing fades over the first 40% and is gone after it, so it never waits on the eased
// tail of the slide (frames can arrive late right after a view loads). A face loads only while its page shows
// (keep: stays loaded).
Item {
    id: page
    required property var panel
    required property string name
    property Component face
    property bool keep: false
    readonly property bool current: page.panel.view === page.name
    readonly property bool leaving: page.panel.sliding && page.panel.slideT < 0.4 && page.panel.prevView === page.name && !page.current
    readonly property alias item: faceLoader.item

    visible: page.current || page.leaving
    enabled: page.current
    width: parent ? parent.width : 0
    implicitHeight: faceLoader.item ? faceLoader.item.implicitHeight : 0
    opacity: page.current ? page.panel.slideT : Math.max(0, 1 - page.panel.slideT / 0.4)
    transform: Translate { x: page.current ? (1 - page.panel.slideT) * 24 * page.panel.slideDir : 0 }

    Loader {
        id: faceLoader
        width: parent.width
        active: page.keep || page.visible
        sourceComponent: page.face
    }
}
