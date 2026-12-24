pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../bar/ModuleCatalog.js" as Catalog

// ModulePlaceRow — "Move to": the other sections of a module's bar, or the other corners.
ColumnLayout {
    id: place
    required property string barId
    required property string section
    signal move(string to)
    Layout.fillWidth: true
    CustomizerLabel {
        text: place.section.indexOf("notch") === 0 ? qsTr("Move to (now in notch %1)").arg(Number(place.section.slice(5)) + 1) : qsTr("Move to")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        Repeater {
            model: place.barId === "corner" ? Catalog.cornerIds : Catalog.sectionsFor(place.barId)
            CustomizerChoice {
                required property string modelData
                text: Catalog.placeNames[modelData]; active: place.section === modelData
                onPicked: if (!active) place.move(modelData)
            }
        }
    }
}
