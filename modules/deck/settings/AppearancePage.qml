import QtQuick
import Quickshell
import "../../../config"
import "../../../services"
import "../../../ui"

// Mode, accent and type as specimens to pick, then the smaller switches.
// Every pick is written to config.json and the whole shell follows.
Item {
    id: root

    readonly property real third: (width - 2 * 24) / 3
    property int wpPage: 0
    property string wpTargetScreen: ""
    readonly property int wpPageSize: 12
    readonly property int wpTotalPages: Math.max(1, Math.ceil(Wallpaper.list.length / wpPageSize))
    property real customHue: 0.22
    property real customSat: 0.78
    property real customVal: 0.89

    function syncHsvFromAccent(): void {
        const c = Qt.color(Tokens.accent);
        if (c.hsvHue >= 0)
            customHue = c.hsvHue;
        customSat = c.hsvSaturation;
        customVal = c.hsvValue;
    }

    function applyHsv(): void {
        const c = Qt.hsva(customHue, customSat, customVal, 1);
        const hex = "#" + [c.r, c.g, c.b].map(v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0")).join("");
        Config.setAppearance("accent", hex, []);
    }

    Component.onCompleted: syncHsvFromAccent()

    Connections {
        target: Tokens

        function onAccentChanged(): void {
            root.syncHsvFromAccent();
        }
    }

    Connections {
        target: Wallpaper

        function onListChanged(): void {
            if (root.wpPage >= root.wpTotalPages)
                root.wpPage = 0;
        }
    }

    Column {
        width: parent.width
        spacing: 0

        Sub {
            width: parent.width
            en: "MODE"
            zh: "明暗"
            extra: Config.appearance.mode.toUpperCase()
        }
        Row {
            topPadding: 18
            bottomPadding: 30
            spacing: 24

            Repeater {
                model: [["paper", "#e4e2dd", "#111214", "PAPER", "紙"], ["ink", "#0c0d0f", "#ebe9e4", "INK", "墨"]]

                Rectangle {
                    id: mode

                    required property var modelData
                    readonly property bool cur: Config.appearance.mode === modelData[0]

                    width: (root.width - 24) / 2
                    height: 190
                    color: modelData[1]
                    border.width: cur ? 0 : 1
                    border.color: Tokens.line2

                    Corners {
                        visible: mode.cur
                        inset: -8
                        len: 18
                    }
                    Txt {
                        x: 24
                        y: 4
                        text: "Aa"
                        color: mode.modelData[2]
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: 120
                    }
                    Column {
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        y: 26
                        spacing: 8

                        Repeater {
                            model: [1, 0.62, 0.24]

                            Rectangle {
                                required property real modelData

                                anchors.right: parent.right
                                width: Math.min(220, Math.round(mode.width * 0.42)) * modelData
                                height: 6
                                color: Tokens.alpha(mode.modelData[2], 0.2 + modelData * 0.8)
                            }
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        y: 90
                        width: 60
                        height: 22
                        color: Tokens.accent
                    }
                    Row {
                        x: 26
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 20
                        spacing: 10

                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            text: mode.modelData[3]
                            color: mode.modelData[2]
                            font.family: Tokens.display
                            font.weight: Tokens.bold
                            font.pixelSize: 18
                            font.letterSpacing: 3
                        }
                        Txt {
                            visible: Tokens.zh
                            anchors.verticalCenter: parent.verticalCenter
                            text: mode.modelData[4]
                            color: Tokens.alpha(mode.modelData[2], 0.6)
                            font.family: Tokens.cjk
                            font.pixelSize: 13
                        }
                    }
                    Lbl {
                        anchors.right: parent.right
                        anchors.rightMargin: 24
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 22
                        text: mode.cur ? "● ACTIVE" : mode.modelData[1]
                        color: Tokens.alpha(mode.modelData[2], 0.7)
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Config.setAppearance("mode", mode.modelData[0], ["paper", "ink"])
                    }
                }
            }
        }

        Sub {
            width: parent.width
            en: "ACCENT"
            zh: "重點色"
            extra: `${Config.appearance.accent.toUpperCase()} · ${String(Tokens.accent).toUpperCase()}`
        }
        Row {
            topPadding: 18
            bottomPadding: 30
            spacing: 12

            Repeater {
                model: Object.keys(Tokens.accents)

                Rectangle {
                    id: sw

                    required property string modelData
                    readonly property bool cur: Config.appearance.accent === modelData

                    width: (root.width - 4 * 12) / 5
                    height: 130
                    color: Tokens.accents[modelData]

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 40
                        color: sw.cur ? Tokens.inv : Tokens.surface

                        Lbl {
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            strong: true
                            text: sw.modelData
                            color: sw.cur ? Tokens.invFg : Tokens.fg
                        }
                        Lbl {
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: Tokens.accents[sw.modelData]
                            color: sw.cur ? Tokens.invMute : Tokens.mute
                        }
                    }
                    Corners {
                        visible: sw.cur
                        inset: -8
                        len: 18
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            Config.setAppearance("accent", sw.modelData, Object.keys(Tokens.accents));
                            root.syncHsvFromAccent();
                        }
                    }
                }
            }
        }

        // Custom color palette (full HSV picker + hex input + extra swatches)
        Column {
            width: parent.width
            bottomPadding: 28
            spacing: 12

            Row {
                width: parent.width
                spacing: 12

                // Saturation × Value square
                Rectangle {
                    id: svBox

                    width: parent.width - 44 - 12 - 170 - 12
                    height: 112
                    color: Qt.hsva(root.customHue, 1, 1, 1)
                    border.width: 1
                    border.color: Tokens.line2

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#ffffff" }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: "#000000" }
                        }
                    }
                    Rectangle {
                        x: Math.max(0, Math.min(svBox.width - width, root.customSat * svBox.width - width / 2))
                        y: Math.max(0, Math.min(svBox.height - height, (1 - root.customVal) * svBox.height - height / 2))
                        width: 12
                        height: 12
                        radius: 6
                        color: "transparent"
                        border.width: 2
                        border.color: root.customVal > 0.5 && root.customSat < 0.4 ? "#111214" : "#ffffff"
                    }
                    MouseArea {
                        anchors.fill: parent
                        preventStealing: true
                        cursorShape: Qt.CrossCursor
                        function pick(mx: real, my: real): void {
                            root.customSat = Math.max(0, Math.min(1, mx / svBox.width));
                            root.customVal = Math.max(0, Math.min(1, 1 - my / svBox.height));
                            root.applyHsv();
                        }
                        onPressed: m => pick(m.x, m.y)
                        onPositionChanged: m => { if (pressed) pick(m.x, m.y); }
                    }
                }

                // Hue bar
                Rectangle {
                    id: hueBar

                    width: 44
                    height: 112
                    border.width: 1
                    border.color: Tokens.line2
                    gradient: Gradient {
                        GradientStop { position: 0.00; color: "#ff0000" }
                        GradientStop { position: 0.17; color: "#ffff00" }
                        GradientStop { position: 0.33; color: "#00ff00" }
                        GradientStop { position: 0.50; color: "#00ffff" }
                        GradientStop { position: 0.67; color: "#0000ff" }
                        GradientStop { position: 0.83; color: "#ff00ff" }
                        GradientStop { position: 1.00; color: "#ff0000" }
                    }

                    Rectangle {
                        x: -2
                        y: Math.max(0, Math.min(hueBar.height - height, root.customHue * hueBar.height - height / 2))
                        width: hueBar.width + 4
                        height: 4
                        color: "#ffffff"
                        border.width: 1
                        border.color: "#111214"
                    }
                    MouseArea {
                        anchors.fill: parent
                        preventStealing: true
                        cursorShape: Qt.PointingHandCursor
                        function pick(my: real): void {
                            root.customHue = Math.max(0, Math.min(0.999, my / hueBar.height));
                            root.applyHsv();
                        }
                        onPressed: m => pick(m.y)
                        onPositionChanged: m => { if (pressed) pick(m.y); }
                    }
                }

                // Preview + Hex input
                Column {
                    width: 170
                    height: 112
                    spacing: 8

                    Rectangle {
                        width: parent.width
                        height: 42
                        color: Tokens.accent
                        border.width: 1
                        border.color: Tokens.line2

                        Lbl {
                            anchors.centerIn: parent
                            strong: true
                            text: String(Tokens.accent).toUpperCase()
                            color: Tokens.accentFg
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 32
                        color: Tokens.surface2
                        border.width: 1
                        border.color: hexInput.activeFocus ? Tokens.accent : Tokens.line2

                        TextInput {
                            id: hexInput

                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Tokens.fg
                            font.family: Tokens.mono
                            font.pixelSize: 12
                            maximumLength: 7
                            text: String(Tokens.accent).toUpperCase()
                            onAccepted: {
                                const v = text.trim();
                                if (/^#[0-9a-fA-F]{6}$/.test(v)) {
                                    Config.setAppearance("accent", v, []);
                                    root.syncHsvFromAccent();
                                }
                            }
                        }
                    }

                    Lbl {
                        text: "ENTER #RRGGBB · DRAG PALETTE"
                        color: Tokens.mute
                        size: 9
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: 8

                Repeater {
                    model: ["#10b981", "#14b8a6", "#38bdf8", "#6366f1", "#ec4899", "#f43f5e", "#f97316", "#eab308"]

                    Rectangle {
                        id: extraSw

                        required property string modelData
                        readonly property bool cur: String(Tokens.accent).toLowerCase() === modelData

                        width: 34
                        height: 24
                        color: modelData
                        border.width: cur ? 2 : 1
                        border.color: cur ? Tokens.fg : Tokens.line2

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Config.setAppearance("accent", extraSw.modelData, []);
                                root.syncHsvFromAccent();
                            }
                        }
                    }
                }
            }

            Check {
                width: parent.width
                title: "ACCENT FROM WALLPAPER"
                zh: "隨桌布自動取色"
                note: Wallpaper.path ? `AUTO-PICK ACCENT FROM ACTIVE WALLPAPER (${Wallpaper.suggestedAccent.toUpperCase() || "—"})` : "SELECT AN IMAGE WALLPAPER FIRST"
                on: Config.appearance.autoWallpaperAccent
                onToggled: Config.setValue("appearance", "autoWallpaperAccent", !Config.appearance.autoWallpaperAccent)
            }

            Flow {
                visible: Wallpaper.palette.length > 0
                width: parent.width
                spacing: 8

                Repeater {
                    model: Wallpaper.palette

                    Rectangle {
                        id: wpSw

                        required property color modelData
                        readonly property string hex: Wallpaper.colorToHex(modelData)
                        readonly property bool cur: String(Tokens.accent).toLowerCase() === hex

                        width: 34
                        height: 24
                        color: modelData
                        border.width: cur ? 2 : 1
                        border.color: cur ? Tokens.fg : Tokens.line2

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Config.setAppearance("accent", wpSw.hex, []);
                                root.syncHsvFromAccent();
                            }
                        }
                    }
                }

                Btn {
                    text: "PICK BEST"
                    icon: "auto_awesome"
                    onClicked: {
                        Wallpaper.applyWallpaperAccent();
                        root.syncHsvFromAccent();
                    }
                }
            }
        }

        Sub {
            width: parent.width
            en: "TYPE"
            zh: "字型"
            extra: `${Tokens.display.toUpperCase()} · ${Tokens.mono.toUpperCase()}`
        }
        Row {
            topPadding: 18
            bottomPadding: 30
            spacing: 24

            Repeater {
                model: [["geometric", Tokens.pick(["Montserrat", "IBM Plex Sans"]), Font.ExtraBold, Tokens.pick(["JetBrains Mono", "JetBrainsMono Nerd Font", "IBM Plex Mono"])], ["industrial", Tokens.pick(["IBM Plex Sans Condensed", "IBM Plex Sans"]), Font.Bold, "IBM Plex Mono"], ["technical", Tokens.pick(["Chakra Petch", "IBM Plex Sans Condensed"]), Font.Bold, Tokens.pick(["JetBrains Mono", "JetBrainsMono Nerd Font", "IBM Plex Mono"])]]

                Rectangle {
                    id: ty

                    required property var modelData
                    readonly property bool cur: Config.appearance.type === modelData[0]

                    width: root.third
                    height: 200
                    color: cur ? Tokens.inv : tyHov.hovered ? Tokens.surface2 : "transparent"
                    border.width: cur ? 0 : 1
                    border.color: Tokens.line2

                    Lbl {
                        x: 20
                        y: 18
                        text: ty.modelData[0]
                        color: ty.cur ? Tokens.invMute : Tokens.mute
                    }
                    Txt {
                        x: 18
                        y: 36
                        text: "NIER 2B"
                        color: ty.cur ? Tokens.invFg : Tokens.fg
                        font.family: ty.modelData[1]
                        font.weight: ty.modelData[2]
                        font.pixelSize: 64
                    }
                    Txt {
                        x: 20
                        y: 118
                        text: "THE QUICK BROWN FOX · 0123456789"
                        color: ty.cur ? Tokens.invFg : Tokens.fg2
                        font.family: ty.modelData[1]
                        font.pixelSize: 15
                    }
                    Txt {
                        x: 20
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 18
                        text: `${ty.modelData[1]} / ${ty.modelData[3]}`.toUpperCase()
                        color: ty.cur ? Tokens.invMute : Tokens.mute
                        font.family: ty.modelData[3]
                        font.pixelSize: 10
                        font.letterSpacing: 1.5
                    }
                    HoverHandler {
                        id: tyHov
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Config.setAppearance("type", ty.modelData[0], ["geometric", "industrial", "technical"])
                    }
                }
            }
        }

        Sub {
            width: parent.width
            en: "DETAIL"
            zh: "細節"
        }
        Row {
            width: parent.width
            spacing: 48

            Column {
                width: (parent.width - 48) / 2

                Check {
                    width: parent.width
                    title: "BACKGROUND MONOGRAM"
                    zh: "桌面字母"
                    note: "THE LARGE OUTLINE GLYPH ON THE WALLPAPER"
                    on: Config.appearance.glyph
                    onToggled: Config.setValue("appearance", "glyph", !Config.appearance.glyph)
                }
                Check {
                    width: parent.width
                    title: "IMAGE WALLPAPER"
                    zh: "圖片桌布"
                    note: Wallpaper.path ? Wallpaper.path : "SET VIA `QS IPC CALL WALLPAPER SET <PATH>`"
                    on: Config.appearance.wallpaperMode === "image"
                    onToggled: Config.setValue("appearance", "wallpaperMode", Config.appearance.wallpaperMode === "image" ? "drawn" : "image")
                }
                Check {
                    width: parent.width
                    title: "CHINESE ANNOTATIONS"
                    zh: "中文註釋"
                    note: "THE TRADITIONAL CHINESE NEXT TO THE LABELS"
                    on: Config.appearance.zh
                    onToggled: Config.setValue("appearance", "zh", !Config.appearance.zh)
                }
                Check {
                    width: parent.width
                    title: "DESK CLOCK"
                    zh: "桌面時鐘"
                    note: "THE LARGE CLOCK ON THE WALLPAPER"
                    on: ShellState.desktopClock
                    onToggled: ShellState.toggle("desktopClock")
                }
                Check {
                    width: parent.width
                    title: "DESK LYRICS"
                    zh: "桌面歌詞"
                    note: "THE SYNCED LINE ON THE WALLPAPER WHEN PLAYING"
                    on: ShellState.deskLyrics
                    onToggled: ShellState.toggle("deskLyrics")
                }
                Check {
                    width: parent.width
                    title: "LIVE WINDOW PREVIEWS"
                    zh: "即時視窗預覽"
                    note: "CAPTURE LIVE WINDOW CONTENT IN OVERVIEW"
                    on: Config.appearance.windows
                    onToggled: Config.setValue("appearance", "windows", !Config.appearance.windows)
                }
                Column {
                    width: parent.width
                    topPadding: 10
                    spacing: 8

                    Lbl {
                        text: Tokens.bi("OVERVIEW LAYOUT", "視窗總覽樣式")
                        color: Tokens.fg
                    }
                    Flow {
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: [
                                ["rail", "ARCHITECTURAL RAIL"],
                                ["carousel", "COVERFLOW CAROUSEL"],
                                ["grid", "CONTACT GRID"],
                                ["deck", "INDEXED LEDGER"],
                                ["dossier", "STEPPED DOSSIER"]
                            ]

                            Btn {
                                required property var modelData
                                text: modelData[1]
                                picked: (Config.appearance.overviewStyle || "rail") === modelData[0]
                                onClicked: Config.setValue("appearance", "overviewStyle", modelData[0])
                            }
                        }
                    }

                    Item { width: 1; height: 6 }

                    Lbl {
                        text: Tokens.bi("DESKTOP CLOCK", "桌面時鐘樣式")
                        color: Tokens.fg
                    }
                    Flow {
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: [
                                ["editorial", "EDITORIAL"],
                                ["stacked", "STACKED SLAB"],
                                ["chrono", "CHRONO PANEL"],
                                ["minimal", "MINIMAL RULE"]
                            ]

                            Btn {
                                required property var modelData
                                text: modelData[1]
                                picked: (Config.appearance.clockStyle || "editorial") === modelData[0]
                                onClicked: Config.setValue("appearance", "clockStyle", modelData[0])
                            }
                        }
                    }

                    Item { width: 1; height: 6 }

                    Lbl {
                        text: Tokens.bi("STARTUP SCREEN", "啟動畫面樣式")
                        color: Tokens.fg
                    }
                    Flow {
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: [
                                ["doors", "SPLIT DOORS"],
                                ["curtain", "VERTICAL CURTAIN"],
                                ["iris", "APERTURE FADE"]
                            ]

                            Btn {
                                required property var modelData
                                text: modelData[1]
                                picked: (Config.appearance.startupStyle || "doors") === modelData[0]
                                onClicked: Config.setValue("appearance", "startupStyle", modelData[0])
                            }
                        }
                    }

                    Item { width: 1; height: 6 }

                    Lbl {
                        text: Tokens.bi("LOCK SCREEN", "鎖定畫面樣式")
                        color: Tokens.fg
                    }
                    Flow {
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: [
                                ["lab", "SPLIT LAB"],
                                ["center", "CENTERED MONOLITH"],
                                ["minimal", "MINIMAL CONSOLE"]
                            ]

                            Btn {
                                required property var modelData
                                text: modelData[1]
                                picked: (Config.lock.style || "lab") === modelData[0]
                                onClicked: Config.setValue("lock", "style", modelData[0])
                            }
                        }
                    }
                }
            }
            Level {
                width: (parent.width - 48) / 2
                title: "MOTION · 0 = OFF"
                zh: "動畫速度"
                readout: Config.animSpeed.toFixed(1)
                segments: 20
                value: Config.animSpeed / 2
                defaultValue: 0.4
                onPicked: v => Config.setValue("animation", "scale", Math.round(v * 20) / 10)
            }
        }

        Item {
            width: 1
            height: 24
        }

        Sub {
            width: parent.width
            en: "WALLPAPER LIBRARY"
            zh: "桌布瀏覽"
            extra: Wallpaper.list.length ? `${Wallpaper.list.length} FOUND` : "NO IMAGES FOUND"
        }

        Row {
            topPadding: 14
            bottomPadding: 10
            width: parent.width
            spacing: 8

            Rectangle {
                width: Math.max(200, parent.width - 280)
                height: 32
                color: Tokens.surface2
                border.width: 1
                border.color: wpDirInput.activeFocus ? Tokens.accent : Tokens.line2

                TextInput {
                    id: wpDirInput

                    anchors.fill: parent
                    anchors.margins: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: Tokens.fg
                    font.family: Tokens.mono
                    font.pixelSize: 12
                    text: Config.appearance.wallpaperDir
                    onAccepted: {
                        Config.setValue("appearance", "wallpaperDir", text.trim());
                        Wallpaper.refreshList();
                    }

                    Lbl {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !wpDirInput.text
                        text: "CUSTOM FOLDER (E.G. ~/WALLPAPERS) · ENTER TO APPLY"
                        color: Tokens.mute
                        size: 9
                    }
                }
            }

            Btn {
                text: "APPLY"
                onClicked: {
                    Config.setValue("appearance", "wallpaperDir", wpDirInput.text.trim());
                    Wallpaper.refreshList();
                }
            }
            Btn {
                text: Config.appearance.wallpaperMode === "image" ? "IMAGE" : "BLUEPRINT"
                picked: Config.appearance.wallpaperMode === "image"
                onClicked: Config.setValue("appearance", "wallpaperMode", Config.appearance.wallpaperMode === "image" ? "drawn" : "image")
            }
            Btn {
                text: "RESCAN"
                icon: "refresh"
                onClicked: Wallpaper.refreshList()
            }
        }

        Flow {
            visible: Quickshell.screens.length > 1
            width: parent.width
            bottomPadding: 10
            spacing: 8

            Lbl {
                height: 32
                verticalAlignment: Text.AlignVCenter
                text: "DISPLAY:"
                color: Tokens.mute
                size: 9
            }
            Btn {
                text: "ALL DISPLAYS"
                picked: root.wpTargetScreen === ""
                onClicked: root.wpTargetScreen = ""
            }
            Repeater {
                model: Quickshell.screens

                Btn {
                    required property var modelData
                    text: modelData.name
                    picked: root.wpTargetScreen === modelData.name
                    onClicked: root.wpTargetScreen = modelData.name
                }
            }
            Btn {
                visible: root.wpTargetScreen !== "" && Boolean(Wallpaper.perMonitor[root.wpTargetScreen])
                text: "RESET TO DEFAULT"
                icon: "restart_alt"
                onClicked: Wallpaper.clearFor(root.wpTargetScreen)
            }
        }

        Flow {
            visible: Wallpaper.list.length > 0
            width: parent.width
            spacing: 10

            Repeater {
                model: Wallpaper.list.slice(root.wpPage * root.wpPageSize, (root.wpPage + 1) * root.wpPageSize)

                Rectangle {
                    id: wpCard

                    required property string modelData
                    readonly property bool cur: Wallpaper.pathFor(root.wpTargetScreen) === modelData && Config.appearance.wallpaperMode === "image"

                    width: Math.max(120, Math.floor((parent.width - 30) / 4))
                    height: Math.round(width * 0.5625)
                    color: Tokens.surface2
                    border.width: cur ? 2 : 1
                    border.color: cur ? Tokens.accent : Tokens.line2
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: "file://" + wpCard.modelData
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(320, 180)
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 20
                        color: Tokens.alpha(Tokens.bg, 0.78)

                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 6
                            width: parent.width - 12
                            elide: Text.ElideMiddle
                            text: wpCard.modelData.split("/").pop()
                            color: wpCard.cur ? Tokens.accent : Tokens.fg
                            size: 9
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Wallpaper.applyFor(wpCard.modelData, root.wpTargetScreen)
                    }
                }
            }
        }

        Row {
            visible: Wallpaper.list.length > root.wpPageSize
            topPadding: 10
            spacing: 8

            Btn {
                text: "PREV"
                icon: "chevron_left"
                enabled: root.wpPage > 0
                opacity: enabled ? 1 : 0.4
                onClicked: root.wpPage = Math.max(0, root.wpPage - 1)
            }
            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                text: `PAGE ${root.wpPage + 1} / ${root.wpTotalPages} · ${Wallpaper.list.length} TOTAL`
            }
            Btn {
                text: "NEXT"
                icon: "chevron_right"
                enabled: root.wpPage + 1 < root.wpTotalPages
                opacity: enabled ? 1 : 0.4
                onClicked: root.wpPage = Math.min(root.wpTotalPages - 1, root.wpPage + 1)
            }
        }

        Item { width: 1; height: 24 }

        Sub {
            width: parent.width
            en: "WALLHAVEN ONLINE"
            zh: "線上桌布"
            extra: "CATEGORIES · PURITY · SORTING · FILTERS"
        }

        Row {
            topPadding: 14
            bottomPadding: 4
            spacing: 12

            Btn {
                text: "WALLHAVEN ONLINE"
                icon: "travel_explore"
                onClicked: Requests.openSettings("", "wallhaven")
            }
            Lbl {
                anchors.verticalCenter: parent.verticalCenter
                text: "BROWSE, FILTER (SFW / SKETCHY / NSFW), SORT & APPLY"
                color: Tokens.mute
                size: 9
            }
        }

        Item { width: 1; height: 24 }

        Sub {
            width: parent.width
            en: "DESKTOP WIDGETS"
            zh: "桌面元件"
            resettable: true
            onReset: Config.resetSection("desktop")
        }

        Column {
            topPadding: 10
            width: parent.width
            spacing: 0

            Repeater {
                model: [
                    ["mediaPlayer", "MEDIA PLAYER", "FLOATING TRACK CARD ON DESKTOP"],
                    ["audioVisualizer", "AUDIO VISUALIZER", "LIVE SPECTRUM BARS IN DESKTOP MEDIA CARD"],
                    ["weather", "DESKTOP WEATHER", "TEMPERATURE & CONDITION CARD ON DESKTOP"],
                    ["systemStats", "SYSTEM STATS", "CPU, RAM & TEMPERATURE METERS ON DESKTOP"]
                ]

                Item {
                    id: deskRow

                    required property var modelData
                    readonly property bool on: Config.desktop[modelData[0]] === true

                    width: parent.width
                    height: 46

                    Row {
                        anchors.fill: parent
                        spacing: 12

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            color: deskRow.on ? Tokens.accent : "transparent"
                            border.width: 1
                            border.color: deskRow.on ? Tokens.accent : Tokens.line2
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 80
                            spacing: 2

                            Txt { text: deskRow.modelData[1]; color: Tokens.fg; font.family: Tokens.mono; font.pixelSize: 12 }
                            Lbl { text: deskRow.modelData[2]; color: Tokens.mute; size: 9 }
                        }

                        Lbl {
                            anchors.verticalCenter: parent.verticalCenter
                            text: deskRow.on ? "ON" : "OFF"
                            color: deskRow.on ? Tokens.accent : Tokens.mute
                            size: 11
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Config.setDesktop(deskRow.modelData[0], !deskRow.on)
                    }
                }
            }
        }
    }
}
