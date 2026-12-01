import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property string cfg_model
    property alias cfg_maxTokens: maxTokensBox.value
    property alias cfg_systemPrompt: systemPromptField.text
    property alias cfg_keepHistory: keepHistoryBox.checked
    property alias cfg_clearOnClose: clearOnCloseBox.checked

    Kirigami.FormLayout {
        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Ask:")
            textRole: "label"
            valueRole: "key"
            model: [
                { key: "claude-haiku-4-5-20251001", label: i18n("Haiku 4.5 — fastest") },
                { key: "claude-sonnet-5", label: i18n("Sonnet 5 — balanced") },
                { key: "claude-opus-5", label: i18n("Opus 5 — most capable") }
            ]
            Component.onCompleted: {
                var i = indexOfValue(cfg_model);
                currentIndex = i === -1 ? 0 : i;
            }
            onActivated: cfg_model = currentValue
        }

        QQC2.SpinBox {
            id: maxTokensBox
            Kirigami.FormData.label: i18n("Answer limit:")
            from: 128
            to: 8192
            stepSize: 128
            textFromValue: function (value) { return i18n("%1 tokens", value); }
            valueFromText: function (text) { return parseInt(text); }
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: keepHistoryBox
            Kirigami.FormData.label: i18n("Conversation:")
            text: i18n("Follow-up questions remember earlier turns")
        }

        QQC2.CheckBox {
            id: clearOnCloseBox
            text: i18n("Start fresh each time the popup closes")
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.TextArea {
            id: systemPromptField
            Kirigami.FormData.label: i18n("Instructions:")
            implicitWidth: Kirigami.Units.gridUnit * 22
            implicitHeight: Kirigami.Units.gridUnit * 7
            wrapMode: TextEdit.Wrap
            placeholderText: i18n("Leave blank to use the built-in brief-answer instructions")
        }
    }
}
