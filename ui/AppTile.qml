import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../config"
import "../services"

// A window drawn as what it is rather than what it shows: a plain block at
// its place and size, the app's icon in the middle. With `appearance.windows`
// on, a `toplevel` given and `capture` holding, what the window shows comes
// in over the block once its first frame is there, and the icon moves to a
// label in the corner. The block stays under it: it is what shows until the
// frame arrives, if it never does, and through a translucent window.
// Captures hold two buffers of the window's full size in GPU memory, so the
// callers capture only while they are shown. `hair` is the line width in
// this item's own pixels (the deck draws at full size and scales down).
Rectangle {
    id: root

    property string appClass
    property bool active: false
    property real hair: 1
    property real iconMax: 128
    property var toplevel: null    // a Quickshell.Wayland Toplevel
    property string previewImage: ""
    property bool capture: false
    // shrunk a long way (the overview), the capture is softened by a pixel of
    // blur: it is sampled linearly with no mipmaps, so detail would alias
    property bool soften: false
    readonly property var entry: DesktopEntries.heuristicLookup(appClass)
    readonly property string icon: {
        const raw = String(entry?.icon ?? appClass ?? "");
        if (raw) {
            const p = Quickshell.iconPath(raw, true);
            if (p)
                return p;
            if (raw.startsWith("chrome-") || String(appClass || "").startsWith("chrome-")) {
                const c = Quickshell.iconPath("google-chrome", true) || Quickshell.iconPath("web-browser", true);
                if (c)
                    return c;
            }
        }
        return Quickshell.iconPath("application-x-executable", true) || "";
    }
    readonly property bool viewShows: view.captureSource !== null && view.hasContent
    readonly property bool shows: viewShows || (thumbImg.visible && thumbImg.status === Image.Ready)

    color: active ? Tokens.surface : Tokens.surface2
    border.width: (active ? 2 : 1) * hair
    border.color: active ? Tokens.fg : Tokens.line3

    Item {
        anchors.fill: parent
        anchors.margins: root.border.width
        opacity: root.shows ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.ms(160)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.ease
            }
        }

        ScreencopyView {
            id: view

            anchors.fill: parent
            captureSource: Config.appearance.windows && root.capture && Compositor.isHyprland ? root.toplevel : null
            live: true
            paintCursor: false
        }
        Image {
            id: thumbImg

            anchors.fill: parent
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            asynchronous: true
            cache: true
            source: Config.appearance.windows && !root.viewShows ? root.previewImage : ""
            opacity: source.toString() !== "" && status === Image.Ready ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Tokens.ms(180)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.ease
                }
            }
        }
        MultiEffect {
            visible: root.soften && root.viewShows
            anchors.fill: view
            source: view
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 1
            blur: 1
        }
    }

    IconImage {
        anchors.centerIn: parent
        implicitSize: Math.round(Math.max(8, Math.min(Math.min(root.width, root.height) * 0.24, root.iconMax)))
        source: root.icon
        asynchronous: true
        opacity: root.shows ? 0 : 1
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.ms(160)
            }
        }
    }

    // with the picture in, the icon is a label in the corner: icon and name
    // on ink, the name dropped when the tile is too narrow for it
    Rectangle {
        id: badge

        readonly property real u: root.hair
        readonly property bool named: root.width > 140 * u

        visible: root.shows && root.width > 40 * u && root.height > 30 * u
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: root.border.width + 6 * u
        width: tag.implicitWidth + 10 * u
        height: 18 * u
        color: Tokens.inv

        Row {
            id: tag

            x: 4 * badge.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5 * badge.u

            IconImage {
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: Math.round(12 * badge.u)
                source: root.icon
                asynchronous: true
            }
            Lbl {
                visible: badge.named
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, root.width - 2 * root.border.width - 50 * badge.u)
                text: root.entry?.name || root.appClass
                color: Tokens.invFg
                size: 9 * badge.u
                elide: Text.ElideRight
            }
        }
    }

    Rectangle {
        visible: root.active
        width: 8 * root.hair
        height: width
        color: Tokens.accent
    }
}
