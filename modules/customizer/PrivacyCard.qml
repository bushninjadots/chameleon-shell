pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// PrivacyCard — SYSTEM › PRIVACY: activity tracking, app attribution and online music lookups.
CustomizerCard {
    id: activityPrivacy
    title: qsTr("Activity privacy")
    description: qsTr("Estimated active minutes and coding-profile time, stored locally for up to 140 days. Older boot-log estimates are not measured active time. Turning tracking off keeps existing history. Online music lookups send the artist and title of what plays to cover-art and lyrics sites (never browser tabs or bare file names); off keeps it all on this machine.")
    CustomizerChoice { text: SystemActivityService.enabled ? qsTr("TRACKING: ON") : qsTr("TRACKING: OFF"); onPicked: ShellState.set("layout", "activityTracking", !SystemActivityService.enabled) }
    CustomizerChoice { text: SystemActivityService.trackApps ? qsTr("APP ATTRIBUTION: ON") : qsTr("APP ATTRIBUTION: OFF"); onPicked: ShellState.set("layout", "activityTrackApps", !SystemActivityService.trackApps) }
    CustomizerChoice { text: MprisService.online ? qsTr("ONLINE MUSIC LOOKUPS: ON") : qsTr("ONLINE MUSIC LOOKUPS: OFF"); hint: qsTr("Cover art and lyrics from iTunes, Deezer, MusicBrainz and LRCLIB"); onPicked: ShellState.set("layout", "mediaOnline", !MprisService.online) }
    property bool confirmErase: false
    CustomizerChoice { text: activityPrivacy.confirmErase ? qsTr("CONFIRM ERASE HISTORY") : qsTr("ERASE HISTORY"); onPicked: { if (activityPrivacy.confirmErase) { SystemActivityService.clearHistory(); activityPrivacy.confirmErase = false } else { activityPrivacy.confirmErase = true; eraseTimeout.restart() } } }
    Timer { id: eraseTimeout; interval: 6000; onTriggered: activityPrivacy.confirmErase = false }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.Wrap; text: SystemActivityService.saveError; visible: text.length > 0; color: Theme.warning }
}
