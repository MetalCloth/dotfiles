pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.misc
import qs.services
import qs.modules.activity.upstream as Upstream

Scope {
    id: root
    property bool open: false
    readonly property string activeClass: (Hypr.activeToplevel?.lastIpcObject.class ?? "").toLowerCase()
    readonly property bool screenshotEditor: ["swappy", "satty", "ksnip", "flameshot", "spectacle"].some(name => activeClass.includes(name))

    Process {
        command: ["python3", `${Quickshell.env("HOME")}/.config/quickshell/caelestia/modules/activity/upstream/focus_daemon.py`]
        running: true
    }

    CustomShortcut {
        name: "activity"
        description: "Toggle activity app"
        onPressed: root.open = !root.open
    }

    IpcHandler {
        target: "activity"
        function toggle(): void { root.open = !root.open; }
        function open(): void { root.open = true; }
        function close(): void { root.open = false; }
    }

    PanelWindow {
        visible: root.open
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "caelestia-activity"
        WlrLayershell.layer: root.screenshotEditor ? WlrLayer.Bottom : WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true

        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
            Item {
                anchors.centerIn: parent
                width: Math.min(900, parent.width - 40)
                height: Math.min(700, parent.height - 40)
                Upstream.FocusTimePopup { anchors.fill: parent }
            }
        }
    }
}
