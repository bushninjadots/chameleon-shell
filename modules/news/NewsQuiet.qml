import QtQuick
import qs.services

// NewsQuiet — "Quiet pill": the voice as a thread, and the words beside it. In the bar's middle (NewsBarMount) or in a pill bar's own pill.
Item {
    id: root
    property bool here: true
    clip: true
    NewsThread { id: thread; here: root.here; width: 44; height: Math.min(18, parent.height); anchors.verticalCenter: parent.verticalCenter }
    NewsCaption { here: root.here; size: Theme.sizeMd; anchors { left: thread.right; leftMargin: 10; right: parent.right; top: parent.top; bottom: parent.bottom } }
}
