pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// RadioPart — one part of the radio you can do without (RadioCard): what it is for, and a button that fetches it or, after a second click, deletes it.
ColumnLayout {
    id: item
    required property string part        // "ai" | "ears", as station.sh calls them
    required property bool here
    required property string title
    required property string size
    required property string words
    property bool sure: false
    readonly property bool busy: RadioService.fetching && RadioService.part === item.part
    Layout.fillWidth: true
    Layout.topMargin: 8
    spacing: 6

    CustomizerLabel { Layout.fillWidth: true; text: item.title + (item.here ? qsTr(" · installed") : qsTr(" · not installed")); font.weight: Font.Bold }
    CustomizerNote { text: item.words }
    CustomizerChoice {
        enabled: !RadioService.fetching && !RadioService.removing
        text: item.busy ? (item.here ? qsTr("REMOVING") : qsTr("DOWNLOADING")) : !item.here ? qsTr("DOWNLOAD (%1)").arg(item.size) : (item.sure ? qsTr("CONFIRM: REMOVE ONLY THIS (%1)") : qsTr("REMOVE ONLY THIS (%1)")).arg(item.size)
        onPicked: {
            if (item.here && !item.sure) { item.sure = true; unsure.restart(); return }
            item.sure = false
            RadioService.changePart(item.here ? "drop" : "add", item.part)
        }
    }
    CustomizerNote { visible: RadioService.part === item.part && text !== ""; text: RadioService.partStep }   // how far it is, or why it did not come
    Timer { id: unsure; interval: 6000; onTriggered: item.sure = false }
}
