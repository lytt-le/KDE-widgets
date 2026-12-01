import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Latest reading from fetch_stats.py.
    property bool ok: false
    property bool loading: false
    property string errorText: ""
    property double fetchedAt: 0
    property var overview: ({})
    property var cost: ({})
    property var models: []
    property var tools: []

    property double now: Date.now()

    // Kirigami's smallFont is not dependably smaller than defaultFont, so derive
    // the de-emphasised size from defaultFont instead.
    readonly property real smallPointSize: Kirigami.Theme.defaultFont.pointSize > 0
        ? Math.max(6, Kirigami.Theme.defaultFont.pointSize - 1)
        : 8

    readonly property string scriptPath: Qt.resolvedUrl("../code/fetch_stats.py").toString().replace("file://", "")

    readonly property string costText: {
        if (!ok) {
            return loading ? "\u2026" : "\u2014";
        }
        return formatCost(cost.total, 2);
    }

    function formatCost(value, digits) {
        var n = Number(value);
        if (isNaN(n)) {
            n = 0;
        }
        return "$" + n.toFixed(digits === undefined ? 2 : digits);
    }

    function formatTokens(value) {
        var n = Number(value) || 0;
        if (n >= 1e9) {
            return (n / 1e9).toFixed(1) + "B";
        }
        if (n >= 1e6) {
            return (n / 1e6).toFixed(1) + "M";
        }
        if (n >= 1e3) {
            return (n / 1e3).toFixed(1) + "K";
        }
        return String(n);
    }

    function formatAge(seconds) {
        if (seconds < 90) {
            return i18n("just now");
        }
        if (seconds < 5400) {
            return i18n("%1 min ago", Math.round(seconds / 60));
        }
        return i18n("%1 h ago", Math.round(seconds / 3600));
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
                root.errorText = (data["stderr"] || "").trim() || i18n("No response from helper");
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
            if (parsed.overview !== undefined) {
                root.overview = parsed.overview;
            }
            if (parsed.cost !== undefined) {
                root.cost = parsed.cost;
            }
            if (parsed.models !== undefined) {
                root.models = parsed.models;
            }
            if (parsed.tools !== undefined) {
                root.tools = parsed.tools;
            }
            if (parsed.updatedAt) {
                root.fetchedAt = parsed.updatedAt * 1000;
            }
        }
    }

    Timer {
        interval: Math.max(30, Plasmoid.configuration.refreshInterval) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        interval: 1000
        running: root.expanded
        repeat: true
        onTriggered: root.now = Date.now()
    }

    function refresh() {
        if (loading) {
            return;
        }
        loading = true;
        var days = Plasmoid.configuration.days;
        var arg = days > 0 ? " --days=" + days : "";
        runner.connectSource("python3 '" + scriptPath + "'" + arg);
    }

    toolTipMainText: i18n("OpenCode Cost")
    toolTipSubText: {
        if (!ok) {
            return errorText !== "" ? errorText : i18n("Loading\u2026");
        }
        return i18n("Total %1  ·  %2 sessions  ·  %3 messages",
                    formatCost(cost.total, 2),
                    overview.sessions,
                    overview.messages);
    }

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? fullRepresentation
        : compactRepresentation

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}
}
