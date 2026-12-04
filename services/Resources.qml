pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    property real cpu: 0
    property real cpuTemp: 0
    property real memUsed: 0
    property real memTotal: 0
    property real swapUsed: 0
    property real swapTotal: 0
    property var gpu: null    // { util, memUsed, memTotal, temp }
    property string gpuKind: ""   // "" (probing) | "nvidia" | "amd" | "none"
    property string amdGpuPath: ""
    property list<var> disks: []   // { mount, used, size }
    property real netRx: 0    // bytes / s
    property real netTx: 0
    property int watchers: 0      // >0 while a consumer is visible -> faster polling

    readonly property real memRatio: memTotal > 0 ? memUsed / memTotal : 0

    function formatSpeed(bps: real): string {
        const b = Math.max(0, bps || 0);
        if (b >= 1073741824)
            return `${(b / 1073741824).toFixed(1)}G`;
        if (b >= 1048576)
            return `${(b / 1048576).toFixed(1)}M`;
        if (b >= 1024)
            return `${Math.round(b / 1024)}K`;
        return `${Math.round(b)}B`;
    }

    function fmtBytes(b: real, decimals: int): string {
        const units = ["B", "K", "M", "G", "T"];
        let i = 0;
        while (b >= 1024 && i < units.length - 1) {
            b /= 1024;
            i++;
        }
        return b.toFixed(i === 0 ? 0 : (decimals ?? 1)) + units[i];
    }

    property var lastCpu: null
    property var lastNet: null
    property real lastNetTime: 0

    FileView {
        id: stat

        path: "/proc/stat"
        onLoaded: {
            const line = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = line[3] + line[4];
            const total = line.reduce((a, b) => a + b, 0);
            if (root.lastCpu) {
                const dt = total - root.lastCpu.total;
                root.cpu = dt > 0 ? 1 - (idle - root.lastCpu.idle) / dt : 0;
            }
            root.lastCpu = { idle, total };
        }
    }

    FileView {
        id: meminfo

        path: "/proc/meminfo"
        onLoaded: {
            const kv = {};
            for (const line of text().split("\n")) {
                const m = line.match(/^(\w+):\s+(\d+)/);
                if (m)
                    kv[m[1]] = parseInt(m[2]) * 1024;
            }
            root.memTotal = kv.MemTotal ?? 0;
            root.memUsed = (kv.MemTotal ?? 0) - (kv.MemAvailable ?? 0);
            root.swapTotal = kv.SwapTotal ?? 0;
            root.swapUsed = (kv.SwapTotal ?? 0) - (kv.SwapFree ?? 0);
        }
    }

    FileView {
        id: netdev

        path: "/proc/net/dev"
        onLoaded: {
            let rx = 0, tx = 0;
            for (const line of text().split("\n").slice(2)) {
                const m = line.trim().match(/^([^:]+):\s*(.*)$/);
                if (!m || m[1] === "lo")
                    continue;
                const f = m[2].trim().split(/\s+/).map(Number);
                rx += f[0];
                tx += f[8];
            }
            const now = Date.now();
            if (root.lastNet && now > root.lastNetTime) {
                const dt = (now - root.lastNetTime) / 1000;
                root.netRx = (rx - root.lastNet.rx) / dt;
                root.netTx = (tx - root.lastNet.tx) / dt;
            }
            root.lastNet = { rx, tx };
            root.lastNetTime = now;
        }
    }

    Timer {
        interval: root.watchers > 0 ? 1000 : Config.resources.interval
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload();
            meminfo.reload();
            netdev.reload();
            if (root.watchers > 0) {
                if (!temp.running)
                    temp.running = true;
                if (!gpuProc.running && root.gpuKind !== "" && root.gpuKind !== "none")
                    gpuProc.running = true;
            }
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!df.running)
                df.running = true;
            if (root.watchers === 0) {
                if (!temp.running)
                    temp.running = true;
                if (!gpuProc.running && root.gpuKind !== "" && root.gpuKind !== "none")
                    gpuProc.running = true;
            }
        }
    }

    Process {
        id: temp

        command: ["sh", "-c", "for d in /sys/class/hwmon/hwmon*; do case $(cat $d/name 2>/dev/null) in k10temp|zenpower|coretemp) cat $d/temp1_input; exit;; esac; done; cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: root.cpuTemp = (parseInt(text) || 0) / 1000
        }
    }

    Process {
        id: gpuProbe

        running: true
        command: ["sh", "-c", "if command -v nvidia-smi >/dev/null 2>&1; then echo nvidia; exit 0; fi; for d in /sys/class/drm/card*/device; do if [ -r \"$d/gpu_busy_percent\" ]; then echo \"amd:$d\"; exit 0; fi; done; echo none"]
        stdout: StdioCollector {
            onStreamFinished: {
                const res = text.trim();
                if (res === "nvidia") {
                    root.gpuKind = "nvidia";
                    gpuProc.running = true;
                } else if (res.startsWith("amd:")) {
                    root.gpuKind = "amd";
                    root.amdGpuPath = res.slice(4);
                    gpuProc.running = true;
                } else {
                    root.gpuKind = "none";
                    root.gpu = null;
                }
            }
        }
    }

    Process {
        id: gpuProc

        command: root.gpuKind === "nvidia"
            ? ["nvidia-smi", "--query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu", "--format=csv,noheader,nounits"]
            : ["sh", "-c", "d=\"$1\"; u=$(cat \"$d/gpu_busy_percent\" 2>/dev/null || echo 0); vu=$(cat \"$d/mem_info_vram_used\" 2>/dev/null || echo 0); vt=$(cat \"$d/mem_info_vram_total\" 2>/dev/null || echo 0); t=$(cat \"$d\"/hwmon/hwmon*/temp1_input 2>/dev/null | head -1); echo \"$u,$vu,$vt,${t:-0}\"", "_", root.amdGpuPath]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",").map(s => parseFloat(s));
                if (root.gpuKind === "nvidia" && f.length >= 4 && !isNaN(f[0])) {
                    root.gpu = { util: f[0] / 100, memUsed: f[1] * 1048576, memTotal: f[2] * 1048576, temp: f[3] };
                } else if (root.gpuKind === "amd" && f.length >= 4 && !isNaN(f[0])) {
                    root.gpu = { util: f[0] / 100, memUsed: f[1] || 0, memTotal: f[2] || 0, temp: (f[3] || 0) / 1000 };
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && root.gpuKind === "nvidia")
                root.gpuKind = "none";
        }
    }

    Process {
        id: df

        command: ["df", "-B1", "--output=target,used,size", "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs", "-x", "overlay", "-x", "squashfs"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of text.split("\n").slice(1)) {
                    const f = line.trim().split(/\s+/);
                    if (f.length < 3 || f[0].startsWith("/boot") || f[0].startsWith("/run"))
                        continue;
                    out.push({ mount: f[0], used: parseFloat(f[1]), size: parseFloat(f[2]) });
                }
                root.disks = out;
            }
        }
    }
}
