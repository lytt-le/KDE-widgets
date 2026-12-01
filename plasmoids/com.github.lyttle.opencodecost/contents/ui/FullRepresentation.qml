import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    Layout.minimumWidth: Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 12
    Layout.preferredWidth: Kirigami.Units.gridUnit * 20
    Layout.preferredHeight: Kirigami.Units.gridUnit * 26

    collapseMarginsHint: true

    readonly property color trackColor: Qt.rgba(Kirigami.Theme.textColor.r,
                                                Kirigami.Theme.textColor.g,
                                                Kirigami.Theme.textColor.b, 0.15)

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            PlasmaExtras.Heading {
                level: 4
                text: i18n("OpenCode Usage")
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            PlasmaComponents.Label {
                text: Plasmoid.configuration.days > 0
                    ? i18np("Last %1 day", "Last %1 days", Plasmoid.configuration.days)
                    : i18n("All time")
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

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(contentColumn.implicitHeight, height)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick

        ColumnLayout {
            id: contentColumn
            width: flick.width
            spacing: Kirigami.Units.largeSpacing

            // Shown when the helper could not read the database.
            Rectangle {
                Layout.fillWidth: true
                visible: !root.ok && root.errorText !== ""
                radius: Kirigami.Units.cornerRadius
                implicitHeight: errorLabel.implicitHeight + Kirigami.Units.largeSpacing * 2
                color: Qt.rgba(Kirigami.Theme.negativeTextColor.r,
                               Kirigami.Theme.negativeTextColor.g,
                               Kirigami.Theme.negativeTextColor.b, 0.12)

                PlasmaComponents.Label {
                    id: errorLabel
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.largeSpacing * 2
                    text: root.errorText
                    color: Kirigami.Theme.negativeTextColor
                    wrapMode: Text.WordWrap
                }
            }

            SectionCard {
                title: i18n("Overview")

                StatRow {
                    label: i18n("Sessions")
                    value: String(root.overview.sessions || 0)
                }
                StatRow {
                    label: i18n("Messages")
                    value: String(root.overview.messages || 0)
                }
                StatRow {
                    label: i18n("Days")
                    value: String(root.overview.days || 0)
                }
            }

            SectionCard {
                title: i18n("Cost & Tokens")

                StatRow {
                    label: i18n("Total Cost")
                    value: root.formatCost(root.cost.total, 2)
                    emphasis: true
                }
                StatRow {
                    label: i18n("Avg Cost / Day")
                    value: root.formatCost(root.cost.avgPerDay, 2)
                }
                StatRow {
                    label: i18n("Avg Tokens / Session")
                    value: root.formatTokens(root.cost.avgTokensPerSession)
                }
                StatRow {
                    label: i18n("Median Tokens / Session")
                    value: root.formatTokens(root.cost.medianTokensPerSession)
                }
                StatRow {
                    label: i18n("Input")
                    value: root.formatTokens(root.cost.input)
                }
                StatRow {
                    label: i18n("Output")
                    value: root.formatTokens(root.cost.output)
                }
                StatRow {
                    label: i18n("Cache Read")
                    value: root.formatTokens(root.cost.cacheRead)
                }
                StatRow {
                    label: i18n("Cache Write")
                    value: root.formatTokens(root.cost.cacheWrite)
                }
            }

            SectionCard {
                visible: Plasmoid.configuration.showModels && root.models.length > 0
                title: i18n("Model Usage")

                Repeater {
                    model: root.models

                    ColumnLayout {
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        Layout.topMargin: index > 0 ? Kirigami.Units.largeSpacing : 0
                        spacing: 0

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            Layout.bottomMargin: Kirigami.Units.smallSpacing
                            text: modelData.id
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        StatRow {
                            label: i18n("Messages")
                            value: String(modelData.messages)
                        }
                        StatRow {
                            label: i18n("Input Tokens")
                            value: root.formatTokens(modelData.input)
                        }
                        StatRow {
                            label: i18n("Output Tokens")
                            value: root.formatTokens(modelData.output)
                        }
                        StatRow {
                            label: i18n("Cache Read")
                            value: root.formatTokens(modelData.cacheRead)
                        }
                        StatRow {
                            label: i18n("Cache Write")
                            value: root.formatTokens(modelData.cacheWrite)
                        }
                        StatRow {
                            label: i18n("Cost")
                            value: root.formatCost(modelData.cost, 4)
                            emphasis: true
                        }
                    }
                }
            }

            SectionCard {
                visible: root.tools.length > 0
                title: i18n("Tool Usage")

                Repeater {
                    model: root.tools

                    RowLayout {
                        required property var modelData

                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                            Layout.alignment: Qt.AlignVCenter
                            text: modelData.name
                            elide: Text.ElideRight
                            font.pointSize: root.smallPointSize
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            implicitHeight: Math.round(Kirigami.Units.gridUnit * 0.45)

                            Rectangle {
                                anchors.fill: parent
                                radius: height / 2
                                color: full.trackColor
                            }

                            Rectangle {
                                anchors.left: parent.left
                                height: parent.height
                                radius: height / 2
                                color: Kirigami.Theme.highlightColor
                                width: parent.width * Math.min(modelData.percent, 100) / 100
                            }
                        }

                        PlasmaComponents.Label {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 4.5
                            Layout.alignment: Qt.AlignVCenter
                            horizontalAlignment: Text.AlignRight
                            text: modelData.count + " (" + Number(modelData.percent).toFixed(1) + "%)"
                            opacity: 0.85
                            font.pointSize: root.smallPointSize
                            font.features: { "tnum": 1 }
                        }
                    }
                }
            }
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
                text: root.loading
                    ? i18n("Checking\u2026")
                    : i18n("Updated %1", root.formatAge((root.now - root.fetchedAt) / 1000))
            }
        }
    }
}
