pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Per-output brightness: internal panels via sysfs/brightnessctl/logind,
// external displays via serialized ddcutil (DDC/CI). Watches sysfs backlight
// for external changes so hardware/external adjustments also trigger OSD.
Singleton {
    id: root

    // [{ name, value (0..1), kind: "ddc"|"backlight", bus|device, max }]
    property var monitors: []
    property bool ready: false
    property bool hasBrightnessctl: false
    property string watchedBacklightPath: ""
    property string watchedMaxPath: ""

    property var pending: ({})
    property var writing: ({})
    property var ddcReadQueue: []
    property bool ddcReading: false

    signal changed(string name, real value)

    function monitorFor(name: string): var {
        const direct = monitors.find(m => m.name === name);
        if (direct && (direct.kind === "backlight" || direct.value >= 0))
            return direct;
        if (/^(eDP|LVDS|DSI)/i.test(name))
            return monitors.find(m => m.name === "internal") ?? null;
        return direct ?? null;
    }

    function valueFor(name: string): real {
        return monitorFor(name)?.value ?? -1;
    }

    function backendFor(name: string): string {
        const m = monitorFor(name);
        if (!m)
            return "";
        return m.kind === "backlight" ? `BACKLIGHT · ${m.device}` : `DDC/CI · ${m.name}`;
    }

    function set(name: string, value: real): void {
        const resolved = monitorFor(name);
        if (!resolved)
            return;
        const idx = monitors.findIndex(m => m.name === resolved.name);
        if (idx < 0)
            return;
        value = Math.max(0, Math.min(1, value));
        const m = Object.assign({}, monitors[idx], { value });
        const copy = monitors.slice();
        copy[idx] = m;
        monitors = copy;
        changed(m.name, value);
        pending[m.name] = Math.round(value * 100);
        flush();
    }

    function increment(name: string, delta: real): void {
        const cur = valueFor(name);
        if (cur >= 0) {
            set(name, cur + delta);
        } else {
            const internal = monitors.find(m => m.kind === "backlight");
            if (internal)
                set(internal.name, internal.value + delta);
        }
    }

    function focusedName(): string {
        const name = Compositor.focusedMonitor?.name ?? "";
        const m = monitorFor(name);
        if (m && m.value >= 0)
            return name;
        const internal = monitors.find(x => x.kind === "backlight" && x.value >= 0);
        if (internal)
            return internal.name;
        const valid = monitors.find(x => x.value >= 0);
        return valid?.name ?? monitors[0]?.name ?? "";
    }

    function flush(): void {
        for (const name in pending) {
            if (writing[name])
                continue;
            const m = monitorFor(name);
            if (!m)
                continue;
            const pct = pending[name];
            delete pending[name];
            writing[name] = true;
            const proc = writerComp.createObject(root, { name });
            if (m.kind === "ddc") {
                proc.command = ["ddcutil", "setvcp", "10", String(pct), "--bus", String(m.bus), "--noverify", "--sleep-multiplier", ".1"];
            } else if (hasBrightnessctl) {
                proc.command = ["brightnessctl", "-q", "-d", m.device, "set", pct + "%"];
            } else {
                const rawVal = Math.max(1, Math.round((pct / 100) * (m.max || 100)));
                proc.command = ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session", "SetBrightness", "ssu", "backlight", m.device, String(rawVal)];
            }
            proc.running = true;
        }
    }

    Component {
        id: writerComp

        Process {
            property string name

            onExited: {
                delete root.writing[name];
                destroy();
                root.flush();
            }
        }
    }

    function report(msg: string): void {
        console.warn("Brightness:", msg);
        Toast.showWarning("Brightness", msg);
    }

    function _enqueueDdcRead(m): void {
        ddcReadQueue.push({ name: m.name, bus: m.bus });
        _drainDdcQueue();
    }

    function _drainDdcQueue(): void {
        if (ddcReading || ddcReadQueue.length === 0)
            return;
        const job = ddcReadQueue.shift();
        ddcReading = true;
        ddcReader.targetName = job.name;
        ddcReader.command = ["ddcutil", "getvcp", "10", "--bus", String(job.bus), "--terse", "--sleep-multiplier", ".1"];
        ddcReader.running = true;
    }

    Process {
        id: ddcReader

        property string targetName: ""

        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/VCP 10 C (\d+) (\d+)/);
                if (m) {
                    const idx = root.monitors.findIndex(x => x.name === ddcReader.targetName);
                    if (idx >= 0) {
                        const copy = root.monitors.slice();
                        copy[idx] = Object.assign({}, copy[idx], { value: parseInt(m[1]) / (parseInt(m[2]) || 100) });
                        root.monitors = copy;
                    }
                }
            }
        }
        onExited: {
            root.ddcReading = false;
            root._drainDdcQueue();
        }
    }

    // Watch internal backlight sysfs brightness for external changes
    FileView {
        id: sysfsWatcher

        path: root.watchedBacklightPath
        printErrors: false
        watchChanges: path !== ""
        onFileChanged: reload()
        onLoaded: {
            const internal = root.monitors.find(m => m.kind === "backlight");
            if (!internal)
                return;
            const cur = parseInt(text().trim());
            const max = internal.max || 1;
            if (isNaN(cur) || max <= 0)
                return;
            const val = Math.max(0, Math.min(1, cur / max));
            if (Math.abs(val - internal.value) > 0.005) {
                const idx = root.monitors.findIndex(m => m.name === internal.name);
                if (idx >= 0) {
                    const copy = root.monitors.slice();
                    copy[idx] = Object.assign({}, copy[idx], { value: val });
                    root.monitors = copy;
                    if (root.ready && !root.writing[internal.name])
                        root.changed(internal.name, val);
                }
            }
        }
    }

    Process {
        id: backlight

        running: true
        command: ["sh", "-c", "command -v brightnessctl >/dev/null && echo 1 || echo 0; for dev in /sys/class/backlight/*; do [ -r \"$dev/brightness\" ] && [ -r \"$dev/max_brightness\" ] && printf '%s,%s,%s\\n' \"$(basename \"$dev\")\" \"$(cat \"$dev/brightness\")\" \"$(cat \"$dev/max_brightness\")\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.hasBrightnessctl = lines[0]?.trim() === "1";
                const found = [];
                for (let i = 1; i < lines.length; i++) {
                    const f = lines[i].split(",");
                    if (f.length < 3)
                        continue;
                    const cur = parseInt(f[1]);
                    const max = parseInt(f[2]) || 1;
                    if (!isNaN(cur) && max > 0)
                        found.push({ name: "internal", kind: "backlight", device: f[0], max, value: cur / max });
                }
                root.monitors = [...root.monitors.filter(m => m.kind !== "backlight"), ...found];
                if (found.length > 0) {
                    root.watchedBacklightPath = `/sys/class/backlight/${found[0].device}/brightness`;
                    root.watchedMaxPath = `/sys/class/backlight/${found[0].device}/max_brightness`;
                }
                if (Config.brightness.external)
                    detect.running = true;
                else
                    root.ready = true;
            }
        }
    }

    Process {
        id: detect

        command: ["ddcutil", "detect", "--terse"]
        stdout: StdioCollector {
            onStreamFinished: {
                const blocks = text.trim().split(/\n\s*\n/);
                const found = [];
                for (const block of blocks) {
                    if (!block.trim() || /Invalid display|does not support DDC\/CI/i.test(block))
                        continue;
                    const busMatch = block.match(/I2C bus:\s+\/dev\/i2c-(\d+)/);
                    const connMatch = block.match(/DRM[_ ]connector:\s+card\d+-(\S+)/);
                    if (busMatch && connMatch)
                        found.push({ name: connMatch[1], kind: "ddc", bus: parseInt(busMatch[1]), max: 100, value: -1 });
                }
                root.monitors = [...root.monitors.filter(m => m.kind !== "ddc"), ...found];
                root.ready = true;
                for (const m of found)
                    root._enqueueDdcRead(m);
                if (found.length === 0 && root.monitors.length === 0)
                    console.info("Brightness: no controllable displays found");
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (/Permission denied|EACCES/i.test(text))
                    root.report("ddcutil cannot open /dev/i2c-* (permission denied); external brightness disabled");
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && root.monitors.filter(m => m.kind === "ddc").length === 0)
                console.warn("Brightness: ddcutil detect exited with", code);
            root.ready = true;
        }
    }

    IpcHandler {
        target: "brightness"

        function increment(): void {
            root.increment(root.focusedName(), Config.brightness.step / 100);
        }

        function decrement(): void {
            root.increment(root.focusedName(), -Config.brightness.step / 100);
        }

        function set(value: real): void {
            root.set(root.focusedName(), value);
        }

        function get(): real {
            return root.valueFor(root.focusedName());
        }

        function status(): string {
            return `focused=${Compositor.focusedMonitor?.name ?? ""} picked=${root.focusedName()} monitors=${JSON.stringify(root.monitors)}`;
        }
    }
}
