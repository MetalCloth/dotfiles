import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property var modelData
    required property var list

    readonly property bool isImage: modelData?.isImage ?? false
    readonly property string thumb: modelData?.thumb ?? ""
    readonly property bool showThumb: isImage && thumb !== ""

    implicitHeight: showThumb ? Tokens.sizes.launcher.itemHeight * 2.5 : Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        radius: Tokens.rounding.large
        onClicked: root.modelData?.onClicked(root.list)
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.margins: Tokens.padding.small
        spacing: Tokens.spacing.medium

        MaterialIcon {
            visible: !root.showThumb
            text: root.isImage ? "image" : "content_paste"
            color: Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
            Layout.alignment: Qt.AlignVCenter
        }

        Image {
            visible: root.showThumb
            source: "file://" + root.thumb
            fillMode: Image.PreserveAspectFit
            cache: false
            asynchronous: true
            smooth: true
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: root.implicitHeight - Tokens.padding.medium * 2
            Layout.preferredWidth: Math.max(
                0,
                (root.implicitHeight - Tokens.padding.medium * 2) * (sourceSize.height > 0 ? sourceSize.width / sourceSize.height : 1)
            )
            Layout.maximumWidth: Tokens.sizes.launcher.itemWidth * 0.5
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            Layout.rightMargin: 20
            spacing: 2

            StyledText {
                text: root.modelData?.name ?? ""
                font: Tokens.font.body.medium
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            StyledText {
                text: root.modelData?.desc ?? ""
                font: Tokens.font.body.small
                color: Colours.palette.m3outline
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }

    // Per-entry delete cross, top-right. Sits above StateLayer so a click
    // here deletes instead of copying. Launcher stays open for more deletes.
    Item {
        id: deleteBtn
        width: 20
        height: 20
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 3
        anchors.rightMargin: 5

        MaterialIcon {
            anchors.centerIn: parent
            text: "close"
            color: deleteMouse.containsMouse ? Colours.palette.m3error : Colours.palette.m3outline
            opacity: deleteMouse.containsMouse ? 1 : 0.55
        }

        MouseArea {
            id: deleteMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton
            onClicked: mouse => {
                mouse.accepted = true;
                root.modelData?.onDelete();
            }
        }
    }
}
