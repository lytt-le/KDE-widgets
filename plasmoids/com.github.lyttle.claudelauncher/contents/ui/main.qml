import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property string iconPath: Qt.resolvedUrl("../icons/icon.svg").toString()

    toolTipMainText: i18n("Claude")
    toolTipSubText: i18n("Open a kitty terminal running the Claude CLI")

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: function (source) {
            disconnectSource(source);
        }
    }

    function launch() {
        runner.connectSource("setsid kitty -e claude >/dev/null 2>&1 &");
    }

    preferredRepresentation: compactRepresentation

    compactRepresentation: CompactRepresentation {}
}
