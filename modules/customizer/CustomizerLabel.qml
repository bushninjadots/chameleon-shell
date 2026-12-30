import QtQuick
import qs.components

// CustomizerLabel — a label in Settings (ChamLabel). One that may wrap is an explanation: lighter, and with air between its lines.
ChamLabel {
    readonly property bool prose: wrapMode !== Text.NoWrap
    font { letterSpacing: prose ? 0.2 : 0.5; weight: prose ? Font.Normal : Font.Bold }
    lineHeight: prose ? 1.2 : 1
}
