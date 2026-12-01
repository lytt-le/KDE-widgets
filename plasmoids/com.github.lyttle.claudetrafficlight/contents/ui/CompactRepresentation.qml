import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    // Panel thickness: the axis the panel does not grow along.
    readonly property int thickness: vertical ? compact.width : compact.height
    readonly property int dotSide: Math.max(6, Math.min(thickness - Kirigami.Units.smallSpacing, Kirigami.Units.iconSizes.small))

    Layout.minimumWidth: vertical ? -1 : dotSide + Kirigami.Units.smallSpacing * 2
    Layout.minimumHeight: vertical ? dotSide + Kirigami.Units.smallSpacing * 2 : -1
    Layout.preferredWidth: Layout.minimumWidth
    Layout.preferredHeight: Layout.minimumHeight

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: function (mouse) {
        if (mouse.button === Qt.MiddleButton) {
            root.refresh();
        } else {
            root.expanded = !root.expanded;
        }
    }

    Rectangle {
        id: dot
        anchors.centerIn: parent
        width: compact.dotSide
        height: compact.dotSide
        radius: width / 2
        color: root.aggregateColor
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.25)

        Behavior on color {
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }

        // Hover ring, drawn slightly outside the dot so it never dims the fill.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: width / 2
            color: "transparent"
            border.width: compact.containsMouse ? 1 : 0
            border.color: Kirigami.Theme.highlightColor
        }
    }
}
