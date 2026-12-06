import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    property string timeText: "10:30"
    property string wallpaperUrl: ""
    // Set instead of wallpaperUrl when the desktop uses a plain colour.
    property color wallpaperColor: "transparent"

    readonly property string scriptPath: Qt.resolvedUrl("../code/wallpaper.py").toString().replace("file://", "")
    readonly property string containmentId: Plasmoid.containment && Plasmoid.containment.id !== undefined
        ? String(Plasmoid.containment.id) : ""

    // 12-hour numeral with no AM/PM, so 22:30 shows as "10:30".
    function updateTime() {
        var d = new Date();
        var h = d.getHours() % 12;
        if (h === 0) {
            h = 12;
        }
        var m = d.getMinutes();
        timeText = h + ":" + (m < 10 ? "0" + m : m);
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateTime()
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: function (source, data) {
            disconnectSource(source);
            try {
                var wp = JSON.parse((data["stdout"] || "").trim());
                root.wallpaperUrl = wp.image || "";
                root.wallpaperColor = wp.color || "transparent";
            } catch (e) {
                root.wallpaperUrl = "";
                root.wallpaperColor = "transparent";
            }
        }
    }

    // Picks up wallpaper changes without a restart.
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: runner.connectSource("python3 '" + root.scriptPath + "' " + root.containmentId)
    }

    // No MouseArea anywhere: clicks are never handled, so the clock behaves
    // like part of the wallpaper.
    fullRepresentation: Item {
        id: scene
        Layout.minimumWidth: 260
        Layout.minimumHeight: 115
        Layout.preferredWidth: 520
        Layout.preferredHeight: 230

        readonly property real dpr: Screen.devicePixelRatio

        // The shader samples the wallpaper file directly, so it needs to know
        // where on screen this item sits.
        property point origin: Qt.point(0, 0)
        function updateOrigin() {
            var p = scene.mapToGlobal(0, 0);
            origin = Qt.point(p.x - Screen.virtualX, p.y - Screen.virtualY);
        }
        Timer {
            interval: 1000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: scene.updateOrigin()
        }
        onWidthChanged: updateOrigin()
        onHeightChanged: updateOrigin()

        Item {
            id: glyphLayer
            width: scene.width
            height: scene.height
            readonly property real maxPixelSize: Math.min(scene.width * 0.33, scene.height * 0.78)

            // Measured against the widest time rather than the current one, so
            // a wide font shrinks to fit once instead of resizing as the
            // minutes tick over.
            TextMetrics {
                id: widest
                text: "12:00"
                font.family: Plasmoid.configuration.fontFamily
                font.weight: Plasmoid.configuration.fontWeight
                font.pixelSize: glyphLayer.maxPixelSize
            }

            Text {
                anchors.centerIn: parent
                text: root.timeText
                color: "white"
                font.family: Plasmoid.configuration.fontFamily
                font.weight: Plasmoid.configuration.fontWeight
                font.pixelSize: Math.max(8, Math.min(glyphLayer.maxPixelSize,
                    glyphLayer.maxPixelSize * scene.width * 0.92 / Math.max(1, widest.advanceWidth)))
            }
        }

        ShaderEffectSource {
            id: sharpSrc
            sourceItem: glyphLayer
            hideSource: true
            live: true
            visible: false
            width: scene.width
            height: scene.height
            textureSize: Qt.size(scene.width * scene.dpr, scene.height * scene.dpr)
        }

        // Blurred copy of the glyphs: the shader reads it as the glass height field.
        MultiEffect {
            id: blurPass
            source: sharpSrc
            width: scene.width
            height: scene.height
            visible: false
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 0.8
            blurMax: 16
        }

        ShaderEffectSource {
            id: blurSrc
            sourceItem: blurPass
            hideSource: true
            live: true
            visible: false
            width: scene.width
            height: scene.height
            textureSize: Qt.size(scene.width * scene.dpr, scene.height * scene.dpr)
            // Half-float keeps the gentle slopes of the blur from being cut into
            // 8-bit steps, which showed up as banding in the shading.
            format: ShaderEffectSource.RGBA16F
        }

        Image {
            id: bgImage
            source: root.wallpaperUrl
            visible: false
        }

        // Soft shadow. The glass is opaque inside the strokes, so only the part
        // spilling past the outline shows.
        MultiEffect {
            source: sharpSrc
            width: scene.width
            height: scene.height
            y: Math.max(2, scene.height * 0.025)
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 0.5
            blurMax: 24
            colorization: 1.0
            colorizationColor: "#000000"
            opacity: 0.30
        }

        ShaderEffect {
            anchors.fill: parent
            property variant maskSharp: sharpSrc
            property variant maskBlur: blurSrc
            property variant bgTex: bgImage
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d itemOrigin: Qt.vector2d(scene.origin.x, scene.origin.y)
            property vector2d screenSize: Qt.vector2d(Screen.width, Screen.height)
            property vector2d bgSize: Qt.vector2d(Math.max(1, bgImage.sourceSize.width), Math.max(1, bgImage.sourceSize.height))
            property real refraction: 320.0
            property real bevel: 26.0
            property real edgeDarken: 0.74
            property real specStrength: 1.2
            property real tintAmount: 0.3
            property real rimStrength: 0.35
            property real hasBg: bgImage.status === Image.Ready ? 1.0 : 0.0
            property color bgColor: root.wallpaperColor
            property real glassRim: Plasmoid.configuration.glassRim ? 1.0 : 0.0
            fragmentShader: Qt.resolvedUrl("../shaders/glass.frag.qsb")
        }
    }
}
