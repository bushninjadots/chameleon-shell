pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// RecordingCard — SYSTEM › LOCK & PRIVACY: what a screen recording holds. The REC module's right-click menu shows the same choices.
CustomizerCard {
    id: card
    title: qsTr("Screen recording")
    open: false
    searchWords: "record video capture microphone mic fps frame rate cursor audio"
    badge: CaptureService.recordChoices.mic ? qsTr("MIC ON") : qsTr("MIC OFF")
    description: qsTr("Used every time you record the screen or an area. In the bar, right-click REC for the same choices.")
    TacticalToggle { settingsRow: true; label: qsTr("Sound from the speakers"); checked: CaptureService.recordChoices.sound; onToggled: on => CaptureService.setRecordChoice("sound", on) }
    TacticalToggle { settingsRow: true; label: qsTr("Microphone"); checked: CaptureService.recordChoices.mic; onToggled: on => CaptureService.setRecordChoice("mic", on) }
    TacticalToggle { settingsRow: true; label: qsTr("Mouse pointer"); checked: CaptureService.recordChoices.cursor; onToggled: on => CaptureService.setRecordChoice("cursor", on) }
    CustomizerPicker {
        label: qsTr("Frames per second"); showLabel: true
        options: [ { v: 30, t: "30" }, { v: 60, t: "60" }, { v: 120, t: "120" } ]
        current: CaptureService.recordChoices.fps
        settingFile: "layout"; settingPath: "recording.fps"
        onChose: v => CaptureService.setRecordChoice("fps", v)
    }
}
