pragma ComponentBehavior: Bound

import "root:/theme"
import "root:/linear"
import QtQuick
import QtQuick.Layouts
import "FileUtil.js" as FU

// One row of the list view.  All data comes from the ListModel role names, so
// this file never touches the filesystem.
Rectangle {
    id: row

    required property int index
    required property string name
    required property string path
    required property bool isDir
    required property bool isLink
    required property bool broken
    required property string kind
    required property string ext
    required property real size
    required property real mtime

    property var controller
    property bool selected: false

    signal activated()
    signal selectedRow(int index)

    readonly property bool hot: hover.containsMouse
    readonly property color iconColor: {
        if (row.isDir) return Theme.linear ? ThemeLinear.accent : Theme.color.primary
        switch (row.kind) {
        case "image": return Theme.color.tertiary
        case "video": return Theme.color.tertiary
        case "audio": return Theme.color.secondary
        case "pdf": return Theme.color.error
        case "archive": return Theme.color.warning
        case "code": return Theme.color.success
        default: return Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
        }
    }

    width: parent ? parent.width : 0
    height: Theme.linear ? Theme.components.dp(31) : Theme.components.dp(46)
    radius: Theme.linear ? 0 : Theme.shape.listItem
    color: row.selected
        ? (Theme.linear ? ThemeLinear.accentWash : Theme.color.secondaryContainer)
        : row.hot
            ? (Theme.linear ? ThemeLinear.ghost : Theme.color.surfaceContainerHigh)
            : "transparent"

    // Linear selection: a 2 px accent edge instead of a filled pill.
    Rectangle {
        visible: Theme.linear && row.selected
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 2
        color: ThemeLinear.accent
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.space.sm
        anchors.rightMargin: Theme.space.md
        spacing: Theme.space.sm

        Text {
            Layout.preferredWidth: Theme.components.dp(22)
            text: FU.iconForKind(row.kind, row.isDir, row.isLink)
            color: row.broken ? Theme.color.error : row.iconColor
            font.family: Theme.type.icons
            font.pixelSize: Theme.type.iconS
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        ThemedText {
            Layout.fillWidth: true
            text: row.name
            style: Theme.linear ? Theme.type.data : Theme.type.bodyMedium
            color: row.broken ? Theme.color.error
                 : row.selected
                     ? (Theme.linear ? ThemeLinear.ink : Theme.color.fgSecondaryContainer)
                     : Theme.color.fgSurface
            elide: Text.ElideMiddle
        }

        Text {
            visible: row.isLink
            text: FU.ICON.link
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            font.family: Theme.type.icons
            font.pixelSize: Theme.type.iconXS
        }

        ThemedText {
            visible: !row.isDir && row.width > Theme.components.dp(440)
            Layout.preferredWidth: Theme.components.dp(82)
            horizontalAlignment: Text.AlignRight
            text: FU.formatSize(row.size)
            style: Theme.linear ? Theme.type.data : Theme.type.bodySmall
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            elide: Text.ElideRight
        }

        ThemedText {
            visible: row.width > Theme.components.dp(600)
            Layout.preferredWidth: Theme.components.dp(118)
            horizontalAlignment: Text.AlignRight
            text: FU.formatDate(row.mtime)
            style: Theme.linear ? Theme.type.data : Theme.type.bodySmall
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: row.selectedRow(row.index)
        onDoubleClicked: row.activated()
    }
}
