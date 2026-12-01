import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_refreshInterval: intervalBox.value
    property alias cfg_showLabel: showLabelBox.checked
    property alias cfg_days: daysBox.value
    property alias cfg_showModels: showModelsBox.checked

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: intervalBox
            Kirigami.FormData.label: i18n("Check every:")
            from: 30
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
            text: i18n("Show the cost next to the icon")
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.SpinBox {
            id: daysBox
            Kirigami.FormData.label: i18n("Time range:")
            from: 0
            to: 3650
            textFromValue: function (value) {
                return value === 0 ? i18n("All time")
                                   : i18np("%1 day", "%1 days", value);
            }
            valueFromText: function (text) {
                return parseInt(text);
            }
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: showModelsBox
            Kirigami.FormData.label: i18n("Popup:")
            text: i18n("Show per-model statistics")
        }
    }
}
