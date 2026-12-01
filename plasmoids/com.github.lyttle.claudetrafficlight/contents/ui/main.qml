import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    property var sessions: []
    property string aggregate: "none"
    property bool ok: false
    property string errorText: ""
    property double fetchedAt: 0
    property bool loading: false

    readonly property string scriptPath: Qt.resolvedUrl("../code/session_status.py").toString().replace("file://", "")

    // Fixed Breeze severity colours rather than Kirigami.Theme roles -- a
    // colour scheme is free to redefine positive/neutral/negative, and a
    // traffic light that turns a soothing colour on "needs input" defeats
    // the point.
    readonly property color redColor: "#da4453"
    readonly property color yellowColor: "#f6c944"
    readonly property color greenColor: "#27ae60"
    readonly property color greyColor: Kirigami.Theme.disabledTextColor

    readonly property real smallPointSize: Kirigami.Theme.defaultFont.pointSize > 0
        ? Math.max(6, Kirigami.Theme.defaultFont.pointSize - 1)
        : 8

    function colorFor(name) {
        switch (name) {
        case "red": return redColor;
        case "yellow": return yellowColor;
        case "green": return greenColor;
        default: return greyColor;
        }
    }

    readonly property color aggregateColor: colorFor(aggregate)

    function stateLabel(name) {
        switch (name) {
        case "red": return i18n("Needs input");
        case "yellow": return i18n("Working");
        case "green": return i18n("Complete");
        default: return i18n("Unknown");
        }
    }

    function sourceLabel(source) {
        switch (source) {
        case "claude": return i18n("Claude");
        case "opencode": return i18n("OpenCode");
        default: return "";
        }
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []

        onNewData: function (source, data) {
            disconnectSource(source);
            root.loading = false;
            var stdout = (data["stdout"] || "").trim();
            if (stdout === "") {
                root.ok = false;
                root.errorText = i18n("No response");
                return;
            }
            var parsed;
            try {
                parsed = JSON.parse(stdout);
            } catch (e) {
                root.ok = false;
                root.errorText = i18n("Unreadable response");
                return;
            }
            root.ok = parsed.ok === true;
            root.errorText = parsed.error || "";
            root.sessions = parsed.sessions || [];
            root.aggregate = parsed.aggregate || "none";
            if (parsed.fetchedAt) {
                root.fetchedAt = parsed.fetchedAt * 1000;
            }
        }
    }

    Timer {
        id: pollTimer
        interval: Math.max(2, Plasmoid.configuration.refreshInterval) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    function refresh() {
        if (loading) {
            return;
        }
        loading = true;
        var args = " --claude=" + (Plasmoid.configuration.showClaude ? 1 : 0)
                 + " --opencode=" + (Plasmoid.configuration.showOpenCode ? 1 : 0)
                 + " --opencode-window=" + Plasmoid.configuration.opencodeWindow;
        runner.connectSource("python3 '" + scriptPath + "'" + args);
    }

    Plasmoid.status: aggregate === "none" ? PlasmaCore.Types.PassiveStatus : PlasmaCore.Types.ActiveStatus

    toolTipMainText: i18n("Agent Sessions")
    toolTipSubText: {
        if (!ok && errorText !== "") {
            return errorText;
        }
        if (sessions.length === 0) {
            return i18n("No active sessions");
        }
        var lines = [];
        for (var i = 0; i < sessions.length; ++i) {
            var tag = sourceLabel(sessions[i].source);
            lines.push("● " + (tag !== "" ? "[" + tag + "] " : "") + sessions[i].name
                       + " — " + stateLabel(sessions[i].color));
        }
        return lines.join("\n");
    }

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? fullRepresentation
        : compactRepresentation

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}
}
