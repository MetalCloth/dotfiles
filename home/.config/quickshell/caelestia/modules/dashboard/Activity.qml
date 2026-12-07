pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    readonly property date today: new Date()
    readonly property string todayKey: Qt.formatDate(today, "yyyy-MM-dd")
    readonly property var record: ActivityData.data.days[todayKey] || ({ total: 0, apps: {}, hours: [] })
    readonly property var appRows: Object.entries(record.apps || {}).sort((a, b) => b[1] - a[1]).slice(0, 8)
    readonly property var hours: record.hours?.length === 24 ? record.hours : Array(24).fill(0)
    readonly property var days: Object.keys(ActivityData.data.days || {}).sort().slice(-84)
    readonly property real maxHour: Math.max(1, ...hours)
    readonly property real maxApp: Math.max(1, ...(appRows.map(row => row[1])))

    implicitWidth: 820
    implicitHeight: 610

    function duration(seconds): string {
        const minutes = Math.round((seconds || 0) / 60);
        if (minutes < 60)
            return `${minutes}m`;
        return `${Math.floor(minutes / 60)}h ${minutes % 60}m`;
    }

    function dayLevel(key): real {
        const value = ActivityData.data.days[key]?.total || 0;
        return Math.min(1, value / 28800);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: qsTr("Activity")
                    font: Tokens.font.headline.small
                }

                StyledText {
                    text: Qt.formatDate(root.today, "dddd, MMMM d")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.medium
                }
            }

            StyledText {
                text: root.duration(root.record.total)
                font: Tokens.font.display.small
                color: Colours.palette.m3primary
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            Card {
                Layout.fillWidth: true
                title: qsTr("Today")
                value: root.duration(root.record.total)
                detail: qsTr("active computer time")
            }

            Card {
                Layout.fillWidth: true
                title: qsTr("Top app")
                value: root.appRows.length ? root.appRows[0][0] : qsTr("No data")
                detail: root.appRows.length ? root.duration(root.appRows[0][1]) : qsTr("tracking starts now")
            }

            Card {
                Layout.fillWidth: true
                title: qsTr("Peak hour")
                value: root.hours.indexOf(Math.max(...root.hours)).toString().padStart(2, "0") + ":00"
                detail: qsTr("most active hour")
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Tokens.spacing.medium

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: qsTr("Activity history")
                detail: qsTr("last 12 weeks")

                Grid {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Tokens.padding.large
                    columns: 12
                    rowSpacing: 5
                    columnSpacing: 5

                    Repeater {
                        model: 84

                        Rectangle {
                            required property int index
                            width: 14
                            height: 14
                            radius: 4
                            color: {
                                const offset = root.days.length - 84 + index;
                                const key = offset >= 0 ? root.days[offset] : "";
                                const level = key ? root.dayLevel(key) : 0;
                                return Qt.alpha(Colours.palette.m3primary, 0.08 + level * 0.92);
                            }
                            Behavior on color { CAnim {} }
                        }
                    }
                }
            }

            Card {
                Layout.preferredWidth: 310
                Layout.fillHeight: true
                title: qsTr("Today by app")
                detail: root.appRows.length ? qsTr("top applications") : qsTr("No activity recorded yet")

                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    spacing: Tokens.spacing.medium

                    Repeater {
                        model: root.appRows

                        delegate: Column {
                            required property var modelData
                            width: parent.width
                            spacing: 5

                            RowLayout {
                                width: parent.width

                                StyledText {
                                    Layout.fillWidth: true
                                    text: modelData[0]
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    text: root.duration(modelData[1])
                                    color: Colours.palette.m3onSurfaceVariant
                                }
                            }

                            Rectangle {
                                width: parent.width * Math.min(1, modelData[1] / root.maxApp)
                                height: 7
                                radius: 4
                                color: Colours.palette.m3primary

                                Behavior on width {
                                    NumberAnimation { duration: Tokens.anim.durations.expressiveDefaultEffects; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            title: qsTr("Hourly activity")
            detail: qsTr("today")

            Row {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 110
                spacing: 6

                Repeater {
                    model: 24

                    Rectangle {
                        required property int index
                        width: (parent.width - 23 * 6) / 24
                        height: Math.max(5, parent.height * root.hours[index] / root.maxHour)
                        anchors.bottom: parent.bottom
                        radius: 4
                        color: Qt.alpha(Colours.palette.m3primary, 0.16 + 0.84 * root.hours[index] / root.maxHour)

                        Behavior on height {
                            NumberAnimation { duration: Tokens.anim.durations.expressiveDefaultEffects; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }
    }

    component Card: StyledRect {
        id: card
        required property string title
        required property string detail
        property string value: ""

        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainer
        implicitHeight: 120

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.padding.large
            spacing: Tokens.spacing.small

            StyledText {
                text: card.title
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.medium
            }

            StyledText {
                visible: card.value.length > 0
                text: card.value
                font: Tokens.font.title.large
                color: Colours.palette.m3onSurface
                elide: Text.ElideRight
            }

            StyledText {
                text: card.detail
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }
        }
    }
}
