pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property Brightness.Monitor monitor
    required property DrawerVisibilities visibilities

    required property real volume
    required property bool muted
    required property real sourceVolume
    required property bool sourceMuted
    required property real brightness

    implicitWidth: layout.implicitWidth + Tokens.padding.large + layout.anchors.horizontalCenterOffset * 2
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    ColumnLayout {
        id: layout

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: CUtils.clamp(Tokens.padding.large - Config.border.thickness, 0, Tokens.padding.large) / 2
        spacing: Tokens.spacing.medium

        // Speaker volume
        CustomMouseArea {
            function onWheel(event: WheelEvent) {
                if (event.angleDelta.y > 0)
                    Audio.incrementVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementVolume();
            }

            implicitWidth: Tokens.sizes.osd.sliderWidth
            implicitHeight: Tokens.sizes.osd.sliderHeight

            FilledSlider {
                anchors.fill: parent

                icon: Icons.getVolumeIcon(value, root.muted)
                value: root.volume
                to: GlobalConfig.services.maxVolume
                onMoved: Audio.setVolume(value)
            }
        }

        // Microphone volume
        WrappedLoader {
            shouldBeActive: Config.osd.enableMicrophone && (!Config.osd.enableBrightness || !root.visibilities.session)

            sourceComponent: CustomMouseArea {
                function onWheel(event: WheelEvent) {
                    if (event.angleDelta.y > 0)
                        Audio.incrementSourceVolume();
                    else if (event.angleDelta.y < 0)
                        Audio.decrementSourceVolume();
                }

                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: Tokens.sizes.osd.sliderHeight

                FilledSlider {
                    anchors.fill: parent

                    icon: Icons.getMicVolumeIcon(value, root.sourceMuted)
                    value: root.sourceVolume
                    to: GlobalConfig.services.maxVolume
                    onMoved: Audio.setSourceVolume(value)
                }
            }
        }

        // Brightness
        WrappedLoader {
            shouldBeActive: Config.osd.enableBrightness

            sourceComponent: CustomMouseArea {
                function onWheel(event: WheelEvent) {
                    const monitor = root.monitor;
                    if (!monitor)
                        return;
                    if (event.angleDelta.y > 0)
                        monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
                    else if (event.angleDelta.y < 0)
                        monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
                }

                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: Tokens.sizes.osd.sliderHeight

                FilledSlider {
                    anchors.fill: parent

                    icon: `brightness_${(Math.round(value * 6) + 1)}`
                    value: root.brightness
                    onMoved: root.monitor?.setBrightness(value)
                }
            }
        }
        IconButton {
            id: nightLight

            property bool available: false
            property bool active: false

            function toggle(): void {
                if (disabled || setNightLight.running)
                    return;
                setNightLight.command = active
                    ? ["hyprctl", "hyprsunset", "identity"]
                    : ["hyprctl", "hyprsunset", "temperature", "4500"];
                setNightLight.running = true;
            }

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Tokens.sizes.osd.sliderWidth
            implicitHeight: implicitWidth
            icon: "light_mode"
            onActiveChanged: iconTransition.restart()
            activeColour: Colours.palette.m3primary
            inactiveColour: "#e6d49a"
            activeOnColour: Colours.palette.m3onPrimary
            inactiveOnColour: Colours.palette.m3onPrimary
            internalChecked: active
            disabled: !available
            isRound: true
            radiusMorph: false
            radius: width / 2
            onClicked: toggle()

            activeFocusOnTab: true
            Keys.onSpacePressed: toggle()
            Keys.onReturnPressed: toggle()
            Accessible.role: Accessible.CheckBox
            Accessible.name: qsTr("Night light")
            Accessible.description: qsTr("Toggle the warm screen filter")
            Accessible.checkable: true
            Accessible.checked: active
            Accessible.onPressAction: toggle()
            border.width: activeFocus ? 2 : 0
            border.color: Colours.palette.m3onSurface

            SequentialAnimation {
                id: iconTransition

                ParallelAnimation {
                    NumberAnimation { target: nightLight.label; property: "opacity"; to: 0; duration: 100 }
                    NumberAnimation { target: nightLight.label; property: "scale"; to: 0.55; duration: 100; easing.type: Easing.InQuad }
                    NumberAnimation { target: nightLight.label; property: "rotation"; to: -45; duration: 100; easing.type: Easing.InQuad }
                }
                ScriptAction {
                    script: {
                        nightLight.icon = nightLight.active ? "bedtime" : "light_mode";
                        nightLight.label.rotation = 45;
                    }
                }
                ParallelAnimation {
                    NumberAnimation { target: nightLight.label; property: "opacity"; to: 1; duration: 160 }
                    NumberAnimation { target: nightLight.label; property: "scale"; to: 1; duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    NumberAnimation { target: nightLight.label; property: "rotation"; to: 0; duration: 280; easing.type: Easing.OutCubic }
                }
            }

            Process {
                id: readNightLight

                command: ["hyprctl", "hyprsunset", "identity", "get"]
                running: true
                stdout: StdioCollector {
                    onStreamFinished: {
                        const state = text.trim();
                        nightLight.available = state === "true" || state === "false";
                        nightLight.active = state === "false";
                    }
                }
                onExited: code => {
                    if (code !== 0)
                        nightLight.available = false;
                }
            }

            Process {
                id: setNightLight

                stdout: StdioCollector {
                    onStreamFinished: {
                        if (text.trim() !== "ok")
                            Toaster.toast(qsTr("Night light"), qsTr("Could not change the screen filter"), "error");
                    }
                }
                onExited: readNightLight.running = true
            }

            Timer {
                interval: 1000
                running: nightLight.visible
                repeat: true
                onTriggered: {
                    if (!setNightLight.running && !readNightLight.running)
                        readNightLight.running = true;
                }
            }
        }
    }

    component WrappedLoader: Loader {
        required property bool shouldBeActive

        asynchronous: true
        Layout.preferredHeight: shouldBeActive ? Tokens.sizes.osd.sliderHeight : 0
        opacity: shouldBeActive ? 1 : 0
        active: opacity > 0
        visible: active

        Behavior on Layout.preferredHeight {
            Anim {
                type: Anim.Emphasized
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
