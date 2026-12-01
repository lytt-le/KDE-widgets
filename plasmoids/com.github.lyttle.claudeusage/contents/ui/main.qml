import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Latest reading. `windows` holds one entry per limit window, in the order
    // the helper reported them (5-hour first, then weekly).
    property var windows: []
    property bool ok: false
    property bool stale: false
    property string errorText: ""
    property string errorHint: ""
    property string plan: ""
    property double fetchedAt: 0
    property bool loading: false

    // Kirigami's smallFont is not dependably smaller than defaultFont -- with no
    // smallestReadableFont configured it comes out larger -- so derive the
    // de-emphasised size from defaultFont instead.
    readonly property real smallPointSize: Kirigami.Theme.defaultFont.pointSize > 0
        ? Math.max(6, Kirigami.Theme.defaultFont.pointSize - 1)
        : 8

    // Ticks once a second so "resets in 42m" counts down without a refetch.
    property double now: Date.now()

    readonly property string scriptPath: Qt.resolvedUrl("../code/fetch_usage.py").toString().replace("file://", "")

    readonly property var primaryWindow: windowFor(Plasmoid.configuration.labelSource)
    readonly property var headlineWindow: primaryWindow ? primaryWindow : (windows.length > 0 ? windows[0] : null)

    function windowFor(key) {
        for (var i = 0; i < windows.length; ++i) {
            if (windows[i].key === key) {
                return windows[i];
            }
        }
        return null;
    }

    // Fixed Breeze severity colours rather than Kirigami.Theme roles. Colour
    // schemes are free to redefine positive/neutral/negative to anything --
    // several popular ones do -- and a gauge that turns a soothing colour at 95%
    // is worse than no gauge. Accent colours are out for the same reason: a red
    // accent would make a healthy window look alarming.
    readonly property color okColor: "#27ae60"
    readonly property color warnColor: "#f67400"
    readonly property color criticalColor: "#da4453"

    function severityColor(percent) {
        if (percent >= Plasmoid.configuration.criticalThreshold) {
            return criticalColor;
        }
        if (percent >= Plasmoid.configuration.warnThreshold) {
            return warnColor;
        }
        return okColor;
    }

    // "Today 21:50", "Tomorrow 04:00", or "Tue 04:00" for anything further out.
    function formatReset(iso) {
        if (!iso) {
            return i18n("unknown");
        }
        var when = new Date(iso);
        if (isNaN(when.getTime())) {
            return i18n("unknown");
        }
        var time = Qt.formatTime(when, Qt.locale().timeFormat(Locale.ShortFormat));
        var today = new Date();
        today.setHours(0, 0, 0, 0);
        var days = Math.round((new Date(when.getFullYear(), when.getMonth(), when.getDate()) - today) / 86400000);
        if (days === 0) {
            return i18n("today at %1", time);
        }
        if (days === 1) {
            return i18n("tomorrow at %1", time);
        }
        if (days > 1 && days < 7) {
            return i18n("%1 at %2", Qt.formatDate(when, "dddd"), time);
        }
        return i18n("%1 at %2", Qt.formatDate(when, Qt.locale().dateFormat(Locale.ShortFormat)), time);
    }

    // Compact remaining-time string, e.g. "1h 2m" or "3d 4h".
    function formatCountdown(iso) {
        if (!iso) {
            return "";
        }
        var when = new Date(iso).getTime();
        if (isNaN(when)) {
            return "";
        }
        var seconds = Math.floor((when - root.now) / 1000);
        if (seconds <= 0) {
            return i18n("any moment now");
        }
        var days = Math.floor(seconds / 86400);
        var hours = Math.floor((seconds % 86400) / 3600);
        var minutes = Math.floor((seconds % 3600) / 60);
        if (days > 0) {
            return i18n("%1d %2h", days, hours);
        }
        if (hours > 0) {
            return i18n("%1h %2m", hours, minutes);
        }
        return i18n("%1m", minutes);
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
                root.errorText = i18n("No response");
                root.errorHint = (data["stderr"] || "").trim();
                return;
            }
            var parsed;
            try {
                parsed = JSON.parse(stdout);
            } catch (e) {
                root.ok = false;
                root.errorText = i18n("Unreadable response");
                root.errorHint = stdout.substring(0, 200);
                return;
            }
            root.ok = parsed.ok === true;
            root.stale = parsed.stale === true;
            root.errorText = parsed.error || "";
            root.errorHint = parsed.hint || "";
            root.plan = parsed.plan || root.plan;
            if (parsed.windows !== undefined) {
                root.windows = parsed.windows;
            }
            if (parsed.fetchedAt) {
                root.fetchedAt = parsed.fetchedAt * 1000;
            }
        }
    }

    Timer {
        id: pollTimer
        interval: Math.max(60, Plasmoid.configuration.refreshInterval) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        interval: 1000
        running: root.expanded || Plasmoid.formFactor !== PlasmaCore.Types.Planar
        repeat: true
        onTriggered: root.now = Date.now()
    }

    function refresh() {
        if (loading) {
            return;
        }
        loading = true;
        runner.connectSource("python3 '" + scriptPath + "'");
    }

    Plasmoid.status: {
        if (!ok || !headlineWindow) {
            return PlasmaCore.Types.PassiveStatus;
        }
        return headlineWindow.percent >= Plasmoid.configuration.criticalThreshold
            ? PlasmaCore.Types.ActiveStatus
            : PlasmaCore.Types.PassiveStatus;
    }

    toolTipMainText: i18n("Claude Usage")
    toolTipSubText: {
        if (root.errorText !== "" && !root.ok) {
            return root.errorText;
        }
        var lines = [];
        for (var i = 0; i < windows.length; ++i) {
            lines.push(i18n("%1: %2%  ·  resets %3",
                            windows[i].label,
                            Math.round(windows[i].percent),
                            formatCountdown(windows[i].resetsAt)));
        }
        return lines.join("\n");
    }

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? fullRepresentation
        : compactRepresentation

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}
}
