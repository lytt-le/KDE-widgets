import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // The conversation, as {role, text} entries. Mirrors what the helper keeps
    // on disk so the popup looks the same after a Plasma restart.
    property var turns: []
    property bool busy: false
    property string partial: ""      // streamed text for the answer in flight
    property string pendingQuestion: ""
    property string errorText: ""
    property string backend: ""
    property string streamFile: ""

    // Kirigami's smallFont is not dependably smaller than defaultFont -- with no
    // smallestReadableFont configured it comes out larger -- so derive the
    // de-emphasised size from defaultFont instead.
    readonly property real smallPointSize: Kirigami.Theme.defaultFont.pointSize > 0
        ? Math.max(6, Kirigami.Theme.defaultFont.pointSize - 1)
        : 8

    readonly property string scriptPath: Qt.resolvedUrl("../code/ask.py").toString().replace("file://", "")

    // How many turns the user has actually looked at, for the unread dot.
    property int seenTurns: 0

    // "claude-haiku-4-5-20251001" reads as "Haiku 4.5" in the popup.
    readonly property string shortModelName: {
        var id = Plasmoid.configuration.model;
        var m = id.match(/(fable|opus|sonnet|haiku)-(\d+)(?:-(\d+))?/i);
        if (!m) {
            return id;
        }
        var name = m[1].charAt(0).toUpperCase() + m[1].slice(1);
        return name + " " + m[2] + (m[3] ? "." + m[3] : "");
    }

    // The stored conversation plus whatever is currently in flight, so the
    // question appears instantly and the answer fills in as it streams.
    readonly property var displayTurns: {
        var list = turns.slice();
        if (busy) {
            list.push({ role: "user", text: pendingQuestion });
            list.push({ role: "assistant", text: partial === "" ? "\u2026" : partial });
        }
        return list;
    }

    // Prefix that carries the user's settings into the helper as environment.
    function envPrefix() {
        var parts = ["QUICKASK_MODEL=" + shellQuote(Plasmoid.configuration.model),
                     "QUICKASK_MAX_TOKENS=" + parseInt(Plasmoid.configuration.maxTokens)];
        if (Plasmoid.configuration.systemPrompt !== "") {
            parts.push("QUICKASK_SYSTEM=" + shellQuote(Plasmoid.configuration.systemPrompt));
        }
        return parts.join(" ") + " ";
    }

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'";
    }

    // Percent-encoding leaves only characters that are inert to the shell, so a
    // question containing quotes, backticks or $( ) cannot escape its argument.
    function encodePrompt(s) {
        return encodeURIComponent(s).replace(/'/g, "%27");
    }

    function ask(question) {
        if (busy || question.trim() === "") {
            return;
        }
        errorText = "";
        partial = "";
        pendingQuestion = question;
        busy = true;
        var cmd = envPrefix() + "python3 " + shellQuote(scriptPath);
        if (!Plasmoid.configuration.keepHistory) {
            // Discard the reset's own JSON, or it would be concatenated with the
            // answer's and neither would parse.
            cmd = "python3 " + shellQuote(scriptPath) + " --reset > /dev/null && " + cmd;
        }
        runner.connectSource(cmd + " --ask '" + encodePrompt(question) + "'");
    }

    function newConversation() {
        if (busy) {
            return;
        }
        turns = [];
        seenTurns = 0;
        partial = "";
        errorText = "";
        runner.connectSource("python3 " + shellQuote(scriptPath) + " --reset");
    }

    function loadHistory() {
        runner.connectSource("python3 " + shellQuote(scriptPath) + " --history");
    }

    function applyResult(parsed) {
        if (parsed.history !== undefined) {
            var list = [];
            for (var i = 0; i < parsed.history.length; ++i) {
                list.push({ role: parsed.history[i].role, text: parsed.history[i].content });
            }
            turns = list;
        }
        if (parsed.backend) {
            backend = parsed.backend;
        }
        if (parsed.streamFile) {
            streamFile = parsed.streamFile;
        }
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []

        onNewData: function (source, data) {
            disconnectSource(source);
            var stdout = (data["stdout"] || "").trim();
            var wasAsk = source.indexOf("--ask") !== -1;
            if (wasAsk) {
                root.busy = false;
                root.partial = "";
                root.pendingQuestion = "";
            }
            if (stdout === "") {
                root.errorText = (data["stderr"] || i18n("The helper produced no output")).trim();
                return;
            }
            var parsed;
            try {
                parsed = JSON.parse(stdout);
            } catch (e) {
                root.errorText = stdout.substring(0, 300);
                return;
            }
            if (parsed.ok) {
                root.errorText = "";
                root.applyResult(parsed);
                if (root.expanded) {
                    root.seenTurns = root.turns.length;
                }
            } else {
                root.errorText = parsed.error || i18n("Something went wrong");
                if (parsed.hint) {
                    root.errorText += " (" + parsed.hint + ")";
                }
            }
        }
    }

    // While an answer is streaming the helper republishes it to a file; polling
    // that is far cheaper than spawning a process per frame.
    Timer {
        interval: 120
        running: root.busy && root.streamFile !== ""
        repeat: true
        onTriggered: {
            var xhr = new XMLHttpRequest();
            xhr.onreadystatechange = function () {
                if (xhr.readyState === XMLHttpRequest.DONE && xhr.responseText !== undefined) {
                    root.partial = xhr.responseText;
                }
            };
            try {
                xhr.open("GET", "file://" + root.streamFile);
                xhr.send();
            } catch (e) {
                // The file may not exist yet on the first poll; ignore.
            }
        }
    }


    Component.onCompleted: {
        loadHistory();
        // Seed a shortcut on first run only, so a user's own binding survives.
        if (!Plasmoid.configuration.shortcutSeeded) {
            Plasmoid.configuration.shortcutSeeded = true;
            if (String(Plasmoid.globalShortcut) === "") {
                Plasmoid.globalShortcut = "Meta+Shift+K";
            }
        }
    }

    onExpandedChanged: {
        if (!expanded && Plasmoid.configuration.clearOnClose && !busy) {
            newConversation();
        }
    }

    toolTipMainText: i18n("Quick Ask")
    toolTipSubText: busy ? i18n("Waiting for an answer…")
                         : i18n("Ask Claude a question without leaving the desktop")

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? fullRepresentation
        : compactRepresentation

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}
}
