import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

MouseArea {
    id: launcher

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int thickness: vertical ? launcher.width : launcher.height
    readonly property int side: Math.max(16, Math.min(thickness, Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2))

    Layout.minimumWidth: vertical ? -1 : side
    Layout.minimumHeight: vertical ? side : -1
    Layout.preferredWidth: Layout.minimumWidth
    Layout.preferredHeight: Layout.minimumHeight

    hoverEnabled: true
    onClicked: root.launch()

    Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.smallSpacing
        color: Kirigami.Theme.highlightColor
        opacity: launcher.containsMouse ? 0.2 : 0
        Behavior on opacity {
            NumberAnimation { duration: Kirigami.Units.shortDuration }
        }
    }

    Image {
        anchors.fill: parent
        anchors.margins: Math.round(parent.height * 0.18)
        source: root.iconPath
        sourceSize.width: width
        sourceSize.height: height
        fillMode: Image.PreserveAspectFit
    }
}
