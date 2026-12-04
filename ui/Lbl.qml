import QtQuick
import "../config"

// small uppercase mono label; set `size`, not font.pixelSize, so the
// tracking follows it
Txt {
    property bool strong: false
    property real size: 10

    color: strong ? Tokens.fg : Tokens.mute
    font.family: Tokens.mono
    font.pixelSize: size
    font.capitalization: Font.AllUppercase
    font.letterSpacing: size * Tokens.track
    elide: Text.ElideRight
}
