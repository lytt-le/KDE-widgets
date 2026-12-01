import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    Layout.minimumWidth: Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 10
    Layout.preferredWidth: Kirigami.Units.gridUnit * 20
    Layout.preferredHeight: Math.min(Kirigami.Units.gridUnit * 24,
                                      Math.max(Layout.minimumHeight,
                                               sessionColumn.implicitHeight + Kirigami.Units.gridUnit * 4))

    collapseMarginsHint: true

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                width: Kirigami.Units.iconSizes.small
                height: width
                radius: width / 2
                color: root.aggregateColor
            }

            PlasmaExtras.Heading {
                level: 4
                text: i18n("Agent Sessions")
                Layout.fillWidth: true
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

    QQC2.ScrollView {
        anchors.fill: parent
        focus: true
        contentWidth: availableWidth

        ColumnLayout {
            id: sessionColumn
            width: parent.width
            spacing: 0

            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.gridUnit * 2
                Layout.alignment: Qt.AlignHCenter
                visible: root.sessions.length === 0
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    Layout.alignment: Qt.AlignHCenter
                    source: root.ok ? "dialog-ok-apply" : "dialog-warning"
                    implicitWidth: Kirigami.Units.iconSizes.large
                    implicitHeight: Kirigami.Units.iconSizes.large
                    opacity: 0.6
                }

                PlasmaComponents.Label {
                    Layout.alignment: Qt.AlignHCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: root.ok ? i18n("No active sessions") : (root.errorText || i18n("Could not read session state"))
                    opacity: 0.7
                }
            }

            Repeater {
                model: root.sessions

                delegate: Rectangle {
                    id: sessionRow
                    required property var modelData

                    Layout.fillWidth: true
                    implicitHeight: rowLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
                    color: sessionMouse.containsMouse ? Kirigami.Theme.hoverColor : "transparent"
                    radius: Kirigami.Units.cornerRadius

                    MouseArea {
                        id: sessionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                    }

                    RowLayout {
                        id: rowLayout
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing

                        Rectangle {
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 5
                            width: 10
                            height: 10
                            radius: 5
                            color: root.colorFor(sessionRow.modelData.color)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: sessionRow.modelData.name
                                elide: Text.ElideRight
                                font.weight: Font.DemiBold
                            }

                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: sessionRow.modelData.color === "red" && sessionRow.modelData.needs
                                    ? sessionRow.modelData.needs
                                    : sessionRow.modelData.detail
                                visible: text !== ""
                                opacity: 0.75
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.pointSize: root.smallPointSize
                            }

                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: root.stateLabel(sessionRow.modelData.color)
                                color: root.colorFor(sessionRow.modelData.color)
                                font.pointSize: root.smallPointSize
                            }
                        }

                        PlasmaComponents.Label {
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 2
                            text: root.sourceLabel(sessionRow.modelData.source)
                            opacity: 0.5
                            font.pointSize: root.smallPointSize
                        }
                    }
                }
            }
        }
    }

    footer: PlasmaExtras.PlasmoidHeading {
        position: PlasmaComponents.ToolBar.Footer
        visible: root.fetchedAt > 0

        PlasmaComponents.Label {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.6
            font.pointSize: root.smallPointSize
            text: root.loading ? i18n("Checking…") : i18n("%1 session(s) tracked", root.sessions.length)
        }
    }
}
