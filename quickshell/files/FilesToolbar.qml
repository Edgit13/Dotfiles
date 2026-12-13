import "root:/theme"
import "root:/linear"
import "root:/settings/material"
import QtQuick
import QtQuick.Layouts
import "FileUtil.js" as FU

Rectangle {
    id: bar

    property var controller
    property alias pathField: location
    property alias searchField: search

    implicitHeight: Theme.linear ? Theme.components.dp(46)
                                 : Theme.components.dp(60)
    color: Theme.linear ? ThemeLinear.panel : Theme.color.surfaceContainer

    readonly property var sortOptions: [
        { value: "name", label: "Name" },
        { value: "modified", label: "Modified" },
        { value: "size", label: "Size" },
        { value: "type", label: "Type" }
    ]

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.space.sm
        anchors.rightMargin: Theme.space.sm
        spacing: Theme.space.xs

        MaterialIconButton {
            icon: FU.ICON.back
            tooltip: "Back  (Alt+Left)"
            enabled_: bar.controller ? bar.controller.canBack : false
            onClicked: bar.controller.back()
        }
        MaterialIconButton {
            icon: FU.ICON.forward
            tooltip: "Forward  (Alt+Right)"
            enabled_: bar.controller ? bar.controller.canForward : false
            onClicked: bar.controller.forward()
        }
        MaterialIconButton {
            icon: FU.ICON.up
            tooltip: "Up  (Backspace)"
            enabled_: bar.controller ? bar.controller.canUp : false
            onClicked: bar.controller.up()
        }

        PathField {
            id: location
            Layout.fillWidth: true
            Layout.minimumWidth: Theme.components.dp(180)
            value: bar.controller ? bar.controller.path : ""
            placeholder: "Type a path and press Enter"
            onAccepted: function (value) {
                if (bar.controller) bar.controller.navigate(value, true)
            }
        }

        SearchField {
            id: search
            Layout.preferredWidth: Theme.components.dp(178)
            value: bar.controller ? bar.controller.query : ""
            placeholder: "Filter"
            onEdited: function (value) {
                if (bar.controller) bar.controller.setQuery(value)
            }
        }

        MaterialDropdown {
            Layout.preferredWidth: Theme.components.dp(126)
            options: bar.sortOptions
            value: bar.controller ? bar.controller.sortBy : "name"
            label: "Sort"
            onSelected: function (value) {
                if (bar.controller) bar.controller.setSort(value)
            }
        }

        MaterialIconButton {
            icon: bar.controller && bar.controller.showHidden
                ? FU.ICON.hidden : FU.ICON.hiddenOff
            selected: bar.controller ? bar.controller.showHidden : false
            tooltip: "Hidden files  (Ctrl+H)"
            onClicked: bar.controller.toggleHidden()
        }
        MaterialIconButton {
            icon: bar.controller && bar.controller.viewMode === "grid"
                ? FU.ICON.list : FU.ICON.grid
            tooltip: "List / grid  (Ctrl+1)"
            onClicked: bar.controller.toggleView()
        }
        MaterialIconButton {
            icon: FU.ICON.refresh
            tooltip: "Refresh  (F5)"
            onClicked: bar.controller.refresh()
        }
    }

    Rectangle {
        visible: Theme.linear
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: ThemeLinear.line
    }
}
