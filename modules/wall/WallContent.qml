import QtQuick
import Quickshell
import "../../config"
import "../../services"
import "../../ui"

// Wallpaper surface in I-Shell's lab design language.
// Supports either the drawn blueprint canvas or a custom image wallpaper.
Item {
    id: root

    clip: true

    required property ShellScreen screen
    property bool showWidgets: true
    readonly property var monitor: Compositor.monitorFor(root.screen)
    readonly property var ipc: monitor ?? ({})
    readonly property string wsName: onScreen.name
    readonly property string glyph: (Sys.host ? Sys.host.charAt(0).toUpperCase() : "X")
    readonly property int screenNo: Quickshell.screens.indexOf(root.screen) + 1
    readonly property real railX: 400
    readonly property real ruleY: height - 240
    property bool lyrics: true
    readonly property real bandEnd: deskClock.visible ? deskClock.x - 96 : width - 64
    readonly property bool bare: !Compositor.workspaceHasWindows(monitor, monitor?.activeWorkspace)
    readonly property string activePath: Wallpaper.pathFor(root.screen?.name ?? "")
    readonly property bool useImage: Config.appearance.wallpaperMode === "image" && activePath !== ""

    function p2(n: int): string {
        return String(n).padStart(2, "0");
    }

    function dateLine(d: date): string {
        const days = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        const months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        return `${days[d.getDay()]} · ${d.getFullYear()}.${p2(d.getMonth() + 1)}.${p2(d.getDate())} · ${months[d.getMonth()]}`;
    }

    Component.onCompleted: Compositor.refreshOutputs()

    MonitorWorkspace {
        id: onScreen

        monitor: root.monitor
    }

    Rectangle {
        anchors.fill: parent
        color: Tokens.bg
    }

    Image {
        visible: root.useImage
        anchors.fill: parent
        source: root.useImage ? (root.activePath.startsWith("/") ? "file://" + root.activePath : root.activePath) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize: Qt.size(
            Math.max(1, Math.round(width * (root.screen?.devicePixelRatio ?? 1))),
            Math.max(1, Math.round(height * (root.screen?.devicePixelRatio ?? 1)))
        )
    }

    Rectangle {
        visible: root.useImage
        anchors.fill: parent
        color: Tokens.alpha(Tokens.bg, 0.35)
    }

    // Crosshair blueprint field
    Item {
        id: field

        readonly property int pitch: 160
        visible: !root.useImage
        x: -pitch
        y: -pitch
        width: root.width + 2 * pitch
        height: root.height + 2 * pitch
        opacity: 0.4

        Repeater {
            model: !root.useImage ? Math.max(0, Math.ceil(field.width / field.pitch)) * Math.max(0, Math.ceil(field.height / field.pitch)) : 0

            Item {
                required property int index
                readonly property int cols: Math.ceil(field.width / field.pitch)

                x: (index % cols) * field.pitch + field.pitch / 2 - 7
                y: Math.floor(index / cols) * field.pitch + field.pitch / 2 - 7
                width: 15
                height: 15

                Rectangle { x: 7; width: 1; height: 15; color: Tokens.line3 }
                Rectangle { y: 7; width: 15; height: 1; color: Tokens.line3 }
            }
        }
    }

    // Large outlined monogram cropped by screen edge
    Text {
        visible: Config.appearance.glyph && !root.useImage
        anchors.right: parent.right
        anchors.rightMargin: -60
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -560
        text: root.glyph
        color: "transparent"
        style: Text.Outline
        styleColor: Tokens.glyph
        font.family: Tokens.display
        font.weight: Tokens.heavy
        font.pixelSize: 1500
        renderType: Text.QtRendering
    }

    // Left blueprint rule + ruler ticks
    Rectangle { visible: !root.useImage; x: root.railX; width: 1; height: parent.height; color: Tokens.line2 }
    Rectangle { visible: !root.useImage; x: root.railX; y: root.ruleY; width: parent.width - root.railX; height: 1; color: Tokens.line2 }
    Rectangle { visible: !root.useImage; x: root.railX - 4; y: root.ruleY - 4; width: 9; height: 9; color: Tokens.accent }

    Repeater {
        model: !root.useImage ? Math.max(0, Math.ceil(root.height / 16)) : 0

        Rectangle {
            required property int index
            readonly property bool major: index % 10 === 0

            x: root.railX + 1
            y: index * 16
            width: major ? 14 : 6
            height: 1
            color: major ? Tokens.line3 : Tokens.line2

            Lbl {
                visible: parent.major
                x: 20
                y: 4
                text: root.p2(parent.index / 10)
            }
        }
    }

    Column {
        x: 56
        y: 52
        spacing: 0

        Txt {
            text: Sys.host.toUpperCase()
            font.family: Tokens.display
            font.weight: Tokens.bold
            font.pixelSize: 40
            font.letterSpacing: 2
        }
        Lbl {
            topPadding: 10
            text: `${Compositor.compositor.toUpperCase()} · SESSION`
            color: Tokens.fg2
            size: 11
        }
        Row {
            topPadding: 6
            spacing: 10

            Txt {
                text: "DISPLAY"
                font.family: Tokens.display
                font.weight: Tokens.thin
                font.pixelSize: 34
                font.letterSpacing: 1
            }
            Txt {
                text: root.p2(root.screenNo)
                font.family: Tokens.display
                font.weight: Tokens.heavy
                font.pixelSize: 34
            }
        }
    }

    Column {
        anchors.right: parent.right
        anchors.rightMargin: 56
        y: 56
        spacing: 4

        Lbl {
            anchors.right: parent.right
            text: `${root.ipc.name ?? root.screen.name} · ${root.ipc.make ?? ""} ${root.ipc.model ?? ""}`
        }
        Lbl {
            anchors.right: parent.right
            text: `${root.ipc.width ?? 0}×${root.ipc.height ?? 0} @ ${Math.round(root.ipc.refreshRate ?? 0)}HZ · SCALE ×${root.ipc.scale ?? 1}`
        }
        Rectangle {
            anchors.right: parent.right
            width: 48
            height: 3
            color: Tokens.fg
        }
    }

    // Bottom-left clean session status (replaces WM KGrid block)
    Column {
        id: statusStrip

        x: 56
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56
        width: 300
        spacing: 10

        Row {
            spacing: 8

            Rectangle {
                y: 3
                width: 7
                height: 7
                color: Tokens.accent
            }
            Lbl {
                strong: true
                text: "I-SHELL · READY"
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Tokens.line2
        }
        Row {
            spacing: 18

            Lbl {
                text: root.wsName ? `WS ${root.wsName.replace(/^[^:]+:/, "").toUpperCase()}` : "DESKTOP"
            }
            Lbl {
                text: Notifs.dnd ? "DND ON" : Notifs.unread > 0 ? `${root.p2(Notifs.unread)} UNREAD` : "NOTIFY CLEAR"
                color: Notifs.unread > 0 && !Notifs.dnd ? Tokens.accentText : Tokens.mute
            }
            Lbl {
                visible: Weather.ready
                text: `${Weather.tempC}°C · ${Weather.condition.toUpperCase()}`
            }
        }
    }

    // Desktop clock (editorial | stacked | chrono | minimal)
    Item {
        id: deskClock

        readonly property string clockStyle: Config.appearance.clockStyle || "editorial"

        visible: ShellState.desktopClock
        anchors.right: parent.right
        anchors.rightMargin: 64
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56
        width: clockStyle === "editorial" ? editorialCol.implicitWidth
             : clockStyle === "stacked" ? stackedRow.implicitWidth
             : clockStyle === "chrono" ? chronoBox.implicitWidth
             : minimalCol.implicitWidth
        height: clockStyle === "editorial" ? editorialCol.implicitHeight
              : clockStyle === "stacked" ? stackedRow.implicitHeight
              : clockStyle === "chrono" ? chronoBox.implicitHeight
              : minimalCol.implicitHeight

        SystemClock {
            id: clock

            precision: deskClock.clockStyle === "chrono" ? SystemClock.Seconds : SystemClock.Minutes
        }

        // 1. Editorial (default)
        Column {
            id: editorialCol

            visible: deskClock.clockStyle === "editorial"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 14

            Row {
                anchors.right: parent.right

                Roll {
                    value: root.p2(Config.formatHour(clock.hours))
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: 190
                }
                Txt {
                    text: ":"
                    color: Tokens.mute
                    font.family: Tokens.display
                    font.weight: Tokens.thin
                    font.pixelSize: 190
                }
                Roll {
                    value: root.p2(clock.minutes)
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: 190
                }
            }
            Row {
                anchors.right: parent.right
                spacing: 12

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    color: Tokens.accent
                }
                Lbl {
                    strong: true
                    size: 14
                    text: root.dateLine(clock.date)
                }
            }
            Lbl {
                anchors.right: parent.right
                text: `UPTIME ${Sys.uptime} · ${Sys.kernel}`
            }
        }

        // 2. Stacked Slab (vertical HH / MM + accent divider)
        Row {
            id: stackedRow

            visible: deskClock.clockStyle === "stacked"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 22

            Column {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                spacing: 10

                Tag {
                    anchors.right: parent.right
                    text: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][clock.date.getDay()]
                    accent: true
                }
                Lbl {
                    anchors.right: parent.right
                    strong: true
                    size: 13
                    text: `${clock.date.getFullYear()}.${root.p2(clock.date.getMonth() + 1)}.${root.p2(clock.date.getDate())}`
                }
                Lbl {
                    anchors.right: parent.right
                    text: `UP ${Sys.uptime}`
                    color: Tokens.mute
                }
                Rectangle {
                    anchors.right: parent.right
                    width: 36
                    height: 3
                    color: Tokens.accent
                }
            }

            Column {
                spacing: -14

                Roll {
                    value: root.p2(Config.formatHour(clock.hours))
                    family: Tokens.display
                    weight: Tokens.heavy
                    pixelSize: 136
                    color: Tokens.fg
                }
                Roll {
                    value: root.p2(clock.minutes)
                    family: Tokens.display
                    weight: Tokens.thin
                    pixelSize: 136
                    color: Tokens.fg2
                }
            }
        }

        // 3. Chrono Panel (framed lab instrument with seconds)
        Rectangle {
            id: chronoBox

            visible: deskClock.clockStyle === "chrono"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            implicitWidth: chronoCol.implicitWidth + 36
            implicitHeight: chronoCol.implicitHeight + 28
            color: Tokens.alpha(Tokens.surface, 0.84)
            border.width: 1
            border.color: Tokens.line3

            Corners {
                inset: -6
                len: 12
            }

            Column {
                id: chronoCol

                anchors.centerIn: parent
                spacing: 10

                Row {
                    anchors.right: parent.right
                    spacing: 10

                    Lbl {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.dateLine(clock.date)
                        color: Tokens.fg2
                        size: 10
                    }
                    Tag {
                        text: Sys.host.toUpperCase()
                        outline: true
                    }
                }

                Row {
                    anchors.right: parent.right
                    spacing: 4

                    Txt {
                        text: `${root.p2(Config.formatHour(clock.hours))}:${root.p2(clock.minutes)}`
                        color: Tokens.fg
                        font.family: Tokens.mono
                        font.weight: Tokens.bold
                        font.pixelSize: 78
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: secLbl.implicitWidth + 14
                        height: 36
                        color: Tokens.inv

                        Txt {
                            id: secLbl

                            anchors.centerIn: parent
                            text: root.p2(clock.seconds)
                            color: Tokens.accent
                            font.family: Tokens.mono
                            font.weight: Tokens.bold
                            font.pixelSize: 22
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Tokens.line
                }

                Lbl {
                    anchors.right: parent.right
                    text: `UPTIME ${Sys.uptime} · ${Compositor.compositor.toUpperCase()}`
                    color: Tokens.mute
                    size: 9
                }
            }
        }

        // 4. Minimal Rule (compact 96px + single hairline rule)
        Column {
            id: minimalCol

            visible: deskClock.clockStyle === "minimal"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 10

            Txt {
                anchors.right: parent.right
                text: `${root.p2(Config.formatHour(clock.hours))}:${root.p2(clock.minutes)}`
                color: Tokens.fg
                font.family: Tokens.display
                font.weight: Tokens.thin
                font.pixelSize: 96
            }
            Row {
                anchors.right: parent.right
                spacing: 0

                Rectangle {
                    width: 18
                    height: 2
                    color: Tokens.accent
                }
                Rectangle {
                    width: Math.max(180, minimalMeta.implicitWidth + 16)
                    height: 2
                    color: Tokens.line2
                }
            }
            Lbl {
                id: minimalMeta

                anchors.right: parent.right
                text: `${root.dateLine(clock.date)} · ${Sys.host.toUpperCase()}`
                color: Tokens.fg2
                size: 10
            }
        }
    }

    // the synced line, in the band under the rule from the rail to the clock
    DeskLyrics {
        on: root.lyrics
        railX: root.railX
        ruleY: root.ruleY
        end: root.bandEnd
        bare: root.bare
    }

    // Desktop widgets (bottom-left, stacked above statusStrip): Media Player + Audio Visualizer, Weather, System Stats
    Column {
        id: desktopWidgets

        visible: root.showWidgets
        anchors.left: parent.left
        anchors.leftMargin: 56
        anchors.bottom: statusStrip.top
        anchors.bottomMargin: 18
        width: 310
        spacing: 10

        // Desktop Media Player + Audio Visualizer
        Rectangle {
            id: deskMedia

            readonly property bool active: root.showWidgets && Config.desktop.mediaPlayer && Players.active !== null
            readonly property bool specActive: active && Config.desktop.audioVisualizer && Spectrum.hasCava
            property bool _watchingSpec: false

            function syncSpec(): void {
                if (specActive && !_watchingSpec) {
                    _watchingSpec = true;
                    Spectrum.watchers++;
                } else if (!specActive && _watchingSpec) {
                    _watchingSpec = false;
                    Spectrum.watchers--;
                }
            }

            onSpecActiveChanged: syncSpec()
            Component.onCompleted: syncSpec()
            Component.onDestruction: {
                if (_watchingSpec) {
                    _watchingSpec = false;
                    Spectrum.watchers--;
                }
            }

            visible: active
            width: parent.width
            height: mediaCol.implicitHeight + 24
            color: Tokens.alpha(Tokens.surface, 0.82)
            border.width: 1
            border.color: Tokens.line2

            Column {
                id: mediaCol

                x: 12
                y: 12
                width: parent.width - 24
                spacing: 10

                Row {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        width: 44
                        height: 44
                        color: Tokens.surface2
                        border.width: 1
                        border.color: Tokens.line2
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: Players.active?.trackArtUrl ?? ""
                            fillMode: Image.PreserveAspectCrop
                            visible: source.toString() !== ""
                        }

                        Icon {
                            anchors.centerIn: parent
                            text: "music_note"
                            font.pixelSize: 20
                            color: Tokens.mute
                            visible: !(Players.active?.trackArtUrl ?? "")
                        }
                    }

                    Column {
                        width: Math.max(0, parent.width - 44 - mediaControls.width - 20)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Txt {
                            width: parent.width
                            text: Players.active?.trackTitle || "Unknown Track"
                            color: Tokens.fg
                            font.family: Tokens.body
                            font.weight: Font.DemiBold
                            font.pixelSize: 13
                            elide: Text.ElideRight
                        }

                        Lbl {
                            width: parent.width
                            text: Players.active?.trackArtist || "Unknown Artist"
                            color: Tokens.mute
                            size: 10
                            elide: Text.ElideRight
                        }
                    }

                    Row {
                        id: mediaControls

                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Rectangle {
                            width: 22
                            height: 22
                            color: prevMa.containsMouse ? Tokens.surface2 : "transparent"
                            Icon { anchors.centerIn: parent; text: "skip_previous"; font.pixelSize: 15; color: Tokens.fg }
                            MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; onClicked: Players.active?.previous() }
                        }
                        Rectangle {
                            width: 24
                            height: 24
                            color: Tokens.accent
                            Icon { anchors.centerIn: parent; text: Players.active?.isPlaying ? "pause" : "play_arrow"; font.pixelSize: 16; color: Tokens.bg }
                            MouseArea { id: playMa; anchors.fill: parent; onClicked: Players.active?.togglePlaying() }
                        }
                        Rectangle {
                            width: 22
                            height: 22
                            color: nextMa.containsMouse ? Tokens.surface2 : "transparent"
                            Icon { anchors.centerIn: parent; text: "skip_next"; font.pixelSize: 15; color: Tokens.fg }
                            MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; onClicked: Players.active?.next() }
                        }
                    }
                }

                // Live Audio Visualizer bars
                Row {
                    visible: deskMedia.specActive
                    width: parent.width
                    height: 22
                    spacing: 3

                    Repeater {
                        model: Spectrum.values

                        Rectangle {
                            required property real modelData
                            width: Math.max(2, (parent.width - (Spectrum.bars - 1) * 3) / Spectrum.bars)
                            height: Math.max(2, Math.round(modelData * 22))
                            anchors.bottom: parent.bottom
                            color: Tokens.accent
                            opacity: 0.35 + modelData * 0.65
                        }
                    }
                }
            }
        }

        // Desktop Weather Widget
        Rectangle {
            visible: root.showWidgets && Config.desktop.weather && Weather.ready
            width: parent.width
            height: 54
            color: Tokens.alpha(Tokens.surface, 0.82)
            border.width: 1
            border.color: Tokens.line2

            Row {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.icon
                    font.pixelSize: 26
                    color: Tokens.accent
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 96
                    spacing: 2

                    Txt {
                        text: Weather.condition || "Weather"
                        color: Tokens.fg
                        font.family: Tokens.body
                        font.weight: Font.DemiBold
                        font.pixelSize: 13
                        elide: Text.ElideRight
                        width: parent.width
                    }

                    Lbl {
                        text: `${Weather.city ? Weather.city + " · " : ""}FEELS ${Weather.feelsLikeC}°C`
                        color: Tokens.mute
                        size: 9
                    }
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${Weather.tempC}°C`
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.weight: Font.DemiBold
                    font.pixelSize: 18
                }
            }
        }

        // Desktop System Stats Widget
        Rectangle {
            visible: root.showWidgets && Config.desktop.systemStats
            width: parent.width
            height: 48
            color: Tokens.alpha(Tokens.surface, 0.82)
            border.width: 1
            border.color: Tokens.line2

            Row {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 14

                Column {
                    width: (parent.width - 28) / 3
                    spacing: 4
                    Row {
                        width: parent.width
                        Lbl { text: "CPU"; size: 9; color: Tokens.mute }
                        Item { width: Math.max(0, parent.width - 48); height: 1 }
                        Lbl { text: `${Math.round(Resources.cpu * 100)}%`; size: 9; color: Tokens.fg }
                    }
                    Rectangle {
                        width: parent.width; height: 3; color: Tokens.surface2
                        Rectangle { width: parent.width * Math.min(1, Resources.cpu); height: 3; color: Tokens.accent }
                    }
                }

                Column {
                    width: (parent.width - 28) / 3
                    spacing: 4
                    Row {
                        width: parent.width
                        Lbl { text: "RAM"; size: 9; color: Tokens.mute }
                        Item { width: Math.max(0, parent.width - 48); height: 1 }
                        Lbl { text: `${Math.round(Resources.memRatio * 100)}%`; size: 9; color: Tokens.fg }
                    }
                    Rectangle {
                        width: parent.width; height: 3; color: Tokens.surface2
                        Rectangle { width: parent.width * Math.min(1, Resources.memRatio); height: 3; color: Tokens.accent }
                    }
                }

                Column {
                    width: (parent.width - 28) / 3
                    spacing: 4
                    Row {
                        width: parent.width
                        Lbl { text: "TMP"; size: 9; color: Tokens.mute }
                        Item { width: Math.max(0, parent.width - 48); height: 1 }
                        Lbl { text: Resources.cpuTemp > 0 ? `${Math.round(Resources.cpuTemp)}°` : "--"; size: 9; color: Tokens.fg }
                    }
                    Rectangle {
                        width: parent.width; height: 3; color: Tokens.surface2
                        Rectangle { width: parent.width * Math.min(1, Resources.cpuTemp / 100); height: 3; color: Resources.cpuTemp > 80 ? Tokens.warn : Tokens.accent }
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 16

        Corners {
            len: 28
            inset: 0
            color: Tokens.line3
        }
    }
}
