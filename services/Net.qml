pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root

    readonly property list<var> wifiRadios: Networking.devices.values.filter(d => d.type === DeviceType.Wifi)
    // the radio NetworkManager drives, a connected one first; unmanaged radios (owly's) don't count
    readonly property var wifi: wifiRadios.find(d => d.nmManaged && d.connected) ?? wifiRadios.find(d => d.nmManaged) ?? wifiRadios[0] ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? Networking.devices.values.find(d => d.type === DeviceType.Wired && d.hasLink) ?? Networking.devices.values.find(d => d.type === DeviceType.Wired) ?? null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wiredConnected: wired?.connected ?? false
    readonly property var activeWifi: wifiRadios.map(r => r.networks.values.find(n => n.connected)).find(n => n) ?? null
    readonly property bool connected: wiredConnected || activeWifi !== null
    property bool scanning: false
    property var addresses: ({})   // device name -> IPv4
    property var nmWifiList: []    // fallback AP list from nmcli so connected radios never hide other APs

    // strongest entry per SSID across all managed Wi-Fi radios + nmcli, connected first
    readonly property list<var> wifiNetworks: {
        const managed = wifiRadios.filter(d => d.nmManaged);
        const radios = managed.length > 0 ? managed : wifiRadios;
        const seen = {};
        const out = [];
        for (const r of radios) {
            for (const n of r.networks.values) {
                if (!n.name)
                    continue;
                const prev = seen[n.name];
                if (prev === undefined) {
                    seen[n.name] = out.length;
                    out.push(n);
                } else if (n.connected || (!out[prev].connected && n.signalStrength > out[prev].signalStrength)) {
                    out[prev] = n;
                }
            }
        }
        for (const nm of nmWifiList) {
            if (!nm.name || seen[nm.name] !== undefined)
                continue;
            seen[nm.name] = out.length;
            out.push(nm);
        }
        return out.sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength));
    }

    function signalIcon(strength: real): string {
        if (strength > 0.75)
            return "network_wifi";
        if (strength > 0.5)
            return "network_wifi_3_bar";
        if (strength > 0.25)
            return "network_wifi_2_bar";
        return "network_wifi_1_bar";
    }

    function secured(net): bool {
        return net && net.security !== WifiSecurityType.Open;
    }

    function refreshAddresses(): void {
        if (!addr.running)
            addr.running = true;
    }

    function addressOf(dev): string {
        if (!dev)
            return "";
        return addresses[dev.name] ?? dev.address ?? "";
    }

    Process {
        id: addr

        command: ["nmcli", "-t", "-f", "GENERAL.DEVICE,IP4.ADDRESS", "device", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                let dev = "";
                for (const line of text.split("\n")) {
                    if (line.startsWith("GENERAL.DEVICE:"))
                        dev = line.slice(15);
                    else if (line.startsWith("IP4.ADDRESS[1]:") && dev)
                        out[dev] = line.slice(15).split("/")[0];
                }
                root.addresses = out;
            }
        }
    }

    Component.onCompleted: {
        refreshAddresses();
        nmWifiProc.running = true;
    }

    Timer {
        interval: 4000
        repeat: true
        running: root.scanning && root.wifiEnabled
        onTriggered: {
            if (!nmWifiProc.running)
                nmWifiProc.running = true;
        }
    }

    Process {
        id: nmWifiProc

        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {};
                const out = [];
                for (const line of text.split("\n")) {
                    if (!line.trim())
                        continue;
                    // Split unescaped colons (nmcli escapes literal ':' as '\:')
                    const parts = line.split(/(?<!\\):/);
                    if (parts.length < 4)
                        continue;
                    const inUse = parts[0].trim() === "*";
                    const ssid = parts[1].replace(/\\:/g, ":").trim();
                    const sig = Math.max(0, Math.min(1, (parseInt(parts[2]) || 0) / 100));
                    const secStr = parts[3].trim();
                    if (!ssid)
                        continue;
                    const sec = (!secStr || secStr === "--") ? WifiSecurityType.Open : (secStr.includes("WPA3") ? WifiSecurityType.Wpa3 : WifiSecurityType.Wpa2);
                    const prev = seen[ssid];
                    if (prev === undefined) {
                        seen[ssid] = out.length;
                        out.push({
                            name: ssid,
                            signalStrength: sig,
                            connected: inUse,
                            known: false,
                            stateChanging: false,
                            security: sec,
                            connect: () => Quickshell.execDetached(["nmcli", "device", "wifi", "connect", ssid]),
                            disconnect: () => Quickshell.execDetached(["nmcli", "connection", "down", ssid]),
                            forget: () => Quickshell.execDetached(["nmcli", "connection", "delete", ssid])
                        });
                    } else if (inUse || (!out[prev].connected && sig > out[prev].signalStrength)) {
                        out[prev].connected = out[prev].connected || inUse;
                        out[prev].signalStrength = Math.max(out[prev].signalStrength, sig);
                    }
                }
                root.nmWifiList = out;
            }
        }
    }

    Process {
        id: rescanProc

        command: ["nmcli", "device", "wifi", "rescan"]
        onExited: {
            if (!nmWifiProc.running)
                nmWifiProc.running = true;
        }
    }

    function setScanning(on: bool): void {
        for (const r of wifiRadios)
            r.scannerEnabled = on;
        if (on && wifiEnabled) {
            if (!nmWifiProc.running)
                nmWifiProc.running = true;
            if (!rescanProc.running)
                rescanProc.running = true;
        }
        scanning = on;
    }

    IpcHandler {
        target: "net"

        function toggleWifi(): void {
            if (!Networking.wifiEnabled && !root.wifi) {
                Toast.showWarning("Wi-Fi", "No Wi-Fi adapter found");
                return;
            }
            const next = !Networking.wifiEnabled;
            Networking.wifiEnabled = next;
            Toast.showNotice("Wi-Fi", next ? "Enabled" : "Disabled", next ? "wifi" : "wifi_off");
        }
    }

    IpcHandler {
        target: "bluetooth"

        function toggle(): void {
            const adapter = Bluetooth.defaultAdapter;
            if (!adapter) {
                Toast.showWarning("Bluetooth", "No Bluetooth adapter found");
                return;
            }
            const next = !adapter.enabled;
            adapter.enabled = next;
            Toast.showNotice("Bluetooth", next ? "Enabled" : "Disabled", next ? "bluetooth" : "bluetooth_disabled");
        }
    }
}
