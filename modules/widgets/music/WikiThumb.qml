import QtQuick

// WikiThumb — how far a list of the Artist wiki widget is scrolled: a thin mark at its right edge, only when there is more.
Rectangle {
    required property var view                   // the Flickable, whose content this is part of
    readonly property real part: view.contentHeight > 0 ? view.height / view.contentHeight : 1
    visible: part < 0.99
    parent: view
    anchors.right: parent.right
    width: 3; radius: width / 2
    height: Math.max(16, view.height * part)
    y: view.contentHeight > view.height ? (view.height - height) * Math.max(0, Math.min(1, view.contentY / (view.contentHeight - view.height))) : 0
    color: view.host.accentPrimary
    Accessible.ignored: true
}
