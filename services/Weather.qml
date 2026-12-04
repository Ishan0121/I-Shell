pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lightweight weather service via wttr.in (refreshed every 30 minutes).
Singleton {
    id: root

    property bool ready: false
    property string tempC: ""
    property string feelsLikeC: ""
    property string condition: ""
    property string city: ""
    property string icon: "partly_cloudy_day"
    property string sunrise: ""
    property string sunset: ""

    function refresh(): void {
        if (!proc.running)
            proc.running = true;
    }

    function iconFor(desc: string): string {
        const d = (desc || "").toLowerCase();
        if (d.includes("thunder") || d.includes("storm"))
            return "thunderstorm";
        if (d.includes("snow") || d.includes("blizzard") || d.includes("sleet"))
            return "weather_snowy";
        if (d.includes("rain") || d.includes("shower") || d.includes("drizzle"))
            return "rainy";
        if (d.includes("fog") || d.includes("mist") || d.includes("haze"))
            return "foggy";
        if (d.includes("overcast") || d.includes("cloudy"))
            return "cloud";
        if (d.includes("partly"))
            return "partly_cloudy_day";
        if (d.includes("clear") || d.includes("sunny"))
            return "wb_sunny";
        return "partly_cloudy_day";
    }

    Timer {
        interval: 1800000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: proc

        command: ["curl", "-fsSL", "--max-time", "6", "https://wttr.in/?format=j1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const cur = data?.current_condition?.[0];
                    const area = data?.nearest_area?.[0];
                    const astro = data?.weather?.[0]?.astronomy?.[0];
                    if (astro) {
                        root.sunrise = astro.sunrise ?? "";
                        root.sunset = astro.sunset ?? "";
                    }
                    if (cur) {
                        root.tempC = cur.temp_C ?? "";
                        root.feelsLikeC = cur.FeelsLikeC ?? "";
                        root.condition = cur.weatherDesc?.[0]?.value ?? "";
                        root.city = area?.areaName?.[0]?.value ?? "";
                        root.icon = root.iconFor(root.condition);
                        root.ready = true;
                    }
                } catch (e) {}
            }
        }
    }
}
