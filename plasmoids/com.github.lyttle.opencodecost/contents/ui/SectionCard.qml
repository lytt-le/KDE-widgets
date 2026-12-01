import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

Rectangle {
    id: card

    property alias title: titleLabel.text
    default property alias contentData: body.data

    readonly property real smallPointSize: Kirigami.Theme.defaultFont.pointSize > 0
        ? Math.max(6, Kirigami.Theme.defaultFont.pointSize - 1)
        : 8

    Layout.fillWidth: true
    radius: Kirigami.Units.cornerRadius
    color: Qt.rgba(Kirigami.Theme.textColor.r,
                   Kirigami.Theme.textColor.g,
                   Kirigami.Theme.textColor.b, 0.05)
    implicitHeight: body.implicitHeight + Kirigami.Units.largeSpacing * 2
    border.width: 1
    border.color: Qt.rgba(Kirigami.Theme.textColor.r,
                          Kirigami.Theme.textColor.g,
                          Kirigami.Theme.textColor.b, 0.08)

    ColumnLayout {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents.Label {
            id: titleLabel
            Layout.fillWidth: true
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            font.weight: Font.DemiBold
            font.capitalization: Font.AllUppercase
            font.pointSize: card.smallPointSize
            opacity: 0.6
        }
    }
}
