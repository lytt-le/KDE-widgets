import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property string cfg_fontFamily
    property int cfg_fontWeight
    property string cfg_fontFamilyDefault
    property int cfg_fontWeightDefault
    property bool cfg_glassRim
    property bool cfg_glassRimDefault

    readonly property var weights: [
        { value: 100, label: i18n("Thin") },
        { value: 200, label: i18n("Extra Light") },
        { value: 300, label: i18n("Light") },
        { value: 400, label: i18n("Regular") },
        { value: 500, label: i18n("Medium") },
        { value: 600, label: i18n("Semi Bold") },
        { value: 700, label: i18n("Bold") },
        { value: 800, label: i18n("Extra Bold") },
        { value: 900, label: i18n("Black") }
    ]

    readonly property var allFamilies: Qt.fontFamilies()

    Kirigami.FormLayout {
        Kirigami.SearchField {
            id: search
            Kirigami.FormData.label: i18n("Font:")
            implicitWidth: Kirigami.Units.gridUnit * 18
            placeholderText: i18n("Search %1 fonts…", allFamilies.length)
            // Arrow through the matches without leaving the search box.
            Keys.onUpPressed: familyList.step(-1)
            Keys.onDownPressed: familyList.step(1)
            Keys.onPressed: function (event) {
                if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                    familyList.step(event.key === Qt.Key_PageUp ? -familyList.pageRows : familyList.pageRows);
                    event.accepted = true;
                }
            }
        }

        // Deliberately not a ComboBox: the desktop style's ComboBox builds a
        // menu item for every entry and re-measures them all as each is
        // added, which freezes plasmashell with thousands of fonts installed.
        // A ListView only creates the rows on screen, as long as its height
        // is fixed (here by the Frame); left to size itself it grows to fit
        // every row.
        QQC2.Frame {
            implicitWidth: Kirigami.Units.gridUnit * 18
            implicitHeight: Kirigami.Units.gridUnit * 12
            padding: 1
            Kirigami.Theme.colorSet: Kirigami.Theme.View
            Kirigami.Theme.inherit: false
            background: Rectangle {
                color: Kirigami.Theme.backgroundColor
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
                radius: Kirigami.Units.cornerRadius
            }

            ListView {
                id: familyList
                anchors.fill: parent
                clip: true
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                model: {
                    var q = search.text.trim().toLowerCase();
                    return q === "" ? allFamilies
                                    : allFamilies.filter(function (f) { return f.toLowerCase().indexOf(q) !== -1; });
                }
                currentIndex: model.indexOf(cfg_fontFamily)
                onModelChanged: positionViewAtIndex(Math.max(0, currentIndex), ListView.Center)
                Component.onCompleted: positionViewAtIndex(Math.max(0, currentIndex), ListView.Center)

                // Keys select a font directly rather than moving currentIndex,
                // which would break its binding to cfg_fontFamily.
                keyNavigationEnabled: false
                activeFocusOnTab: true
                readonly property int pageRows: Math.max(1, Math.floor(height / Math.max(1, currentItem ? currentItem.height : 30)) - 1)

                function step(delta) {
                    if (count === 0) {
                        return;
                    }
                    var i = currentIndex < 0 ? (delta > 0 ? 0 : count - 1)
                                             : Math.max(0, Math.min(count - 1, currentIndex + delta));
                    select(i);
                }
                function select(i) {
                    cfg_fontFamily = model[i];
                    positionViewAtIndex(i, ListView.Contain);
                }

                Keys.onUpPressed: step(-1)
                Keys.onDownPressed: step(1)
                Keys.onPressed: function (event) {
                    switch (event.key) {
                    case Qt.Key_PageUp: step(-pageRows); break;
                    case Qt.Key_PageDown: step(pageRows); break;
                    case Qt.Key_Home: if (count > 0) select(0); break;
                    case Qt.Key_End: if (count > 0) select(count - 1); break;
                    default: return;
                    }
                    event.accepted = true;
                }

                delegate: QQC2.ItemDelegate {
                    required property string modelData
                    width: ListView.view.width
                    text: modelData
                    highlighted: modelData === cfg_fontFamily
                    onClicked: {
                        cfg_fontFamily = modelData;
                        familyList.forceActiveFocus();
                    }
                }
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Weight:")
            textRole: "label"
            valueRole: "value"
            model: weights
            currentIndex: weights.findIndex(function (w) { return w.value === cfg_fontWeight; })
            onActivated: cfg_fontWeight = currentValue
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Edge:")
            text: i18n("Glass rim")
            checked: cfg_glassRim
            onToggled: cfg_glassRim = checked
        }

        QQC2.Label {
            Kirigami.FormData.label: i18n("Preview:")
            text: "10:30"
            font.family: cfg_fontFamily
            font.weight: cfg_fontWeight || Font.ExtraBold
            font.pixelSize: Kirigami.Units.gridUnit * 3
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: i18n("Heavier weights give the glass more to refract; thin fonts look faint. Fonts without the chosen weight fall back to the nearest one available.")
        }
    }
}
