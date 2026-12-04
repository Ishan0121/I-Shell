import QtQuick

// The workspace a monitor shows, held over brief null transitions during
// output/workspace refreshes.
QtObject {
    required property var monitor
    readonly property var live: monitor?.activeWorkspace ?? null
    property var workspace: live
    readonly property string name: workspace?.name ?? ""
    readonly property int id: {
        const raw = workspace?.id;
        if (raw === undefined || raw === null || raw === "")
            return -1;
        const n = Number(raw);
        if (!isNaN(n))
            return Math.trunc(n);
        const tail = parseInt(String(raw).replace(/^.*:/, ""), 10);
        return isNaN(tail) ? -1 : tail;
    }

    onLiveChanged: if (live) workspace = live
}
