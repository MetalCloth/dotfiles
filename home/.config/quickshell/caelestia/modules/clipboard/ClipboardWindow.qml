pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.misc

Scope {
    id: root
    property bool open: false
    property bool deleteMode: false
    property string query: ""
    property var entries: []
    // Same optimistic tombstones as the launcher path: ids removed locally
    // but not yet confirmed gone by cliphist.
    property var pendingDeletes: []
    readonly property string helper: `${Quickshell.env("HOME")}/.config/caelestia/clipboard-data.py`
    readonly property var filtered: entries.filter(entry => !root.query || entry.label.toLowerCase().includes(root.query.toLowerCase()))

    function load(): void {
        root.entries = [];
        root.pendingDeletes = [];
        loader.running = true;
    }
    function choose(entry): void {
        Quickshell.execDetached(["python3", root.helper, root.deleteMode ? "--delete-id" : "--copy-id", entry.id]);
        root.open = false;
    }
    function deleteEntry(entry): void {
        if (!entry?.id) return;
        const key = String(entry.id);
        if (!root.pendingDeletes.includes(key))
            root.pendingDeletes = [...root.pendingDeletes, key];
        // Optimistic: drop the row on this frame; reload only confirms.
        try {
            root.entries = root.entries.filter(e => String(e?.id ?? "") !== key);
        } catch (e) {}
        Quickshell.execDetached(["python3", root.helper, "--delete-id", entry.id]);
        deleteReloadTimer.restart();
    }

    CustomShortcut {
        name: "clipboard"
        description: "Open clipboard"
        onPressed: { root.deleteMode = false; root.open = !root.open; }
    }

    IpcHandler {
        target: "clipboard"
        function open(): void { root.deleteMode = false; root.open = true; }
        function deleteMode(): void { root.deleteMode = true; root.open = true; }
        function close(): void { root.open = false; }
    }

    Process {
        id: loader
        command: ["python3", root.helper, "--list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const fresh = JSON.parse(this.text);
                    const pending = Array.from(root.pendingDeletes).map(String);
                    const stillThere = new Set(fresh.map(e => String(e?.id ?? "")));
                    root.pendingDeletes = pending.filter(id => stillThere.has(id));
                    root.entries = fresh.filter(e => !pending.includes(String(e?.id ?? "")));
                } catch (e) { root.entries = []; }
            }
        }
    }

    Timer {
        id: deleteReloadTimer
        interval: 400
        repeat: false
        onTriggered: {
            if (!loader.running) loader.running = true;
        }
    }

    onOpenChanged: if (open) { root.query = ""; root.load(); }

    PanelWindow {
        visible: root.open
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "caelestia-clipboard"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        anchors.top: true; anchors.bottom: true; anchors.left: true; anchors.right: true

        Rectangle {
            anchors.fill: parent
            color: "#00000000"
            focus: true
            Keys.onEscapePressed: root.open = false

            MouseArea { anchors.fill: parent; onClicked: root.open = false }

            StyledRect {
                anchors.centerIn: parent
                width: Math.min(820, parent.width - 48)
                height: Math.min(700, parent.height - 48)
                radius: 20
                color: Colours.palette.m3surfaceContainerLowest
                border.width: 1
                border.color: Colours.palette.m3outlineVariant

                MouseArea { anchors.fill: parent; onClicked: mouse => mouse.accepted = true }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        StyledText { text: root.deleteMode ? qsTr("Delete clipboard") : qsTr("Clipboard"); font: Tokens.font.title.large }
                        Item { Layout.fillWidth: true }
                        StyledText { text: `${root.filtered.length}/${root.entries.length}`; color: Colours.palette.m3onSurfaceVariant }
                    }

                    StyledRect {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        radius: 12
                        color: Colours.palette.m3surfaceContainer

                        TextInput {
                            id: search
                            anchors.fill: parent
                            anchors.leftMargin: 16; anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            color: Colours.palette.m3onSurface
                            selectionColor: Colours.palette.m3primary
                            font: Tokens.font.body.large
                            focus: true
                            onTextChanged: root.query = text
                            Keys.onEscapePressed: root.open = false
                        }
                        StyledText {
                            anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
                            visible: search.text.length === 0
                            text: qsTr("Type to search clipboard")
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.large
                        }
                    }

                    ListView {
                        id: list
                        Layout.fillWidth: true; Layout.fillHeight: true
                        clip: true
                        spacing: 8
                        model: root.filtered
                        delegate: StyledRect {
                            required property var modelData
                            width: list.width
                            height: modelData.kind === "image" ? 126 : 62
                            radius: 12
                            color: mouse.containsMouse ? Colours.palette.m3surfaceContainerHigh : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 12
                                Rectangle {
                                    Layout.preferredWidth: modelData.kind === "image" ? 130 : 0
                                    Layout.preferredHeight: modelData.kind === "image" ? 104 : 0
                                    visible: modelData.kind === "image"
                                    radius: 8
                                    color: Colours.palette.m3surfaceContainer
                                    clip: true
                                    Image { anchors.fill: parent; anchors.margins: 4; source: modelData.source; fillMode: Image.PreserveAspectFit; asynchronous: true }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.rightMargin: 20
                                    StyledText { text: modelData.kind === "image" ? qsTr("Image") : modelData.label; font: Tokens.font.body.medium; color: Colours.palette.m3onSurface; elide: Text.ElideRight; Layout.fillWidth: true }
                                    StyledText { visible: modelData.kind === "image"; text: modelData.label; font: Tokens.font.body.small; color: Colours.palette.m3onSurfaceVariant; elide: Text.ElideRight; Layout.fillWidth: true }
                                }
                                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.choose(modelData) }
                            }

                            // Per-entry delete cross, top-right. Above the row
                            // MouseArea so a click here deletes instead of choosing.
                            Item {
                                width: 20
                                height: 20
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: 3
                                anchors.rightMargin: 5

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "×"
                                    font.pixelSize: 15
                                    font.bold: true
                                    color: deleteMouse.containsMouse ? Colours.palette.m3error : Colours.palette.m3outline
                                    opacity: deleteMouse.containsMouse ? 1 : 0.6
                                }

                                MouseArea {
                                    id: deleteMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton
                                    onClicked: mouse => {
                                        mouse.accepted = true;
                                        root.deleteEntry(modelData);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
