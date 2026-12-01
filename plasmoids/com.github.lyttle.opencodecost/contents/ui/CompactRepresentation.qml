import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int thickness: vertical ? compact.width : compact.height
    readonly property bool showLabel: Plasmoid.configuration.showLabel && !vertical
    readonly property int iconSide: Math.max(Kirigami.Units.iconSizes.small,
                                             Math.min(Math.round(thickness * 0.7),
                                                      Kirigami.Units.iconSizes.smallMedium))

    Layout.minimumWidth: vertical ? -1 : layout.implicitWidth
    Layout.minimumHeight: vertical ? layout.implicitHeight : -1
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

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: "view-financial-budget"
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: compact.iconSide
            Layout.preferredHeight: compact.iconSide
            active: compact.containsMouse
        }

        PlasmaComponents.Label {
            visible: compact.showLabel
            Layout.alignment: Qt.AlignVCenter
            text: root.costText
            color: root.ok ? Kirigami.Theme.textColor : Kirigami.Theme.negativeTextColor
            font.pointSize: root.smallPointSize
            font.features: { "tnum": 1 }
        }
    }
}
