pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// airdropd (tools/airdropd) over its socket: one connection streams the
// daemon's state, the other carries commands. A daemon that never answered
// (AirDrop not set up) is given up on after a couple of minutes, and nothing
// shows; one that went away is retried for good. airdropd calls
// `qs ipc call airdrop reconnect` whenever it starts.
Singleton {
    id: root

    readonly property string socketPath: `${Quickshell.env("XDG_RUNTIME_DIR")}/airdropd.sock`
    property var state: null
    property int retryDelay: 2000
    property bool everConnected: false

    readonly property bool available: watch.connected && state !== null
    readonly property bool enabled: state?.enabled ?? false
    readonly property bool receiving: state?.receiving ?? false
    readonly property string radioState: state?.radio?.state ?? "down"
    readonly property string radioError: state?.radio?.error ?? ""
    readonly property string name: state?.name ?? ""
    readonly property list<var> pending: state?.pending ?? []
    readonly property list<var> trusted: state?.trusted ?? []
    readonly property list<var> recent: state?.recent ?? []
    readonly property var outgoing: state?.outgoing ?? null
    readonly property string lastTarget: state?.lastTarget ?? ""

    function setEnabled(on: bool): void {
        send({ cmd: "set-enabled", enabled: on });
    }

    function answer(id: int, how: string): void {
        send({ cmd: "answer", id: id, answer: how });
    }

    function forget(account: string): void {
        send({ cmd: "forget", account: account });
    }

    function sendTo(to: string): void {
        send({ cmd: "send", to: to });
    }

    function browse(): void {
        send({ cmd: "browse" });
    }

    function cancel(): void {
        send({ cmd: "cancel" });
    }

    function shareClip(line: string): void {
        Quickshell.execDetached(["airdrop", "cliphist", line]);
    }

    function reconnect(): void {
        retryDelay = 2000;
        for (const s of [watch, control]) {
            if (!s.connected) {
                s.connected = false;
                s.connected = true;
            }
        }
    }

    function send(command): void {
        if (!control.connected) {
            console.warn("AirDrop: airdropd isn't running");
            return;
        }
        control.write(JSON.stringify(command) + "\n");
        control.flush();
    }

    // sender-chosen names must not render as rich text
    function plain(text: string): string {
        return (text ?? "").replace(/</g, "‹").replace(/>/g, "›");
    }

    Component.onCompleted: sockProbe.running = true

    Process {
        id: sockProbe

        command: ["sh", "-c", "[ -S \"$1\" ] && echo 1 || echo 0", "_", root.socketPath]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "1") {
                    watch.connected = true;
                    control.connected = true;
                }
            }
        }
    }

    Socket {
        id: watch

        path: root.socketPath
        connected: false
        parser: SplitParser {
            onRead: line => {
                try {
                    root.state = JSON.parse(line);
                } catch (e) {
                    console.warn("AirDrop: bad state line", e);
                }
            }
        }
        onConnectedChanged: {
            if (connected) {
                root.everConnected = true;
                root.retryDelay = 2000;
                write('{"cmd":"watch"}\n');
                flush();
            } else {
                root.state = null;
                retry.start();
            }
        }
        onError: retry.start()
    }

    Socket {
        id: control

        path: root.socketPath
        connected: false
        parser: SplitParser {
            onRead: line => {
                const reply = JSON.parse(line);
                if (reply.ok === false)
                    console.warn("AirDrop:", reply.error);
            }
        }
        onConnectedChanged: {
            if (!connected)
                retry.start();
        }
        onError: retry.start()
    }

    IpcHandler {
        target: "airdrop"

        function reconnect(): void {
            root.reconnect();
        }
    }

    Timer {
        id: retry

        interval: root.retryDelay
        onTriggered: {
            if (!root.everConnected && root.retryDelay >= 64000)
                return;
            const delay = Math.min(root.everConnected ? 60000 : 64000, root.retryDelay * 2);
            root.reconnect();
            root.retryDelay = delay;
        }
    }
}
