import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    // Panel thickness: the axis the panel does not grow along. Deriving the gauge
    // size from this (rather than from our own width) keeps the layout loop-free.
    readonly property int thickness: vertical ? compact.width : compact.height
    readonly property bool showLabel: Plasmoid.configuration.showLabel && !vertical
    readonly property var outer: root.windowFor("five_hour")
    readonly property var inner: root.windowFor("seven_day")
    readonly property var headline: root.headlineWindow

    Layout.minimumWidth: vertical ? -1 : layout.implicitWidth
    Layout.minimumHeight: vertical ? layout.implicitHeight : -1
    Layout.preferredWidth: Layout.minimumWidth
    Layout.preferredHeight: Layout.minimumHeight

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: function (mouse) {
        if (mouse.button === Qt.MiddleButton) {
            root.refresh();
        } else {
            root.expanded = !root.expanded;
        }
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing

        Item {
            id: gaugeSlot
            Layout.alignment: Qt.AlignVCenter
            readonly property int side: Math.max(Kirigami.Units.iconSizes.small,
                                                 Math.min(compact.thickness,
                                                          Kirigami.Units.iconSizes.enormous))
            Layout.preferredWidth: side
            Layout.preferredHeight: side

            // Two concentric arcs: outer is the 5-hour window, inner the weekly one.
            Canvas {
                id: gauge
                anchors.fill: parent
                antialiasing: true

                readonly property real outerPercent: compact.outer ? compact.outer.percent : 0
                readonly property real innerPercent: compact.inner ? compact.inner.percent : 0
                readonly property color outerColor: compact.outer ? root.severityColor(outerPercent) : Kirigami.Theme.disabledTextColor
                readonly property color innerColor: compact.inner ? root.severityColor(innerPercent) : Kirigami.Theme.disabledTextColor
                readonly property color trackColor: Qt.rgba(Kirigami.Theme.textColor.r,
                                                            Kirigami.Theme.textColor.g,
                                                            Kirigami.Theme.textColor.b, 0.18)

                onOuterPercentChanged: requestPaint()
                onInnerPercentChanged: requestPaint()
                onOuterColorChanged: requestPaint()
                onInnerColorChanged: requestPaint()
                Component.onCompleted: requestPaint()

                function arc(ctx, radius, width, colour, fraction) {
                    var cx = width_2, cy = height_2;
                    ctx.lineWidth = width;
                    ctx.lineCap = "round";
                    ctx.beginPath();
                    ctx.strokeStyle = trackColor;
                    ctx.arc(cx, cy, radius, 0, Math.PI * 2);
                    ctx.stroke();
                    if (fraction <= 0) {
                        return;
                    }
                    ctx.beginPath();
                    ctx.strokeStyle = colour;
                    // Start at 12 o'clock and sweep clockwise.
                    ctx.arc(cx, cy, radius, -Math.PI / 2,
                            -Math.PI / 2 + Math.PI * 2 * Math.min(fraction, 1));
                    ctx.stroke();
                }

                readonly property real width_2: width / 2
                readonly property real height_2: height / 2

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    // Both rings have to survive a 29px-tall panel, so the stroke
                    // stays thin and the two arcs are packed close together.
                    var stroke = Math.max(2, Math.round(width * 0.13));
                    var gap = Math.max(1, Math.round(stroke * 0.4));
                    var outerRadius = width / 2 - stroke / 2 - 1;
                    var innerRadius = outerRadius - stroke - gap;
                    arc(ctx, outerRadius, stroke, outerColor, outerPercent / 100);
                    if (innerRadius > stroke / 2 + 1) {
                        arc(ctx, innerRadius, stroke, innerColor, innerPercent / 100);
                    }
                }
            }

            // Replaces the gauge when there is nothing to show yet.
            Kirigami.Icon {
                anchors.fill: parent
                source: "dialog-warning"
                visible: !root.ok && root.windows.length === 0
                active: compact.containsMouse
            }
        }

        PlasmaComponents.Label {
            visible: compact.showLabel && compact.headline !== null
            Layout.alignment: Qt.AlignVCenter
            text: compact.headline ? i18n("%1%", Math.round(compact.headline.percent)) : ""
            color: compact.headline ? root.severityColor(compact.headline.percent) : Kirigami.Theme.textColor
            font.pointSize: root.smallPointSize
            font.features: { "tnum": 1 }
        }
    }
}
