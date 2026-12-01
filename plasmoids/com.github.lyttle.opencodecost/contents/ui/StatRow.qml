import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

RowLayout {
    id: row

    property alias label: nameLabel.text
    property alias value: valueLabel.text
    property color valueColor: Kirigami.Theme.textColor
    property bool emphasis: false

    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents.Label {
        id: nameLabel
        Layout.fillWidth: true
        elide: Text.ElideRight
        opacity: 0.8
    }

    PlasmaComponents.Label {
        id: valueLabel
        color: row.valueColor
        font.features: { "tnum": 1 }
        font.weight: row.emphasis ? Font.DemiBold : Font.Normal
    }
}
