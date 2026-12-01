import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    Layout.minimumWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumHeight: Kirigami.Units.gridUnit * 16
    Layout.preferredWidth: Kirigami.Units.gridUnit * 26
    Layout.preferredHeight: Kirigami.Units.gridUnit * 24

    collapseMarginsHint: true

    // Give the input the keyboard as soon as the popup opens, so the widget is
    // usable by typing straight after the shortcut.
    Connections {
        target: root
        function onExpandedChanged() {
            if (root.expanded) {
                root.seenTurns = root.turns.length;
                Qt.callLater(function () { input.forceActiveFocus(); });
            }
        }
    }

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            PlasmaExtras.Heading {
                Layout.alignment: Qt.AlignVCenter
                level: 4
                text: i18n("Quick Ask")
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Kirigami.Units.smallSpacing
                text: root.shortModelName
                opacity: 0.6
                elide: Text.ElideRight
                font.pointSize: root.smallPointSize
            }

            PlasmaComponents.ToolButton {
                icon.name: "edit-clear-all"
                display: PlasmaComponents.AbstractButton.IconOnly
                enabled: !root.busy && root.turns.length > 0
                text: i18n("New conversation")
                PlasmaComponents.ToolTip.text: text
                PlasmaComponents.ToolTip.visible: hovered
                PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                onClicked: {
                    root.newConversation();
                    input.forceActiveFocus();
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        QQC2.ScrollView {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            ListView {
                id: transcript
                spacing: Kirigami.Units.largeSpacing
                model: root.displayTurns
                // Keep the newest exchange in view as answers stream in.
                onCountChanged: positionViewAtEnd()

                delegate: ColumnLayout {
                    required property var modelData
                    width: ListView.view ? ListView.view.width : 0
                    spacing: 2

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: modelData.role === "user" ? i18n("You") : root.shortModelName
                        opacity: 0.55
                        font.pointSize: root.smallPointSize
                        font.weight: Font.DemiBold
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: modelData.text
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        // Answers are worth copying out of the popup.
                        onLinkActivated: Qt.openUrlExternally(link)

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            cursorShape: Qt.IBeamCursor
                        }
                    }
                }

                PlasmaExtras.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.gridUnit * 4
                    visible: transcript.count === 0 && root.errorText === ""
                    iconName: "help-hint"
                    text: i18n("Ask a question")
                    explanation: i18n("Answers stay here until you start a new conversation.")
                }
            }
        }

        PlasmaComponents.Label {
            Layout.fillWidth: true
            visible: root.errorText !== ""
            text: root.errorText
            color: "#da4453"
            wrapMode: Text.Wrap
            font.pointSize: root.smallPointSize
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.TextArea {
                id: input
                Layout.fillWidth: true
                // Without this the control's own implicit width sets the row's
                // minimum and pushes the send button off the edge.
                Layout.preferredWidth: 1
                Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                Layout.maximumHeight: Kirigami.Units.gridUnit * 6
                placeholderText: root.busy ? i18n("Waiting for an answer…")
                                           : i18n("Ask something… (Enter to send)")
                enabled: !root.busy
                wrapMode: TextEdit.Wrap
                selectByMouse: true

                // Enter sends; Shift+Enter starts a new line.
                Keys.onPressed: function (event) {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (event.modifiers & Qt.ShiftModifier) {
                            return;
                        }
                        event.accepted = true;
                        full.send();
                    } else if (event.key === Qt.Key_Escape) {
                        event.accepted = true;
                        root.expanded = false;
                    }
                }
            }

            PlasmaComponents.BusyIndicator {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                visible: root.busy
                running: visible
            }

            PlasmaComponents.ToolButton {
                Layout.alignment: Qt.AlignVCenter
                visible: !root.busy
                icon.name: "document-send"
                display: PlasmaComponents.AbstractButton.IconOnly
                enabled: input.text.trim() !== ""
                text: i18n("Send")
                PlasmaComponents.ToolTip.text: text
                PlasmaComponents.ToolTip.visible: hovered
                PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                onClicked: full.send()
            }
        }
    }

    function send() {
        var question = input.text;
        if (root.busy || question.trim() === "") {
            return;
        }
        root.ask(question);
        input.text = "";
    }
}
