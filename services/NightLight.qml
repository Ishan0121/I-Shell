pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Blue-light filter using wlsunset, hyprsunset, or gammastep when installed.
// Supports manual mode, automatic sunrise/sunset or custom schedules, and gradual transitions.
Singleton {
    id: root

    property string backend: ""   // "" | "wlsunset" | "hyprsunset" | "gammastep"
    readonly property bool available: backend !== ""

    property bool autoActive: false
    property int autoTemp: 6500
    property int _lastAppliedTemp: -1
    property bool _lastAppliedState: false
    property string _lastCmd: ""

    readonly property bool enabled: Config.nightLight.auto ? autoActive : Config.nightLight.enabled
    readonly property int temp: Config.nightLight.temp
    readonly property int currentTemp: Config.nightLight.auto ? autoTemp : Config.nightLight.temp

    function parseMinutes(str: string, fallback: int): int {
        const s = String(str ?? "").trim();
        const m12 = s.match(/^(\d{1,2}):(\d{2})\s*(AM|PM)$/i);
        if (m12) {
            let h = parseInt(m12[1], 10) % 12;
            const min = parseInt(m12[2], 10);
            if (m12[3].toUpperCase() === "PM")
                h += 12;
            if (min >= 0 && min < 60)
                return h * 60 + min;
        }
        const m24 = s.match(/^(\d{1,2}):(\d{2})$/);
        if (m24) {
            const h = parseInt(m24[1], 10);
            const min = parseInt(m24[2], 10);
            if (h >= 0 && h < 24 && min >= 0 && min < 60)
                return h * 60 + min;
        }
        return fallback;
    }

    function formatMinutes(totalMin: int): string {
        const m = ((totalMin % 1440) + 1440) % 1440;
        return `${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`;
    }

    readonly property int scheduleStartMin: Config.nightLight.autoMode === "sun"
        ? parseMinutes(Weather.sunset, 18 * 60 + 30)
        : parseMinutes(Config.nightLight.startTime, 20 * 60)

    readonly property int scheduleEndMin: Config.nightLight.autoMode === "sun"
        ? parseMinutes(Weather.sunrise, 6 * 60 + 30)
        : parseMinutes(Config.nightLight.endTime, 6 * 60 + 30)

    function evaluateSchedule(): void {
        if (!Config.nightLight.auto) {
            autoActive = false;
            autoTemp = Config.nightLight.temp;
            return;
        }

        const now = new Date();
        const nowMin = now.getHours() * 60 + now.getMinutes() + now.getSeconds() / 60;
        const startMin = scheduleStartMin;
        const endMin = scheduleEndMin;
        const dur = (endMin - startMin + 1440) % 1440;
        const elapsed = (nowMin - startMin + 1440) % 1440;

        if (dur === 0 || elapsed >= dur) {
            autoActive = false;
            autoTemp = 6500;
        } else {
            autoActive = true;
            const target = Config.nightLight.temp;
            if (!Config.nightLight.gradual || Config.nightLight.transitionMinutes <= 0) {
                autoTemp = target;
            } else {
                const t = Math.min(Config.nightLight.transitionMinutes, dur / 2);
                if (elapsed < t) {
                    const frac = elapsed / t;
                    autoTemp = Math.round(6500 - frac * (6500 - target));
                } else if (elapsed > dur - t) {
                    const frac = (dur - elapsed) / t;
                    autoTemp = Math.round(6500 - frac * (6500 - target));
                } else {
                    autoTemp = target;
                }
            }
        }

        // wlsunset handles its own continuous schedule & smooth transition in-process
        // without restarting; only other backends need periodic re-apply.
        if (backend === "wlsunset") {
            apply();
            return;
        }

        const stateChanged = autoActive !== _lastAppliedState;
        const tempChanged = autoActive && Math.abs(autoTemp - _lastAppliedTemp) >= 25;
        if (stateChanged || tempChanged)
            apply();
    }

    function toggle(): void {
        if (!available) {
            Toast.showWarning("Night Light unavailable", "Install wlsunset, hyprsunset, or gammastep");
            return;
        }
        if (Config.nightLight.auto) {
            const next = !autoActive;
            Config.setValue("nightLight", "auto", false);
            Config.setValue("nightLight", "enabled", next);
            Toast.showNotice("Night Light", next ? `${temp}K enabled (manual)` : "Disabled (auto off)", next ? "nightlight" : "light_mode");
            return;
        }
        const next = !Config.nightLight.enabled;
        Config.setValue("nightLight", "enabled", next);
        Toast.showNotice("Night Light", next ? `${temp}K enabled` : "Disabled", next ? "nightlight" : "light_mode");
    }

    function setTemp(k: int): void {
        Config.setValue("nightLight", "temp", Math.max(2500, Math.min(6500, k)));
    }

    function apply(): void {
        if (!available)
            return;

        let nextCmd = [];
        if (backend === "wlsunset" && Config.nightLight.auto) {
            const nightK = Math.max(2500, Math.min(6499, Config.nightLight.temp));
            const sunrise = formatMinutes(scheduleEndMin);
            const sunset = formatMinutes(scheduleStartMin);
            const durSec = Config.nightLight.gradual ? Math.max(1, Config.nightLight.transitionMinutes * 60) : 1;
            nextCmd = ["wlsunset", "-S", sunrise, "-s", sunset, "-d", String(durSec), "-t", String(nightK), "-T", "6500"];
        } else {
            const active = enabled;
            const applyK = Math.max(2500, Math.min(6500, currentTemp));
            _lastAppliedState = active;
            _lastAppliedTemp = applyK;
            if (!active || applyK >= 6500) {
                if (proc.running)
                    proc.running = false;
                _lastCmd = "";
                return;
            }
            if (backend === "wlsunset")
                nextCmd = ["wlsunset", "-T", String(Math.min(6500, applyK + 1)), "-t", String(Math.min(6499, applyK))];
            else if (backend === "hyprsunset")
                nextCmd = ["hyprsunset", "-t", String(applyK)];
            else if (backend === "gammastep")
                nextCmd = ["gammastep", "-O", String(applyK)];
        }

        const cmdStr = nextCmd.join(" ");
        if (proc.running && cmdStr === _lastCmd)
            return;

        proc.running = false;
        _lastCmd = cmdStr;
        if (nextCmd.length > 0) {
            proc.command = nextCmd;
            proc.running = true;
        }
    }

    onEnabledChanged: {
        if (!(backend === "wlsunset" && Config.nightLight.auto))
            apply();
    }
    onTempChanged: {
        if (Config.nightLight.auto)
            reapply.restart();
        else if (enabled)
            reapply.restart();
    }

    Connections {
        target: Config.nightLight

        function onAutoChanged(): void {
            root.evaluateSchedule();
            root.apply();
        }
        function onAutoModeChanged(): void {
            root.evaluateSchedule();
        }
        function onStartTimeChanged(): void {
            root.evaluateSchedule();
        }
        function onEndTimeChanged(): void {
            root.evaluateSchedule();
        }
        function onGradualChanged(): void {
            root.evaluateSchedule();
        }
        function onTransitionMinutesChanged(): void {
            reapply.restart();
        }
    }

    Connections {
        target: Weather

        function onSunriseChanged(): void {
            if (Config.nightLight.auto && Config.nightLight.autoMode === "sun")
                root.evaluateSchedule();
        }
        function onSunsetChanged(): void {
            if (Config.nightLight.auto && Config.nightLight.autoMode === "sun")
                root.evaluateSchedule();
        }
    }

    Timer {
        id: scheduleTimer

        interval: 30000
        repeat: true
        running: Config.nightLight.auto
        triggeredOnStart: true
        onTriggered: root.evaluateSchedule()
    }

    Timer {
        id: reapply

        interval: 250
        onTriggered: {
            if (Config.nightLight.auto)
                root.evaluateSchedule();
            root.apply();
        }
    }

    Process {
        id: probe

        running: true
        command: ["sh", "-c", "for b in wlsunset hyprsunset gammastep; do command -v $b >/dev/null && { echo $b; exit 0; }; done; exit 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.backend = text.trim();
                if (root.available) {
                    if (Config.nightLight.auto)
                        root.evaluateSchedule();
                    root.apply();
                }
            }
        }
    }

    Process {
        id: proc
    }

    IpcHandler {
        target: "nightLight"

        function toggle(): void {
            root.toggle();
        }

        function enable(): void {
            if (!root.enabled)
                root.toggle();
        }

        function disable(): void {
            if (root.enabled)
                root.toggle();
        }

        function setTemp(kelvin: int): void {
            root.setTemp(kelvin);
        }
    }
}
