pragma Singleton

import ".."
import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.utils

Searcher {
    id: root

    property int revision: 0
    property int gen: 0
    property string _lastData: ""
    // Ids removed optimistically but not yet confirmed gone by cliphist.
    // Incoming poll data is filtered against these so a stale re-list can't
    // resurrect a row the user just deleted.
    property var pendingDeletes: []

    function isDeleteMode(search: string): bool {
        return search.startsWith(`${GlobalConfig.launcher.actionPrefix}clipboard-delete`)
    }

    function transformSearch(search: string): string {
        const prefix = String(GlobalConfig.launcher.actionPrefix)
        const command = `${prefix}clipboard`
        const deleteCommand = `${prefix}clipboard-delete`
        if (search === deleteCommand || search.startsWith(`${deleteCommand} `))
            return search.slice(deleteCommand.length).trim()
        if (search === command || search.startsWith(`${command} `))
            return search.slice(command.length).trim()
        return search.trim()
    }

    function selector(item: var): string {
        return item.name
    }

    function query(search: string): list<var> {
        const needle = transformSearch(search.trim().replace(/\s+/g, " ")).toLowerCase();
        const source = Array.from(list);
        if (!needle)
            return source;

        return source.filter(item => `${item.name ?? ""} ${item.desc ?? ""} ${item.modelData?.preview ?? ""}`
            .toLowerCase().includes(needle));
    }

    function reload(): void {
        if (proc.running) return
        root.gen++
        proc.running = true
    }

    function deleteById(entryId: string): void {
        if (!entryId) return
        const key = String(entryId)
        if (!root.pendingDeletes.includes(key))
            root.pendingDeletes = [...root.pendingDeletes, key]
        // Optimistic: drop the row locally on this frame so the × feels
        // instant. The background delete + reload below only confirms.
        try {
            entries.model = Array.from(entries.model).filter(e => String(e?.id ?? "") !== key)
        } catch(e) {}
        Quickshell.execDetached([`${Paths.home}/.local/bin/caelestia-clipboard-delete`, entryId])
        deleteReloadTimer.restart()
    }

    // Variants reuses instances by value on model updates and appends new ones
    // at the end, so instance order drifts from the cliphist order. Sort by id
    // (newest = highest, strictly descending) so new clips appear at the top —
    // reused instances keep the ScriptModel diff small and preserve scroll.
    readonly property var ordered: {
        const arr = Array.from(entries.instances)
        arr.sort((a, b) => (Number(b.modelData?.id) || 0) - (Number(a.modelData?.id) || 0))
        return arr
    }

    list: root.ordered
    useFuzzy: false
    keys: ["name", "desc"]
    weights: [0.6, 0.4]

    Variants {
        id: entries
        model: []
        ClipEntry {}
    }

    Process {
        id: proc
        command: [`${Paths.home}/.local/bin/caelestia-clipboard-json`, String(root.gen)]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    // Skip identical data so the list isn't rebuilt every poll —
                    // rebuilding resets currentIndex and kicks the user back to
                    // the top while browsing. Early return keeps any optimistic
                    // removals intact.
                    if (text === root._lastData) return
                    const fresh = JSON.parse(text)
                    const pending = Array.from(root.pendingDeletes).map(String)
                    // Drop tombstones the server confirms gone; keep the rest
                    // so stale data can't resurrect a just-deleted row.
                    const stillThere = new Set(fresh.map(e => String(e?.id ?? "")))
                    root.pendingDeletes = pending.filter(id => stillThere.has(id))
                    const data = fresh.filter(e => !pending.includes(String(e?.id ?? "")))
                    entries.model = data
                    root._lastData = text
                    root.revision++
                } catch(e) {}
            }
        }
    }

    Timer {
        id: pollTimer
        interval: 2000
        repeat: true
        running: true
        onTriggered: root.reload()
    }

    Timer {
        id: deleteReloadTimer
        interval: 400
        repeat: false
        onTriggered: root.reload()
    }

    component ClipEntry: QtObject {
        required property var modelData
        readonly property string id: modelData.id ?? ""
        readonly property string name: modelData.is_image ? "[Image] " + (modelData.id ?? "") : (modelData.preview ?? "")
        readonly property string desc: modelData.id ?? ""
        readonly property string icon: modelData.is_image ? "image" : "content_paste"
        readonly property bool isImage: modelData.is_image ?? false
        readonly property string thumb: modelData.thumb ?? ""

        function onClicked(list: AppList): void {
            list.visibilities.launcher = false
            if (root.isDeleteMode(list.search.text))
                Quickshell.execDetached([`${Paths.home}/.local/bin/caelestia-clipboard-delete`, id])
            else
                Quickshell.execDetached([`${Paths.home}/.local/bin/caelestia-clipboard-copy`, id])
        }

        function onDelete(): void {
            root.deleteById(id)
        }
    }
}
