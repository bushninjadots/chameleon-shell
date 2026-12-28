import QtQuick
import qs.services
import qs.components
import qs.modules.bento

// NotifCatchUp — at the top of the history: hear what the spoken news brought and nobody listened to (NewsService.catchUp).
BentoPillChip {
    visible: NewsService.live && (NewsService.speaking || NewsService.missed.length > 0)
    compact: true
    text: NewsService.speaking ? qsTr("STOP TALKING") : qsTr("CATCH ME UP · %1").arg(NewsService.missed.length)
    label: NewsService.speaking ? qsTr("Stop the voice") : qsTr("Hear what you missed, in two minutes")
    onActivated: NewsService.speaking ? NewsService.stop() : NewsService.catchUp()
}
