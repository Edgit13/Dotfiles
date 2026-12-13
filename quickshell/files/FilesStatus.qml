import "root:/theme"
import "root:/linear"
import QtQuick
import QtQuick.Layouts
import "FileUtil.js" as FU

Rectangle {
    id: status

    property var controller

    implicitHeight: Theme.linear ? Theme.components.dp(25)
                                 : Theme.components.dp(32)
    color: Theme.linear ? ThemeLinear.panel : Theme.color.surfaceContainerLow

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 1
        color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant
        opacity: 0.6
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.space.md
        anchors.rightMargin: Theme.space.md
        spacing: Theme.space.md

        LinearLabel {
            visible: Theme.linear
            index: "02"
            value: "Status"
            strong: true
        }

        ThemedText {
            Layout.fillWidth: true
            text: {
                const c = status.controller
                if (!c) return ""
                const entry = c.selectedEntry
                if (entry) return entry.name + "  ·  " + FU.kindLabel(entry)
                    + (entry.isDir ? "" : "  ·  " + FU.formatSize(entry.size))
                if (c.loading) return "Scanning…"
                return c.shown + " item" + (c.shown === 1 ? "" : "s")
                    + (c.query.length > 0 ? "  ·  filter: " + c.query : "")
            }
            style: Theme.linear ? Theme.type.data : Theme.type.labelSmall
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
            elide: Text.ElideRight
        }

        ThemedText {
            visible: status.controller && status.controller.truncated
            text: "showing first " + (status.controller ? status.controller.shown : 0)
            style: Theme.linear ? Theme.type.data : Theme.type.labelSmall
            color: Theme.color.warning
        }

        ThemedText {
            text: {
                const c = status.controller
                if (!c) return ""
                return "SORT " + c.sortBy.toUpperCase() + (c.sortDesc ? "  ↓" : "  ↑")
            }
            style: Theme.linear ? Theme.type.data : Theme.type.labelSmall
            color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
        }

        ThemedText {
            visible: !Theme.linear
            text: status.controller
                ? (status.controller.viewMode === "grid" ? "GRID" : "LIST") : ""
            style: Theme.type.labelSmall
            color: Theme.color.fgSurfaceVariant
        }
    }
}
