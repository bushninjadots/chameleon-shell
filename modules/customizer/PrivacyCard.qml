pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// PrivacyCard — SYSTEM › LOCK & PRIVACY: activity tracking, app attribution and online music lookups.
CustomizerCard {
    id: activityPrivacy
    title: qsTr("Activity privacy")
    description: qsTr("Estimated active minutes and coding-profile time, stored locally for up to 140 days. Older boot-log estimates are not measured active time. Turning tracking off keeps existing history. Online music lookups send the artist and title of what plays to cover-art, lyrics and encyclopedia sites (never browser tabs or bare file names); off keeps it all on this machine.")
    TacticalToggle { settingsRow: true; label: qsTr("Activity tracking"); checked: SystemActivityService.enabled; onToggled: on => ShellState.set("layout", "activityTracking", on) }
    TacticalToggle { settingsRow: true; label: qsTr("Name the apps in the history"); checked: SystemActivityService.trackApps; onToggled: on => ShellState.set("layout", "activityTrackApps", on) }
    TacticalToggle { settingsRow: true; label: qsTr("Online music lookups (cover art, lyrics and artist pages from iTunes, Deezer, MusicBrainz, LRCLIB and Wikipedia)"); checked: MprisService.online; onToggled: on => ShellState.set("layout", "mediaOnline", on) }
    TacticalToggle { settingsRow: true; label: qsTr("Keep notifications after a restart (the last 50, in a file only you can read; off erases it)"); checked: NotificationService.keep; onToggled: on => ShellState.set("layout", "notifKeep", on) }
    property bool confirmErase: false
    CustomizerChoice { text: activityPrivacy.confirmErase ? qsTr("CONFIRM ERASE HISTORY") : qsTr("ERASE HISTORY"); onPicked: { if (activityPrivacy.confirmErase) { SystemActivityService.clearHistory(); activityPrivacy.confirmErase = false } else { activityPrivacy.confirmErase = true; eraseTimeout.restart() } } }
    Timer { id: eraseTimeout; interval: 6000; onTriggered: activityPrivacy.confirmErase = false }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.Wrap; text: SystemActivityService.saveError; visible: text.length > 0; color: Theme.warning }
}
