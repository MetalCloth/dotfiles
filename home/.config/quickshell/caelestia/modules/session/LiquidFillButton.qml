import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property list<string> command
    required property string icon
    required property color fillColor

    property real fillDuration: 1500
    property real fillProgress: 0
    property bool filling: false

    signal completed

    implicitWidth: Tokens.sizes.session.button
    implicitHeight: Tokens.sizes.session.button

    // --- Background ---
    Rectangle {
        anchors.fill: parent
        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainerHigh
        border.color: root.filling ? Qt.alpha(root.fillColor, 0.5) : Colours.tPalette.m3outlineVariant
        border.width: root.filling ? 1.5 : 1

        Behavior on border.color {
            ColorAnimation { duration: 200 }
        }
    }

    // --- Liquid fill (grows from bottom) ---
    Rectangle {
        id: fillRect
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * root.fillProgress
        color: root.fillColor
        opacity: 0.4

        Behavior on height {
            NumberAnimation { duration: 30; easing.type: Easing.Linear }
        }
    }

    // --- Icon ---
    MaterialIcon {
        anchors.centerIn: parent
        text: root.icon
        color: root.filling
            ? Qt.alpha(root.fillColor, 0.9)
            : Colours.palette.m3onSurface
        fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
        z: 10

        Behavior on color {
            ColorAnimation { duration: 200 }
        }
    }

    // --- Fill timer ---
    Timer {
        id: fillTimer
        interval: 16
        running: root.filling
        repeat: true
        onTriggered: {
            root.fillProgress = Math.min(1.0, root.fillProgress + (16 / root.fillDuration));
            if (root.fillProgress >= 1.0) {
                root.filling = false;
                root.completed();
                Quickshell.execDetached(root.command);
            }
        }
    }

    // --- Drain animation when cancelled ---
    NumberAnimation on fillProgress {
        id: drainAnim
        to: 0; duration: 300; easing.type: Easing.OutCubic
        onRunningChanged: {
            if (!running) root.fillProgress = 0;
        }
    }

    // --- Press area ---
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        onPressed: {
            drainAnim.stop();
            root.fillProgress = 0;
            root.filling = true;
        }

        onReleased: {
            if (root.filling) {
                root.filling = false;
                drainAnim.start();
            }
        }

        onCanceled: {
            if (root.filling) {
                root.filling = false;
                drainAnim.start();
            }
        }
    }
}
