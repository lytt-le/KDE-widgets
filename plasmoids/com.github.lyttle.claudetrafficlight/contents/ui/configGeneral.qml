import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_refreshInterval: intervalBox.value
    property alias cfg_showClaude: claudeBox.checked
    property alias cfg_showOpenCode: opencodeBox.checked
    property alias cfg_opencodeWindow: windowBox.value

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: intervalBox
            Kirigami.FormData.label: i18n("Check every:")
            from: 2
            to: 300
            stepSize: 1
            textFromValue: function (value) {
                return i18np("%1 second", "%1 seconds", value);
            }
            valueFromText: function (text) {
                return parseInt(text);
            }
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: claudeBox
            Kirigami.FormData.label: i18n("Sources:")
            text: i18n("Claude Code")
        }

        QQC2.CheckBox {
            id: opencodeBox
            text: i18n("OpenCode")
        }

        QQC2.SpinBox {
            id: windowBox
            Kirigami.FormData.label: i18n("OpenCode window:")
            enabled: opencodeBox.checked
            from: 1
            to: 1440
            stepSize: 5
            textFromValue: function (value) {
                return i18np("%1 minute", "%1 minutes", value);
            }
            valueFromText: function (text) {
                return parseInt(text);
            }
        }
    }
}
