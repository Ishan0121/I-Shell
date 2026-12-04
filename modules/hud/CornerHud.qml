import QtQuick
import Quickshell
import "../../config"

// Switches live between the two Corner HUD designs based on Config.hud.style.
Scope {
    id: root

    required property ShellScreen screen

    Loader {
        source: (Config.hud.style || "minimal") === "gauge" ? "CornerHudGauge.qml" : "CornerHudMinimal.qml"
        onLoaded: {
            if (item) {
                item.targetScreen = root.screen;
                item.screen = root.screen;
            }
        }
    }
}
