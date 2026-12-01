import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    Layout.minimumWidth: Kirigami.Units.gridUnit * 17
    Layout.minimumHeight: Kirigami.Units.gridUnit * 14
    Layout.preferredWidth: Kirigami.Units.gridUnit * 19
    Layout.preferredHeight: contentColumn.implicitHeight + Kirigami.Units.gridUnit * 4

    collapseMarginsHint: true

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            PlasmaExtras.Heading {
                level: 4
                text: i18n("Claude Usage")
                Layout.fillWidth: true
            }

            PlasmaComponents.Label {
                visible: root.plan !== ""
                text: root.plan.toUpperCase()
                opacity: 0.6
                font.pointSize: root.smallPointSize
            }

            PlasmaComponents.ToolButton {
                icon.name: "view-refresh"
                display: PlasmaComponents.AbstractButton.IconOnly
                enabled: !root.loading
                text: i18n("Refresh now")
                PlasmaComponents.ToolTip.text: text
                PlasmaComponents.ToolTip.visible: hovered
                PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                onClicked: root.refresh()
            }
        }
    }

    ColumnLayout {
        id: contentColumn
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.largeSpacing

        // Shown when the helper could not reach the API. If a cached reading is
        // still around, the windows below stay visible underneath this banner.
        Rectangle {
            Layout.fillWidth: true
            visible: !root.ok && root.errorText !== ""
            radius: Kirigami.Units.cornerRadius
            implicitHeight: errorColumn.implicitHeight + Kirigami.Units.largeSpacing
            color: Qt.rgba(Kirigami.Theme.negativeTextColor.r,
                           Kirigami.Theme.negativeTextColor.g,
                           Kirigami.Theme.negativeTextColor.b, 0.12)

            ColumnLayout {
                id: errorColumn
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.largeSpacing
                spacing: 0

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: root.errorText
                    color: Kirigami.Theme.negativeTextColor
                    wrapMode: Text.WordWrap
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    visible: root.errorHint !== ""
                    text: root.errorHint
                    opacity: 0.75
                    wrapMode: Text.WordWrap
                    font.pointSize: root.smallPointSize
                }
            }
        }

        Repeater {
            model: root.windows

            ColumnLayout {
                required property var modelData

                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
                    Layout.fillWidth: true

                    PlasmaComponents.Label {
                        text: modelData.label
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    PlasmaComponents.Label {
                        text: i18n("%1%", Math.round(modelData.percent))
                        color: root.severityColor(modelData.percent)
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.25
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Kirigami.Units.gridUnit * 0.45
                    radius: height / 2
                    color: Qt.rgba(Kirigami.Theme.textColor.r,
                                   Kirigami.Theme.textColor.g,
                                   Kirigami.Theme.textColor.b, 0.15)

                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        width: Math.max(parent.height,
                                        parent.width * Math.min(modelData.percent, 100) / 100)
                        color: root.severityColor(modelData.percent)
                        Behavior on width {
                            NumberAnimation {
                                duration: Kirigami.Units.longDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: i18n("Resets %1", root.formatReset(modelData.resetsAt))
                        opacity: 0.75
                        elide: Text.ElideRight
                        font.pointSize: root.smallPointSize
                    }

                    PlasmaComponents.Label {
                        text: root.formatCountdown(modelData.resetsAt)
                        opacity: 0.75
                        font.pointSize: root.smallPointSize
                        font.features: { "tnum": 1 }
                    }
                }
            }
        }

        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true
        }
    }

    footer: PlasmaExtras.PlasmoidHeading {
        position: PlasmaComponents.ToolBar.Footer
        visible: root.fetchedAt > 0

        RowLayout {
            anchors.fill: parent

            PlasmaComponents.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                opacity: 0.6
                font.pointSize: root.smallPointSize
                elide: Text.ElideRight
                text: {
                    if (root.loading) {
                        return i18n("Checking\u2026");
                    }
                    var age = (root.now - root.fetchedAt) / 1000;
                    return root.stale
                        ? i18n("Cached reading from %1", root.formatAge(age))
                        : i18n("Updated %1", root.formatAge(age));
                }
            }
        }
    }
}
