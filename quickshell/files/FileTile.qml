pragma ComponentBehavior: Bound

import "root:/theme"
import "root:/linear"
import QtQuick
import QtQuick.Layouts
import "FileUtil.js" as FU

// Grid tile.  Thumbnails are requested lazily: the backend renders them off
// the GUI thread and the tile keeps its type icon until the real picture
// arrives.
Rectangle {
    id: tile

    required property int index
    required property string name
    required property string path
    required property bool isDir
    required property bool isLink
    required property bool broken
    required property string kind
    required property string ext

    property var controller
    property bool selected: false

    signal activated()
    signal selectedTile(int index)

    property string thumb: ""
    readonly property bool hot: hover.containsMouse
    readonly property bool wantsThumb: !tile.isDir
        && (tile.kind === "image" || tile.kind === "video" || tile.kind === "pdf")
    readonly property color iconColor: {
        if (tile.isDir) return Theme.linear ? ThemeLinear.accent : Theme.color.primary
        switch (tile.kind) {
        case "image": return Theme.color.tertiary
        case "video": return Theme.color.tertiary
        case "audio": return Theme.color.secondary
        case "pdf": return Theme.color.error
        case "archive": return Theme.color.warning
        case "code": return Theme.color.success
        default: return Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
        }
    }

    width: GridView.view ? GridView.view.cellWidth - Theme.space.sm : 132
    height: GridView.view ? GridView.view.cellHeight - Theme.space.sm : 156
    radius: Theme.linear ? Theme.shape.xs : Theme.shape.card
    color: tile.selected
        ? (Theme.linear ? ThemeLinear.accentWash : Theme.color.secondaryContainer)
        : tile.hot
            ? (Theme.linear ? ThemeLinear.ghost : Theme.color.surfaceContainerHigh)
            : "transparent"
    border.width: 1
    border.color: tile.selected
        ? (Theme.linear ? ThemeLinear.accentLine : Theme.color.primary)
        : "transparent"

    function refreshThumb() {
        tile.thumb = tile.controller ? tile.controller.thumbFor(tile.path) : ""
    }

    function requestThumb() {
        if (!tile.wantsThumb || !tile.controller) return
        tile.controller.requestThumb(tile.controller.entryAt(tile.index))
    }

    Component.onCompleted: {
        refreshThumb()
        requestThumb()
    }
    onPathChanged: {
        refreshThumb()
        requestThumb()
    }
    onIndexChanged: requestThumb()
    onControllerChanged: {
        refreshThumb()
        requestThumb()
    }

    Connections {
        target: tile.controller
        function onThumbsChanged() { tile.refreshThumb() }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.space.sm
        spacing: Theme.space.xs

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Theme.components.dp(72)

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height) - Theme.space.sm
                height: width
                radius: Theme.linear ? Theme.shape.xs : Theme.shape.card
                color: Theme.linear ? ThemeLinear.sunken : Theme.color.surfaceContainerLow
                border.width: Theme.linear ? ThemeLinear.hairline : 0
                border.color: ThemeLinear.line

                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    source: tile.thumb
                    visible: tile.thumb.length > 0
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: 200
                    sourceSize.height: 200
                    clip: true
                }

                Text {
                    anchors.centerIn: parent
                    visible: tile.thumb.length === 0
                    text: FU.iconForKind(tile.kind, tile.isDir, tile.isLink)
                    color: tile.broken ? Theme.color.error : tile.iconColor
                    font.family: Theme.type.icons
                    font.pixelSize: Theme.type.iconXL
                }

                // Small play glyph over a video poster.
                Text {
                    visible: tile.kind === "video" && tile.thumb.length > 0
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.space.xs
                    text: "\ue037"
                    color: "#ffffff"
                    font.family: Theme.type.icons
                    font.pixelSize: Theme.type.iconS
                }
            }
        }

        ThemedText {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.linear ? Theme.components.dp(28)
                                           : Theme.components.dp(36)
            text: tile.name
            style: Theme.linear ? Theme.type.data : Theme.type.bodySmall
            color: tile.broken ? Theme.color.error
                 : tile.selected
                     ? (Theme.linear ? ThemeLinear.ink : Theme.color.fgSecondaryContainer)
                     : Theme.color.fgSurface
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignTop
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.selectedTile(tile.index)
        onDoubleClicked: tile.activated()
    }
}
