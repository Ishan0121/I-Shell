pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Low-battery warnings, live power analytics, and charge threshold control.
Singleton {
    id: root

    readonly property UPowerDevice device: UPower.displayDevice
    readonly property bool laptop: device?.isLaptopBattery ?? false
    readonly property int percent: Math.round((device?.percentage ?? 0) * 100)
    readonly property real watts: Math.abs(device?.changeRate ?? 0)
    readonly property real energyWh: device?.energy ?? 0
    readonly property real capacityWh: device?.energyCapacity ?? 0
    readonly property int timeToFull: Math.round(device?.timeToFull ?? 0)
    readonly property int timeToEmpty: Math.round(device?.timeToEmpty ?? 0)
    readonly property bool charging: !UPower.onBattery && (device?.changeRate ?? 0) >= 0

    property int cycleCount: -1
    property real voltageV: 0
    property int sysfsHealth: -1
    readonly property int effectiveTimeToEmpty: timeToEmpty > 0
        ? timeToEmpty
        : (UPower.onBattery && watts > 0.1 && energyWh > 0 ? Math.round((energyWh / watts) * 3600) : 0)
    readonly property int effectiveTimeToFull: timeToFull > 0
        ? timeToFull
        : (!UPower.onBattery && watts > 0.1 && capacityWh > energyWh ? Math.round(((capacityWh - energyWh) / watts) * 3600) : 0)
    readonly property int healthPercent: (device?.healthSupported ?? false)
        ? Math.round(device.healthPercentage)
        : sysfsHealth
    property int chargeThreshold: -1
    property string thresholdPath: ""
    readonly property bool thresholdSupported: thresholdPath !== ""

    readonly property list<var> levels: [
        { level: 20, urgency: "normal", title: "Low battery", body: "20% left — consider plugging in." },
        { level: 10, urgency: "normal", title: "Battery getting low", body: "10% left — plug in soon." },
        { level: 5, urgency: "critical", title: "Critical battery", body: "5% left — plug in now." }
    ]
    property var warned: ({})

    function formatDuration(sec: int): string {
        if (sec <= 0)
            return "—";
        const h = Math.floor(sec / 3600);
        const m = Math.round((sec % 3600) / 60);
        return h > 0 ? `${h}H ${m}M` : `${m}M`;
    }

    function refreshSysfs(): void {
        if (!sysfsProc.running)
            sysfsProc.running = true;
    }

    function setChargeThreshold(pct: int): void {
        if (!thresholdSupported)
            return;
        const clamped = Math.max(40, Math.min(100, pct));
        threshProc.target = clamped;
        threshProc.command = [
            "sh", "-c",
            'if [ -w "$2" ]; then printf "%s" "$1" > "$2"; else pkexec sh -c \'printf "%s" "$1" > "$2"\' _ "$1" "$2"; fi',
            "_", String(clamped), thresholdPath
        ];
        threshProc.running = true;
    }

    onPercentChanged: check()
    Component.onCompleted: refreshSysfs()

    Timer {
        interval: 60000
        repeat: true
        running: root.laptop
        onTriggered: root.refreshSysfs()
    }

    Process {
        id: sysfsProc

        command: [
            "sh", "-c",
            'for b in /sys/class/power_supply/BAT*; do [ -d "$b" ] || continue; ' +
            'cyc=$(cat "$b/cycle_count" 2>/dev/null || echo -1); ' +
            'ef=$(cat "$b/energy_full" 2>/dev/null || cat "$b/charge_full" 2>/dev/null || echo 0); ' +
            'ed=$(cat "$b/energy_full_design" 2>/dev/null || cat "$b/charge_full_design" 2>/dev/null || echo 0); ' +
            'tp=""; tv=-1; ' +
            'for f in "$b/charge_control_end_threshold" "$b/charge_stop_threshold"; do ' +
            '  if [ -e "$f" ]; then tp="$f"; tv=$(cat "$f" 2>/dev/null || echo -1); break; fi; ' +
            'done; ' +
            'vn=$(cat "$b/voltage_now" 2>/dev/null || echo 0); ' +
            'printf "%s|%s|%s|%s|%s|%s\\n" "$cyc" "$ef" "$ed" "$tp" "$tv" "$vn"; break; done'
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim();
                if (!line)
                    return;
                const p = line.split("|");
                const cyc = parseInt(p[0], 10);
                root.cycleCount = (!isNaN(cyc) && cyc > 0) ? cyc : -1;
                const ef = parseFloat(p[1]);
                const ed = parseFloat(p[2]);
                if (ef > 0 && ed > 0)
                    root.sysfsHealth = Math.min(100, Math.round((ef / ed) * 100));
                root.thresholdPath = (p[3] ?? "").trim();
                const tv = parseInt(p[4], 10);
                root.chargeThreshold = isNaN(tv) ? -1 : tv;
                const vn = parseFloat(p[5]);
                root.voltageV = (!isNaN(vn) && vn > 0) ? vn / 1000000.0 : 0;
            }
        }
    }

    Process {
        id: threshProc

        property int target: 80

        onExited: code => {
            if (code === 0) {
                root.chargeThreshold = target;
                Toast.showNotice("Charge Limit", `Set to ${target}%`, "battery_charging_full");
            } else {
                Toast.showWarning("Charge Limit", "Failed to update threshold");
            }
            root.refreshSysfs();
        }
    }

    Connections {
        target: UPower

        function onOnBatteryChanged(): void {
            if (!UPower.onBattery)
                root.warned = {};
            else
                root.check();
        }
    }

    function check(): void {
        if (!laptop || !UPower.onBattery)
            return;
        for (const w of levels) {
            if (percent <= w.level && !warned[w.level]) {
                warned = Object.assign({}, warned, { [w.level]: true });
                if (w.urgency === "critical")
                    Toast.showError(w.title, w.body);
                else
                    Toast.showWarning(w.title, w.body);
                Quickshell.execDetached(["notify-send", "-a", "i-shell", "-i", "battery-caution", "-u", w.urgency, w.title, w.body]);
            }
        }
    }
}
