import QtQuick
import "../config"

// DECODE: glyph noise settles into `target`, left to right. Runs only while
// play() is in progress; a plain change of `target` swaps the text at once.
Txt {
    id: root

    property string target: ""
    property int duration: 360
    property real started: 0
    readonly property string noise: "ABCDEFGHJKLMNPQRSTUVWXYZ0123456789/<>_=+#*"

    function play(next): void {
        if (next !== undefined)
            target = next;
        started = Date.now();
        tick.restart();
        step();
    }

    function step(): void {
        const p = (Date.now() - started) / Tokens.ms(duration);
        if (p >= 1) {
            tick.stop();
            text = target;
            return;
        }
        const chars = [...target];
        const shown = Math.floor(chars.length * Math.min(1, p * 1.25));
        let out = chars.slice(0, shown).join("");
        for (let i = shown; i < Math.min(chars.length, shown + 6); i++)
            out += chars[i] === " " ? " " : chars[i].charCodeAt(0) > 0x2e80 ? "▮" : noise[Math.floor(Math.random() * noise.length)];
        text = out;
    }

    text: target
    onTargetChanged: if (!tick.running) text = target

    Timer {
        id: tick

        interval: 40
        repeat: true
        onTriggered: root.step()
    }
}
