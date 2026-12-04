pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// LocalSend v2 LAN discovery, file/text sender, and built-in HTTP receiver.
Singleton {
    id: root

    property bool open: false
    property string targetScreen: ""
    property bool scanning: false
    property bool serving: false
    property string localIp: ""
    property var peers: []            // [{ ip, port, protocol, alias, deviceModel, deviceType }]
    property var selectedPeer: null
    property var history: []          // [{ dir: "in"|"out", label, detail, time }]
    property bool busy: false
    property string browseDir: Quickshell.env("HOME") || "/"
    property var browseEntries: []    // [{ name, path, isDir, size }]
    property var selectedFiles: []    // [path, ...]

    readonly property string aliasName: Config.transfer.deviceName || Sys.host || "I-Shell"
    readonly property string downloadDir: Config.transfer.downloadDir || "~/Downloads"
    readonly property int port: Config.transfer.port || 53317
    readonly property string bridgePath: `${Quickshell.shellDir}/bin/localsend-bridge.py`

    function toggle(screenName = ""): void {
        if (open) {
            open = false;
        } else {
            Requests.closeOverlays("localsend");
            targetScreen = screenName || (Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "");
            open = true;
            scan();
            browse(browseDir);
        }
    }

    function show(screenName = ""): void {
        if (!open)
            toggle(screenName);
    }

    function hide(): void {
        open = false;
    }

    function scan(): void {
        if (discoverProc.running)
            return;
        scanning = true;
        discoverProc.command = ["python3", bridgePath, "discover", String(port)];
        discoverProc.running = true;
    }

    function startServer(): void {
        if (serveProc.running)
            return;
        serveProc.command = ["python3", bridgePath, "serve", aliasName, downloadDir, String(port)];
        serveProc.running = true;
    }

    function stopServer(): void {
        serveProc.running = false;
        serving = false;
    }

    function toggleServer(): void {
        if (serving || serveProc.running)
            stopServer();
        else
            startServer();
    }

    function sendText(text: string): void {
        const peer = selectedPeer ?? peers[0] ?? null;
        if (!peer) {
            Toast.showWarning("LocalSend", "No target device selected");
            return;
        }
        const msg = (text || "").trim();
        if (!msg)
            return;
        busy = true;
        sendProc.summary = `Text → ${peer.alias}`;
        sendProc.command = ["python3", bridgePath, "send-text", peer.ip, String(peer.port), peer.protocol || "https", aliasName, msg];
        sendProc.running = true;
    }

    function browse(dir = browseDir): void {
        const target = (dir || Quickshell.env("HOME") || "/").replace(/^~/, Quickshell.env("HOME") || "");
        browseDir = target;
        const q = target.replace(/'/g, "'\\''");
        const py = [
            "import json, os, sys",
            "d = sys.argv[1]",
            "out = []",
            "try:",
            "    for e in sorted(os.scandir(d), key=lambda x: (not x.is_dir(), x.name.lower())):",
            "        if e.name.startswith('.'): continue",
            "        is_d = e.is_dir()",
            "        sz = 0 if is_d else (e.stat().st_size if os.path.exists(e.path) else 0)",
            "        out.append({'name': e.name, 'path': e.path, 'isDir': is_d, 'size': sz})",
            "except Exception: pass",
            "print(json.dumps(out[:120]))"
        ].join("\n");
        browseProc.command = ["python3", "-c", py, target];
        browseProc.running = true;
    }

    function goUp(): void {
        const clean = browseDir.replace(/\/+$/, "");
        if (!clean || clean === "/")
            return;
        const idx = clean.lastIndexOf("/");
        browse(idx > 0 ? clean.slice(0, idx) : "/");
    }

    function toggleFile(path: string): void {
        const cur = selectedFiles.slice();
        const i = cur.indexOf(path);
        if (i >= 0)
            cur.splice(i, 1);
        else
            cur.push(path);
        selectedFiles = cur;
    }

    function sendSelected(): void {
        if (selectedFiles.length === 0)
            return;
        for (const p of selectedFiles)
            sendFile(p);
        selectedFiles = [];
    }

    function pickAndSendFile(): void {
        if (selectedFiles.length > 0) {
            sendSelected();
            return;
        }
        const peer = selectedPeer ?? peers[0] ?? null;
        if (!peer) {
            Toast.showWarning("LocalSend", "No target device selected");
            return;
        }
        if (!filePickProc.running)
            filePickProc.running = true;
    }

    function sendFile(path: string): void {
        const peer = selectedPeer ?? peers[0] ?? null;
        if (!peer || !path)
            return;
        busy = true;
        const name = path.split("/").pop() || path;
        sendProc.summary = `${name} → ${peer.alias}`;
        sendProc.command = ["python3", bridgePath, "send-file", peer.ip, String(peer.port), peer.protocol || "https", aliasName, path];
        sendProc.running = true;
    }

    function _pushHistory(dir: string, label: string, detail: string): void {
        const entry = { dir, label, detail, time: Qt.formatTime(new Date(), "HH:mm") };
        history = [entry, ...history].slice(0, 20);
    }

    Component.onCompleted: {
        if (Config.transfer.provider === "localsend")
            startServer();
    }

    Process {
        id: browseProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text.trim() || "[]");
                    root.browseEntries = Array.isArray(list) ? list : [];
                } catch (e) {
                    root.browseEntries = [];
                }
            }
        }
    }

    Process {
        id: discoverProc

        stdout: StdioCollector {
            onStreamFinished: {
                root.scanning = false;
                try {
                    const list = JSON.parse(text.trim() || "[]");
                    root.peers = Array.isArray(list) ? list : [];
                    if (root.peers.length > 0 && (!root.selectedPeer || !root.peers.some(p => p.ip === root.selectedPeer.ip)))
                        root.selectedPeer = root.peers[0];
                } catch (e) {
                    root.peers = [];
                }
            }
        }
        onExited: root.scanning = false
    }

    Process {
        id: sendProc

        property string summary: ""

        onExited: (code, status) => {
            root.busy = false;
            if (code === 0) {
                root._pushHistory("out", summary, "Delivered");
                Toast.showNotice("LocalSend", summary, "send");
            } else {
                root._pushHistory("err", summary, "Failed");
                Toast.showWarning("LocalSend", `Failed: ${summary}`);
            }
        }
    }

    Process {
        id: filePickProc

        command: ["sh", "-c", "command -v zenity >/dev/null 2>&1 && zenity --file-selection --title='Send File via LocalSend' || (command -v kdialog >/dev/null 2>&1 && kdialog --getopenfilename \"$HOME\")"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p)
                    root.sendFile(p);
            }
        }
    }

    Process {
        id: serveProc

        stdout: SplitParser {
            onRead: line => {
                try {
                    const ev = JSON.parse(line);
                    if (ev.event === "ready") {
                        root.serving = true;
                        root.localIp = ev.ip || "";
                    } else if (ev.event === "file") {
                        root._pushHistory("in", `${ev.name} ← ${ev.sender}`, ev.path);
                        Toast.showNotice("LocalSend Received", `${ev.name} from ${ev.sender}`, "download");
                    } else if (ev.event === "text") {
                        Quickshell.execDetached(["wl-copy", "--", ev.text || ""]);
                        root._pushHistory("in", `Text ← ${ev.sender}`, (ev.text || "").slice(0, 60));
                        Toast.showNotice("LocalSend Clipboard", `Copied text from ${ev.sender}`, "content_paste");
                    }
                } catch (e) {}
            }
        }
        onExited: root.serving = false
    }

    IpcHandler {
        target: "localsend"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.show();
        }

        function close(): void {
            root.hide();
        }

        function scan(): void {
            root.scan();
        }
    }
}
