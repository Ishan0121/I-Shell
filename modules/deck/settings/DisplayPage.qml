import QtQuick
import Quickshell
import "../../../config"
import "../../../services"
import "../../../ui"

// The arrangement drawn from Compositor's output list, so one, two or
// three screens lay out as they really are. Brightness and HDR act here.
Item {
    id: root

    readonly property list<var> mons: Compositor.monitors
    property string pick: Compositor.focusedMonitor?.name ?? ""
    readonly property var cur: mons.find(m => m.name === pick) ?? mons[0] ?? null

    function applyMonitor(modeSpec: string, scaleVal: real): void {
        if (!root.cur)
            return;
        const m = root.cur;
        const mode = modeSpec || `${m.width}x${m.height}@${Number(m.refreshRate).toFixed(2)}`;
        const sc = scaleVal > 0 ? scaleVal : (m.scale || 1);
        let lua = `hl.monitor({ output = "${m.name}", mode = "${mode}", position = "${m.x}x${m.y}", scale = "${sc}"`;
        if ((m.transform ?? 0) > 0)
            lua += `, transform = ${m.transform}`;
        lua += " })";
        Quickshell.execDetached(["hyprctl", "eval", lua]);
        refreshDelay.restart();
        Toast.showNotice("Display", `${m.name}: ${mode} · ×${sc}`, "monitor");
    }

    Timer {
        id: refreshDelay

        interval: 350
        onTriggered: Compositor.refreshOutputs()
    }

    function logical(m): var {
        const rot = m.transform % 2 === 1;
        const s = m.scale || 1;
        const w = (rot ? m.height : m.width) / s;
        const h = (rot ? m.width : m.height) / s;
        return { x: m.x, y: m.y, w, h };
    }

    readonly property var box: {
        if (!mons.length)
            return { x: 0, y: 0, w: 1, h: 1 };
        const r = mons.map(logical);
        const x0 = Math.min(...r.map(a => a.x)), y0 = Math.min(...r.map(a => a.y));
        const x1 = Math.max(...r.map(a => a.x + a.w)), y1 = Math.max(...r.map(a => a.y + a.h));
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
    }

    Component.onCompleted: Compositor.refreshOutputs()

    // ── the arrangement ──
    Rectangle {
        id: stage

        width: parent.width
        height: 470
        color: "transparent"
        border.width: 1
        border.color: Tokens.line2

        // a measuring grid
        Repeater {
            model: Math.max(0, Math.floor(stage.width / 80))

            Rectangle {
                required property int index

                x: index * 80
                width: 1
                height: stage.height
                color: Tokens.line
            }
        }
        Repeater {
            model: Math.max(0, Math.floor(stage.height / 80))

            Rectangle {
                required property int index

                y: index * 80
                width: stage.width
                height: 1
                color: Tokens.line
            }
        }
        Lbl {
            x: 14
            y: 12
            text: `LAYOUT · ${root.mons.length} ${root.mons.length === 1 ? "OUTPUT" : "OUTPUTS"} · ${Math.round(root.box.w)}×${Math.round(root.box.h)} LOGICAL`
        }

        Item {
            id: fit

            readonly property real s: Math.min((stage.width - 140) / root.box.w, (stage.height - 104) / root.box.h)

            x: (stage.width - root.box.w * s) / 2
            y: 44 + (stage.height - 88 - root.box.h * s) / 2
            width: root.box.w * s
            height: root.box.h * s

            Repeater {
                model: root.mons

                Rectangle {
                    id: mon

                    required property var modelData
                    readonly property var r: root.logical(modelData)
                    readonly property bool sel: modelData.name === root.cur?.name

                    x: (r.x - root.box.x) * fit.s + 4
                    y: (r.y - root.box.y) * fit.s + 4
                    width: r.w * fit.s - 8
                    height: r.h * fit.s - 8
                    color: sel ? Tokens.inv : monHov.hovered ? Tokens.surface2 : Tokens.surface
                    border.width: sel ? 0 : 1
                    border.color: Tokens.line3

                    Corners {
                        visible: mon.sel
                        inset: -8
                        len: 16
                    }
                    Rectangle {
                        visible: mon.modelData.focused
                        width: 12
                        height: 12
                        color: Tokens.accent
                    }
                    Txt {
                        x: 18
                        y: 14
                        width: Math.max(0, mon.width - 36)
                        elide: Text.ElideRight
                        text: mon.modelData.name
                        color: mon.sel ? Tokens.invFg : Tokens.fg
                        font.family: Tokens.display
                        font.weight: Tokens.heavy
                        font.pixelSize: Math.max(10, Math.min(44, mon.height / 5))
                    }
                    Lbl {
                        x: 20
                        y: 14 + Math.max(10, Math.min(44, mon.height / 5)) + 10
                        width: Math.max(0, mon.width - 40)
                        elide: Text.ElideRight
                        text: `${mon.modelData.make} ${mon.modelData.model}`
                        color: mon.sel ? Tokens.invMute : Tokens.mute
                    }
                    Lbl {
                        x: 20
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        width: Math.max(0, mon.width - (posLbl.visible ? posLbl.width + 44 : 40))
                        elide: Text.ElideRight
                        text: `${mon.modelData.width}×${mon.modelData.height} @ ${mon.modelData.refreshRate.toFixed(0)} · ×${mon.modelData.scale}`
                        color: mon.sel ? Tokens.invFg : Tokens.fg
                    }
                    Lbl {
                        id: posLbl

                        visible: mon.width >= 210
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        text: `${mon.modelData.x},${mon.modelData.y}`
                        color: mon.sel ? Tokens.invMute : Tokens.mute
                    }
                    HoverHandler {
                        id: monHov
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.pick = mon.modelData.name
                    }
                }
            }
        }
        Lbl {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            text: "■ FOCUSED · CLICK TO INSPECT"
        }
    }

    // ── the picked output ──
    Row {
        y: stage.height + 32
        width: parent.width
        spacing: 48

        Column {
            width: (parent.width - 48) * 0.46

            Sub {
                width: parent.width
                en: root.cur?.name ?? "—"
                zh: "輸出"
                extra: root.cur?.description ?? ""
            }
            Repeater {
                model: root.cur ? [
                    ["MODE", `${root.cur.width}×${root.cur.height} @ ${root.cur.refreshRate.toFixed(2)} HZ`],
                    ["SCALE", `×${root.cur.scale} · ${Math.round(root.logical(root.cur).w)}×${Math.round(root.logical(root.cur).h)} LOGICAL`],
                    ["POSITION", `${root.cur.x}, ${root.cur.y}`],
                    ["TRANSFORM", ["NORMAL", "90°", "180°", "270°", "FLIPPED", "FLIPPED 90°", "FLIPPED 180°", "FLIPPED 270°"][root.cur.transform] ?? String(root.cur.transform)],
                    ["PANEL", root.cur.physicalWidth ? `${root.cur.physicalWidth} × ${root.cur.physicalHeight} MM · ${(Math.hypot(root.cur.physicalWidth, root.cur.physicalHeight) / 25.4).toFixed(1)}″` : "—"],
                    ["FORMAT", root.cur.currentFormat ?? "—"],
                    ["COLOUR", `${(root.cur.colorManagementPreset ?? "srgb").toUpperCase()} · SDR ${root.cur.sdrBrightness ?? 1}× · SAT ${root.cur.sdrSaturation ?? 1}×`],
                    ["VRR", root.cur.vrr ? "ON" : "OFF"],
                    ["WORKSPACE", root.cur.activeWorkspace?.name ?? "—"]
                ] : []

                KV {
                    required property var modelData

                    width: parent.width
                    k: modelData[0]
                    v: modelData[1]
                }
            }
        }

        Column {
            width: (parent.width - 48) * 0.54
            spacing: 0

            Sub {
                width: parent.width
                en: "OUTPUT CONTROL"
                zh: "輸出控制"
                extra: "ACTS AT ONCE"
            }
            Level {
                visible: Brightness.valueFor(root.cur?.name ?? "") >= 0
                width: parent.width
                title: "BRIGHTNESS"
                zh: "亮度"
                value: Math.max(0, Brightness.valueFor(root.cur?.name ?? ""))
                onPicked: v => Brightness.set(root.cur.name, v)
            }
            Check {
                readonly property var h: Hdr.monitors.find(m => m.name === root.cur?.name) ?? null

                visible: h !== null
                width: parent.width
                title: "HDR"
                zh: "高動態範圍"
                note: "OUTPUT HIGH DYNAMIC RANGE"
                on: h?.on ?? false
                onToggled: Hdr.toggle(root.cur.name)
            }
            Check {
                width: parent.width
                title: "NIGHT LIGHT"
                zh: "護眼模式"
                note: NightLight.available
                    ? (Config.nightLight.auto
                        ? `${NightLight.backend.toUpperCase()} · AUTO · ${NightLight.enabled ? NightLight.currentTemp + "K ACTIVE" : "DAYTIME"}`
                        : `${NightLight.backend.toUpperCase()} · ${NightLight.temp}K`)
                    : "INSTALL WLSUNSET OR GAMMASTEP"
                on: NightLight.enabled
                onToggled: NightLight.toggle()
            }
            Level {
                visible: NightLight.available
                width: parent.width
                title: "COLOR TEMP"
                zh: "色溫"
                readout: `${NightLight.temp}K`
                segments: 16
                value: (NightLight.temp - 2500) / 4000
                defaultValue: (4000 - 2500) / 4000
                onPicked: v => NightLight.setTemp(Math.round(2500 + v * 4000))
            }
            Check {
                visible: NightLight.available
                width: parent.width
                title: "AUTO NIGHT LIGHT"
                zh: "自動護眼排程"
                note: Config.nightLight.autoMode === "sun"
                    ? `SUNSET ${NightLight.formatMinutes(NightLight.scheduleStartMin)} → SUNRISE ${NightLight.formatMinutes(NightLight.scheduleEndMin)}`
                    : `CUSTOM ${Config.nightLight.startTime} → ${Config.nightLight.endTime}`
                on: Config.nightLight.auto
                onToggled: Config.setValue("nightLight", "auto", !Config.nightLight.auto)
            }
            Flow {
                visible: NightLight.available && Config.nightLight.auto
                width: parent.width
                topPadding: 6
                bottomPadding: 6
                spacing: 8

                Btn {
                    text: "SUNRISE / SUNSET"
                    icon: "wb_twilight"
                    picked: Config.nightLight.autoMode === "sun"
                    onClicked: Config.setValue("nightLight", "autoMode", "sun")
                }
                Btn {
                    text: "CUSTOM TIME"
                    icon: "schedule"
                    picked: Config.nightLight.autoMode === "custom"
                    onClicked: Config.setValue("nightLight", "autoMode", "custom")
                }
            }
            Flow {
                visible: NightLight.available && Config.nightLight.auto && Config.nightLight.autoMode === "custom"
                width: parent.width
                topPadding: 4
                bottomPadding: 8
                spacing: 16

                Row {
                    spacing: 6

                    Lbl {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "START"
                        color: Tokens.mute
                        size: 9
                    }
                    Btn {
                        text: "-15M"
                        onClicked: Config.setValue("nightLight", "startTime", NightLight.formatMinutes(NightLight.scheduleStartMin - 15))
                    }
                    Rectangle {
                        width: 72
                        height: 32
                        color: Tokens.surface2
                        border.width: 1
                        border.color: startInput.activeFocus ? Tokens.accent : Tokens.line2

                        TextInput {
                            id: startInput

                            anchors.fill: parent
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: Tokens.fg
                            font.family: Tokens.mono
                            font.pixelSize: 12
                            text: Config.nightLight.startTime
                            onAccepted: {
                                const m = NightLight.parseMinutes(text, -1);
                                if (m >= 0)
                                    Config.setValue("nightLight", "startTime", NightLight.formatMinutes(m));
                                else
                                    text = Config.nightLight.startTime;
                            }
                            onActiveFocusChanged: {
                                if (!activeFocus)
                                    text = Config.nightLight.startTime;
                            }
                        }
                    }
                    Btn {
                        text: "+15M"
                        onClicked: Config.setValue("nightLight", "startTime", NightLight.formatMinutes(NightLight.scheduleStartMin + 15))
                    }
                }

                Row {
                    spacing: 6

                    Lbl {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "END"
                        color: Tokens.mute
                        size: 9
                    }
                    Btn {
                        text: "-15M"
                        onClicked: Config.setValue("nightLight", "endTime", NightLight.formatMinutes(NightLight.scheduleEndMin - 15))
                    }
                    Rectangle {
                        width: 72
                        height: 32
                        color: Tokens.surface2
                        border.width: 1
                        border.color: endInput.activeFocus ? Tokens.accent : Tokens.line2

                        TextInput {
                            id: endInput

                            anchors.fill: parent
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: Tokens.fg
                            font.family: Tokens.mono
                            font.pixelSize: 12
                            text: Config.nightLight.endTime
                            onAccepted: {
                                const m = NightLight.parseMinutes(text, -1);
                                if (m >= 0)
                                    Config.setValue("nightLight", "endTime", NightLight.formatMinutes(m));
                                else
                                    text = Config.nightLight.endTime;
                            }
                            onActiveFocusChanged: {
                                if (!activeFocus)
                                    text = Config.nightLight.endTime;
                            }
                        }
                    }
                    Btn {
                        text: "+15M"
                        onClicked: Config.setValue("nightLight", "endTime", NightLight.formatMinutes(NightLight.scheduleEndMin + 15))
                    }
                }
            }
            Check {
                visible: NightLight.available && Config.nightLight.auto
                width: parent.width
                title: "GRADUAL APPLYING"
                zh: "漸進過渡"
                note: "SMOOTHLY TRANSITION COLOR TEMP AT START & END"
                on: Config.nightLight.gradual
                onToggled: Config.setValue("nightLight", "gradual", !Config.nightLight.gradual)
            }
            Level {
                visible: NightLight.available && Config.nightLight.auto && Config.nightLight.gradual
                width: parent.width
                title: "TRANSITION DURATION"
                zh: "過渡時間"
                readout: `${Config.nightLight.transitionMinutes} MIN`
                segments: 11
                value: Math.max(0, Math.min(1, (Config.nightLight.transitionMinutes - 5) / 55))
                defaultValue: (30 - 5) / 55
                onPicked: v => Config.setValue("nightLight", "transitionMinutes", Math.round(5 + v * 55))
            }
            Check {
                width: parent.width
                title: "EXTERNAL DDC BRIGHTNESS"
                zh: "外接螢幕亮度"
                note: "CONTROL EXTERNAL MONITORS VIA DDC/CI"
                on: Config.brightness.external
                onToggled: Config.setValue("brightness", "external", !Config.brightness.external)
            }
            Level {
                width: parent.width
                title: "BRIGHTNESS STEP"
                zh: "亮度步進"
                readout: `${Config.brightness.step}%`
                segments: 14
                value: Math.max(0, Math.min(1, (Config.brightness.step - 1) / 14))
                defaultValue: (5 - 1) / 14
                onPicked: v => Config.setValue("brightness", "step", Math.round(1 + v * 14))
            }
            Item {
                width: 1
                height: 18
            }
            Sub {
                width: parent.width
                en: "SCALE"
                zh: "縮放"
                extra: root.cur ? `×${root.cur.scale}` : "—"
            }
            Flow {
                width: parent.width
                topPadding: 12
                bottomPadding: 14
                spacing: 6

                Repeater {
                    model: [0.75, 1, 1.25, 1.5, 1.75, 2]

                    Rectangle {
                        id: scChip

                        required property real modelData
                        readonly property bool on: root.cur && Math.abs(root.cur.scale - modelData) < 0.05

                        width: scLbl.implicitWidth + 18
                        height: 26
                        color: on ? Tokens.inv : scHov.hovered ? Tokens.surface2 : "transparent"
                        border.width: on ? 0 : 1
                        border.color: scHov.hovered ? Tokens.accent : Tokens.line2

                        Lbl {
                            id: scLbl

                            anchors.centerIn: parent
                            text: `×${scChip.modelData}`
                            color: scChip.on ? Tokens.invFg : Tokens.fg2
                        }

                        HoverHandler { id: scHov }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.applyMonitor("", scChip.modelData)
                        }
                    }
                }
            }
            Sub {
                width: parent.width
                en: "MODES"
                zh: "可用模式"
                extra: `${root.cur?.availableModes?.length ?? 0} REPORTED`
            }
            Flow {
                width: parent.width
                topPadding: 12
                spacing: 6

                Repeater {
                    model: root.cur?.availableModes ?? []

                    Rectangle {
                        id: modeChip

                        required property string modelData
                        readonly property bool on: {
                            const m = modelData.match(/(\d+)x(\d+)@([\d.]+)/);
                            return m && root.cur && +m[1] === root.cur.width && +m[2] === root.cur.height && Math.abs(+m[3] - root.cur.refreshRate) < 0.5;
                        }

                        width: ml.implicitWidth + 16
                        height: 26
                        color: on ? Tokens.inv : modeHov.hovered ? Tokens.surface2 : "transparent"
                        border.width: on ? 0 : 1
                        border.color: modeHov.hovered ? Tokens.accent : Tokens.line2

                        Lbl {
                            id: ml

                            anchors.centerIn: parent
                            text: modeChip.modelData.replace(/Hz$/, "")
                            color: modeChip.on ? Tokens.invFg : Tokens.fg2
                        }

                        HoverHandler { id: modeHov }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.applyMonitor(modeChip.modelData.replace(/Hz$/, ""), 0)
                        }
                    }
                }
            }
        }
    }
}
