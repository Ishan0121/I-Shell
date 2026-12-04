import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../../config"
import "../../services"

// Session lock. Each output is captured first, so the lock opens on the
// desktop as it was and two doors close over it; unlocking runs the same in
// reverse and ends on that frame. Only a PAM success unlocks. Hyprland keeps
// the session locked if the shell goes away; a marker in XDG_RUNTIME_DIR
// lets the next shell take the lock back over (allow_session_lock_restore).
Scope {
    id: root

    property string phase: "idle"   // idle | capturing | closing | ready | verifying | denied | opening
    property string buffer: ""
    property int attempts: 0
    property date lockedAt: new Date()
    property string primary: ""
    property string message: ""
    property real doors: 0   // 0 open → 1 shut
    property real seam: 0
    property real ui: 0
    readonly property string shots: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/i-shell/lock`
    readonly property bool active: lock.locked

    function shot(name: string): string {
        return `${shots}/${name}.ppm`;
    }

    function engage(): void {
        if (lock.locked || phase === "capturing")
            return;
        phase = "capturing";
        attempts = 0;
        buffer = "";
        message = "";
        lockedAt = new Date();
        primary = Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        capture.running = true;
        captureTimeout.restart();
    }

    function seal(): void {
        if (lock.locked)
            return;
        captureTimeout.stop();
        capture.running = false;   // an output without frames keeps grim waiting forever
        lock.locked = true;
        phase = "closing";
        doors = 0;
        seam = 0;
        ui = 0;
        closeAnim.restart();
    }

    // a lock that outlived its shell (reload, crash, the restart after
    // suspend): take it over with the doors already shut
    function resume(): void {
        if (lock.locked)
            return;
        lockedAt = new Date();
        primary = Compositor.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        doors = 1;
        seam = 1;
        ui = 1;
        phase = "ready";
        lock.locked = true;
    }

    function type(text: string): void {
        if (phase !== "ready" || buffer.length >= 256)
            return;
        buffer += text;
    }

    function erase(all: bool): void {
        if (phase !== "ready")
            return;
        buffer = all ? "" : buffer.slice(0, -1);
    }

    // an empty key is never sent: it would only count against pam_faillock
    function submit(): void {
        if (phase !== "ready")
            return;
        if (buffer === "") {
            message = "EMPTY KEY · NOT SENT";
            return;
        }
        phase = "verifying";
        message = "";
        if (!pam.start()) {
            buffer = "";
            denied("PAM COULD NOT START");
        }
    }

    function denied(why: string): void {
        attempts++;
        message = why;
        phase = "denied";
        recover.restart();
    }

    function granted(): void {
        phase = "opening";
        openAnim.restart();
    }

    function finish(): void {
        lock.locked = false;
        phase = "idle";
        doors = 0;
        ui = 0;
        seam = 0;
        cleanup.running = true;
    }

    // present while locked; outlives the process, not the boot
    FileView {
        path: `${root.shots}/locked`
        printErrors: false
        onLoaded: root.resume()
    }

    WlSessionLock {
        id: lock

        locked: false
        surface: Component {
            LockSurface {
                lock: root
            }
        }
    }

    PamContext {
        id: pam

        config: Config.lock.pam
        configDirectory: Config.lock.pamDir || "/etc/pam.d"
        onResponseRequiredChanged: {
            if (responseRequired) {
                respond(root.buffer);
                root.buffer = "";
            }
        }
        onCompleted: result => {
            root.buffer = "";
            if (result === PamResult.Success)
                root.granted();
            else
                root.denied(result === PamResult.MaxTries ? "TOO MANY ATTEMPTS · FAILLOCK" : "AUTHORIZATION KEY REJECTED");
        }
        onError: err => {
            root.buffer = "";
            root.denied("PAM ERROR · " + PamError.toString(err).toUpperCase());
        }
    }

    // grab every output before the lock surface covers it
    Process {
        id: capture

        command: ["sh", "-c", 'mkdir -p "$1" && cd "$1" && : > locked && shift && for o; do { grim -t ppm -o "$o" "$o.ppm.tmp" 2>/dev/null && mv "$o.ppm.tmp" "$o.ppm"; } & done; wait', "sh", root.shots, ...Array.from(Quickshell.screens).map(s => s.name)]
        onExited: root.seal()
    }

    // a stuck capture never delays the lock
    Timer {
        id: captureTimeout

        interval: 900
        onTriggered: root.seal()
    }

    Process {
        id: cleanup

        command: ["sh", "-c", 'rm -f "$1"/*.ppm "$1"/locked', "sh", root.shots]
    }

    Timer {
        id: recover

        interval: 2400
        onTriggered: {
            if (root.phase === "denied")
                root.phase = "ready";
        }
    }

    SequentialAnimation {
        id: closeAnim

        NumberAnimation {
            target: root
            property: "doors"
            to: 1
            duration: Tokens.ms(480)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.7, 0, 0.2, 1, 1, 1]
        }
        NumberAnimation {
            target: root
            property: "seam"
            to: 1
            duration: Tokens.ms(260)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.ease
        }
        ScriptAction {
            script: root.phase = "ready"
        }
        NumberAnimation {
            target: root
            property: "ui"
            to: 1
            duration: Tokens.ms(420)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.ease
        }
    }

    SequentialAnimation {
        id: openAnim

        PauseAnimation {
            duration: Tokens.ms(380)
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "ui"
                to: 0
                duration: Tokens.ms(160)
            }
            NumberAnimation {
                target: root
                property: "seam"
                to: 0
                duration: Tokens.ms(160)
            }
        }
        NumberAnimation {
            target: root
            property: "doors"
            to: 0
            duration: Tokens.ms(520)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.7, 0, 0.2, 1, 1, 1]
        }
        ScriptAction {
            script: root.finish()
        }
    }

    Connections {
        target: Session

        function onLockRequested(): void {
            root.engage();
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            root.engage();
        }

        function isLocked(): bool {
            return root.phase !== "idle";
        }
    }
}
