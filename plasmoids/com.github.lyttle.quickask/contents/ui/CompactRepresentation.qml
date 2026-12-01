import QtQuick
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    hoverEnabled: true
    onClicked: root.expanded = !root.expanded

    Kirigami.Icon {
        anchors.fill: parent
        source: "help-hint"
        active: compact.containsMouse
        // Dim the icon while an answer is in flight; the spinner lives in the popup.
        opacity: root.busy ? 0.45 : 1
        Behavior on opacity {
            NumberAnimation { duration: Kirigami.Units.shortDuration }
        }
    }

    Rectangle {
        // Small unread-style dot when an answer arrived while the popup was shut.
        visible: !root.expanded && !root.busy && root.turns.length > 0
                 && root.turns[root.turns.length - 1].role === "assistant"
                 && root.seenTurns < root.turns.length
        width: Math.round(parent.width * 0.28)
        height: width
        radius: width / 2
        color: Kirigami.Theme.highlightColor
        anchors.right: parent.right
        anchors.bottom: parent.bottom
    }
}
