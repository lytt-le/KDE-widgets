import QtQuick
import QtQuick.Effects
import QtQuick.Window
import org.kde.plasma.plasma5support as P5Support

// Liquid glass panel background. Sits on top of the panel's own translucent
// FrameSvgItem, using it only as the shape (so the glass follows the theme's
// corners), and draws the wallpaper refracted through it.
Item {
    id: glass

    // The FrameSvgItem currently providing the panel shape.
    property Item shapeItem
    // Where this item's top-left sits on the screen, in logical pixels.
    property point screenOrigin
    property size screenSize
    // Plasma screen number, so the right desktop's wallpaper is used.
    property int screenIndex: -1

    property string wallpaperUrl: ""
    // Set instead of wallpaperUrl when the desktop uses a plain colour.
    property color wallpaperColor: "transparent"
    // The shape fills this item edge to edge, so it is captured with a
    // transparent border; otherwise the blur has nothing to fall off into
    // along the straight edges and the rim comes out flat.
    readonly property int pad: 16
    readonly property real dpr: Screen.devicePixelRatio
    readonly property string scriptPath: Qt.resolvedUrl("wallpaper.py").toString().replace("file://", "")

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: function (source, data) {
            disconnectSource(source);
            try {
                var wp = JSON.parse((data["stdout"] || "").trim());
                glass.wallpaperUrl = wp.image || "";
                glass.wallpaperColor = wp.color || "transparent";
            } catch (e) {
                glass.wallpaperUrl = "";
                glass.wallpaperColor = "transparent";
            }
        }
    }

    // Picks up wallpaper changes without a restart.
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: runner.connectSource("python3 '" + glass.scriptPath + "'"
                                         + (glass.screenIndex >= 0 ? " screen:" + glass.screenIndex : ""))
    }

    Item {
        id: canvas
        anchors.fill: parent
        anchors.margins: -glass.pad

        ShaderEffectSource {
            id: sharpSrc
            sourceItem: glass.shapeItem
            sourceRect: Qt.rect(-glass.pad, -glass.pad, canvas.width, canvas.height)
            hideSource: true
            live: true
            visible: false
            width: canvas.width
            height: canvas.height
            textureSize: Qt.size(canvas.width * glass.dpr, canvas.height * glass.dpr)
        }

        MultiEffect {
            id: blurPass
            source: sharpSrc
            width: canvas.width
            height: canvas.height
            visible: false
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1.0
            blurMax: 16
        }

        ShaderEffectSource {
            id: blurSrc
            sourceItem: blurPass
            // Half-float keeps the gentle slopes of the blur from being cut
            // into 8-bit steps, which showed up as blocky shading.
            format: ShaderEffectSource.RGBA16F
            hideSource: true
            live: true
            visible: false
            width: canvas.width
            height: canvas.height
            textureSize: Qt.size(canvas.width * glass.dpr, canvas.height * glass.dpr)
        }

        Image {
            id: bgImage
            source: glass.wallpaperUrl
            visible: false
            mipmap: true
            asynchronous: true
            // No point holding more wallpaper than the screen can show.
            sourceSize.width: Math.round(glass.screenSize.width * glass.dpr)
        }

        ShaderEffect {
            anchors.fill: parent
            property variant maskSharp: sharpSrc
            property variant maskBlur: blurSrc
            property variant bgTex: bgImage
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d itemOrigin: Qt.vector2d(glass.screenOrigin.x - glass.pad, glass.screenOrigin.y - glass.pad)
            property vector2d screenSize: Qt.vector2d(Math.max(1, glass.screenSize.width), Math.max(1, glass.screenSize.height))
            // implicitWidth/Height, not sourceSize: with only a width requested,
            // sourceSize.height stays 0 and the aspect maths collapses.
            property vector2d bgSize: Qt.vector2d(Math.max(1, bgImage.implicitWidth), Math.max(1, bgImage.implicitHeight))
            property real refraction: 140.0
            property real bevel: 34.0
            property real edgeDarken: 0.74
            property real specStrength: 0.55
            property real rimStrength: 0.8
            property real frost: 1.0
            property real darken: 0.0
            property real tintAmount: 0.3
            property real hasBg: bgImage.status === Image.Ready ? 1.0 : 0.0
            property color bgColor: glass.wallpaperColor
            fragmentShader: Qt.resolvedUrl("panelglass.frag.qsb")
        }
    }
}
