import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_refreshInterval: intervalBox.value
    property alias cfg_showLabel: showLabelBox.checked
    property string cfg_labelSource
    property alias cfg_warnThreshold: warnBox.value
    property alias cfg_criticalThreshold: criticalBox.value

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: intervalBox
            Kirigami.FormData.label: i18n("Check every:")
            from: 60
            to: 3600
            stepSize: 30
            textFromValue: function (value) {
                return value % 60 === 0 ? i18np("%1 minute", "%1 minutes", value / 60)
                                        : i18np("%1 second", "%1 seconds", value);
            }
            valueFromText: function (text) {
                return parseInt(text) * 60;
            }
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: showLabelBox
            Kirigami.FormData.label: i18n("Panel:")
            text: i18n("Show a percentage next to the gauge")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Percentage shows:")
            enabled: showLabelBox.checked
            textRole: "label"
            valueRole: "key"
            model: [
                { key: "five_hour", label: i18n("Session (5-hour)") },
                { key: "seven_day", label: i18n("Weekly") },
                { key: "seven_day_opus", label: i18n("Weekly Opus") }
            ]
            Component.onCompleted: currentIndex = indexOfValue(cfg_labelSource)
            onActivated: cfg_labelSource = currentValue
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.SpinBox {
            id: warnBox
            Kirigami.FormData.label: i18n("Turn amber at:")
            from: 1
            to: 100
            textFromValue: function (value) { return i18n("%1%", value); }
            valueFromText: function (text) { return parseInt(text); }
        }

        QQC2.SpinBox {
            id: criticalBox
            Kirigami.FormData.label: i18n("Turn red at:")
            from: 1
            to: 100
            textFromValue: function (value) { return i18n("%1%", value); }
            valueFromText: function (text) { return parseInt(text); }
        }
    }
}
