pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

Singleton {
    id: root

    property var data: ({ days: {} })
    readonly property string path: `${Paths.state}/activity.json`
    readonly property string tracker: `${Quickshell.shellDir}/assets/activity-tracker.py`

    function reload(): void {
        try {
            const parsed = JSON.parse(file.text());
            root.data = parsed && parsed.days ? parsed : ({ days: {} });
        } catch (_) {
            root.data = ({ days: {} });
        }
    }

    FileView {
        id: file
        path: root.path
        watchChanges: true
        onFileChanged: root.reload()
        onLoaded: root.reload()
    }

    Process {
        id: trackerProcess
        command: ["python3", root.tracker]
        running: true
    }

    Timer {
        interval: 15000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: file.reload()
    }
}
