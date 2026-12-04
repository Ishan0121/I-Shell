import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../config"
import "../../services"
import "../../components"

ColumnLayout {
    id: root

    property real now: Date.now() / 1000
    property bool trustedOpen: false
    readonly property list<var> recentShown: AirDrop.recent.slice(0, 5)
    readonly property var outgoing: AirDrop.outgoing
    readonly property bool choosing: outgoing !== null && ["choosing", "failed", "declined"].includes(outgoing.status)
    readonly property list<var> targets: {
        if (!choosing)
            return [];
        const found = outgoing.targets.map(t => ({ to: t.instance, name: t.name, last: t.name === AirDrop.lastTarget }));
        if (AirDrop.lastTarget !== "" && !found.some(t => t.last))
            found.unshift({ to: AirDrop.lastTarget, name: AirDrop.lastTarget, last: true, missing: true });
        return found.sort((a, b) => b.last - a.last);
    }

    width: Config.popouts.width
    spacing: 6

    Timer {
        running: root.visible && AirDrop.pending.length > 0
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = Date.now() / 1000
    }

    function status(): string {
        if (!AirDrop.enabled)
            return "Off: iPhones don't see this computer";
        if (AirDrop.radioState === "up" && AirDrop.receiving)
            return `Visible as ${AirDrop.plain(AirDrop.name)} to iPhones set to Everyone`;
        if (AirDrop.radioState === "starting")
            return "Starting the radio…";
        return AirDrop.radioError !== "" ? `Radio down: ${AirDrop.plain(AirDrop.radioError)}` : "Radio down";
    }

    function sendStatus(): string {
        const o = outgoing;
        const to = AirDrop.plain(o.to ?? "");
        switch (o.status) {
        case "choosing":
            if (AirDrop.radioState !== "up")
                return AirDrop.radioState === "down" && AirDrop.radioError !== "" ? `Radio down: ${AirDrop.plain(AirDrop.radioError)}` : "Starting the radio…";
            if (o.browsing)
                return "Looking for devices… The iPhone must be unlocked, with AirDrop set to Everyone for 10 Minutes.";
            return o.targets.length > 0 ? "Pick a device" : "No device answered. Retry once the iPhone is unlocked and set to Everyone.";
        case "looking":
            return `Asking ${to}…`;
        case "sending":
            return o.total > 0 ? `Sending to ${to}: ${Math.floor(o.sent * 100 / o.total)}%` : `Sending to ${to}…`;
        case "delivered":
            return `Delivered to ${to}`;
        case "declined":
            return `${to} declined`;
        default:
            return `Failed: ${AirDrop.plain(o.error ?? "")}`;
        }
    }

    function offerText(offer): string {
        if (offer.kind === "urls")
            return AirDrop.plain(offer.urls.join(", "));
        const names = offer.files.map(f => AirDrop.plain(f.name));
        return names.length === 1 ? names[0] : `${names.length} files: ${names.join(", ")}`;
    }

    function baseName(path: string): string {
        return path.slice(path.lastIndexOf("/") + 1);
    }

    function recentIcon(kind: string): string {
        return ({ files: "draft", text: "content_paste", urls: "link", failed: "error", expired: "timer_off" })[kind] ?? "info";
    }

    function recentTitle(entry): string {
        switch (entry.kind) {
        case "files":
            return baseName(entry.detail[0] ?? "") + (entry.detail.length > 1 ? ` +${entry.detail.length - 1}` : "");
        case "text":
        case "urls":
            return AirDrop.plain(entry.detail[0] ?? "");
        case "failed":
            return "Transfer failed";
        default:
            return "Request not answered";
        }
    }

    function ago(time: real): string {
        const s = Math.max(0, Math.floor(Date.now() / 1000 - time));
        if (s < 60)
            return "just now";
        if (s < 3600)
            return `${Math.floor(s / 60)} min ago`;
        if (s < 86400)
            return `${Math.floor(s / 3600)} h ago`;
        return `${Math.floor(s / 86400)} d ago`;
    }

    function openRecent(entry): void {
        if (entry.kind === "files")
            Quickshell.execDetached(["app2unit-open-service", "--", entry.detail.length === 1 ? entry.detail[0] : entry.detail[0].slice(0, entry.detail[0].lastIndexOf("/"))]);
        else if (entry.kind === "urls" && /^https?:\/\//i.test(entry.detail[0] ?? ""))
            Quickshell.execDetached(["app2unit-open-service", "--", entry.detail[0]]);
    }

    SectionLabel {
        visible: root.outgoing !== null
        text: "Send"

        IconButton {
            visible: root.choosing && !(root.outgoing?.browsing ?? true)
            icon: "refresh"
            size: 26
            iconSize: Config.iconSize - 5
            onClicked: AirDrop.browse()
        }

        IconButton {
            icon: "close"
            size: 26
            iconSize: Config.iconSize - 5
            onClicked: AirDrop.cancel()
        }
    }

    StyledText {
        Layout.fillWidth: true
        visible: root.outgoing !== null
        text: AirDrop.plain(root.outgoing?.summary ?? "")
        font.weight: Font.DemiBold
    }

    StyledText {
        Layout.fillWidth: true
        visible: root.outgoing !== null
        text: root.outgoing !== null ? root.sendStatus() : ""
        color: Colours.surfaceVariantText
        font.pixelSize: Config.fontSize - 2
        wrapMode: Text.Wrap
    }

    Repeater {
        model: root.targets

        delegate: ListItem {
            required property var modelData

            Layout.fillWidth: true
            icon: "smartphone"
            title: AirDrop.plain(modelData.name)
            subtitle: modelData.missing ? "Last used · not found yet" : modelData.last ? "Last used" : ""
            onClicked: AirDrop.sendTo(modelData.to)
        }
    }

    SectionLabel {
        text: "AirDrop"

        Toggle {
            checked: AirDrop.enabled
            onToggled: v => AirDrop.setEnabled(v)
        }
    }

    StyledText {
        Layout.fillWidth: true
        text: root.status()
        color: Colours.surfaceVariantText
        font.pixelSize: Config.fontSize - 2
        wrapMode: Text.Wrap
    }

    Repeater {
        model: AirDrop.pending

        delegate: ListItem {
            id: request

            required property var modelData

            Layout.fillWidth: true
            active: true
            icon: "smartphone"
            title: AirDrop.plain(modelData.sender) + (modelData.verified ? "" : " · unverified")
            subtitle: `${root.offerText(modelData.offer)} · ${Math.max(0, Math.ceil(modelData.expires - root.now))} s`

            IconButton {
                icon: "check"
                size: 26
                iconSize: Config.iconSize - 5
                onClicked: AirDrop.answer(request.modelData.id, "once")
            }

            IconButton {
                visible: request.modelData.verified
                icon: "verified_user"
                size: 26
                iconSize: Config.iconSize - 5
                onClicked: AirDrop.answer(request.modelData.id, "always")
            }

            IconButton {
                icon: "close"
                size: 26
                iconSize: Config.iconSize - 5
                onClicked: AirDrop.answer(request.modelData.id, "decline")
            }
        }
    }

    SectionLabel {
        visible: root.recentShown.length > 0
        text: "Recent"
    }

    Repeater {
        model: root.recentShown

        delegate: ListItem {
            required property var modelData

            Layout.fillWidth: true
            icon: root.recentIcon(modelData.kind)
            title: root.recentTitle(modelData)
            subtitle: `${AirDrop.plain(modelData.sender)} · ${root.ago(modelData.time)}`
            onClicked: root.openRecent(modelData)
        }
    }

    DisclosureRow {
        visible: AirDrop.trusted.length > 0
        icon: "verified_user"
        title: "Always accepted"
        detail: `${AirDrop.trusted.length}`
        open: root.trustedOpen
        onClicked: root.trustedOpen = !root.trustedOpen
    }

    Collapsible {
        open: root.trustedOpen && AirDrop.trusted.length > 0

        Repeater {
            model: AirDrop.trusted

            delegate: ListItem {
                id: trustedRow

                required property var modelData

                Layout.fillWidth: true
                icon: "smartphone"
                title: AirDrop.plain(modelData.name)
                subtitle: "Accepted without asking"

                IconButton {
                    icon: "delete"
                    size: 26
                    iconSize: Config.iconSize - 5
                    onClicked: AirDrop.forget(trustedRow.modelData.account)
                }
            }
        }
    }
}
