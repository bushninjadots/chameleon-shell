import QtQuick
import QtQuick.Layouts
import qs.services

// CustomizerNote — one wrapped line of explanation inside a settings card.
CustomizerLabel {
    Layout.fillWidth: true
    wrapMode: Text.WordWrap
    color: Theme.textSecondary
    font.pixelSize: Theme.sizeRead
}
