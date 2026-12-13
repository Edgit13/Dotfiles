pragma ComponentBehavior: Bound

import "root:/theme"
import "root:/linear"
import "root:/settings/material"
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "FileUtil.js" as FU

// Edots Files — a real toplevel window in its own Quickshell process.
// It shares the bar's theme and config, but not its process: closing the
// window quits the app, and a crash cannot take the bar down with it.
FloatingWindow {
    id: win

    title: "Edots Files"
        + (controller.path.length > 0 ? " — " + FU.baseName(controller.path) : "")
    visible: true
    color: Theme.linear ? ThemeLinear.panel : Theme.color.background

    implicitWidth: Theme.components.dp(1120)
    implicitHeight: Theme.components.dp(720)
    minimumSize: Qt.size(Theme.components.dp(700), Theme.components.dp(460))

    onClosed: Qt.quit()

    function openPath(target) {
        win.visible = true
        controller.navigate(String(target || ""), true)
    }

    Component.onCompleted: {
        controller.startPath = String(Quickshell.env("EDOTS_FILES_START_PATH") || "")
        controller.start()
        // Keyboard users should be able to move through the folder right
        // away; a click also focuses the active view from the row delegate.
        if (controller.viewMode === "grid") gridView.forceActiveFocus()
        else listView.forceActiveFocus()
    }

    // Enter in the location bar navigates; move focus to the listing so the
    // next arrow/Enter acts on files rather than the path text.
    Connections {
        target: toolbar.pathField
        function onAccepted() {
            if (controller.viewMode === "grid") gridView.forceActiveFocus()
            else listView.forceActiveFocus()
        }
    }

    IpcHandler {
        target: "files"

        function open(path: string): void { win.openPath(path) }
        function toggle(): void { win.visible = !win.visible }
        function close(): void { Qt.quit() }
        function reload(): void { controller.refresh() }
        function up(): void { controller.up() }
        function home(): void { controller.goHome() }
    }

    FilesController { id: controller }

    Shortcut { sequences: ["Ctrl+L"]; onActivated: toolbar.pathField.focusPath() }
    Shortcut { sequences: ["Ctrl+F"]; onActivated: toolbar.searchField.focusInput() }
    Shortcut { sequences: ["Ctrl+H"]; onActivated: controller.toggleHidden() }
    Shortcut { sequences: ["Ctrl+1"]; onActivated: controller.toggleView() }
    Shortcut { sequences: ["F5"]; onActivated: controller.refresh() }
    Shortcut { sequences: ["Alt+Left"]; onActivated: controller.back() }
    Shortcut { sequences: ["Alt+Right"]; onActivated: controller.forward() }
    Shortcut { sequences: ["Ctrl+W", "Ctrl+Q"]; onActivated: Qt.quit() }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        FilesToolbar {
            id: toolbar
            Layout.fillWidth: true
            controller: controller
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            PlacesSidebar {
                Layout.fillHeight: true
                controller: controller
            }

            Item {
                id: content
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: listView
                    anchors.fill: parent
                    visible: controller.viewMode === "list"
                    clip: true
                    focus: controller.viewMode === "list"
                    model: controller.model
                    reuseItems: true
                    boundsBehavior: Flickable.StopAtBounds
                    topMargin: Theme.space.xs
                    bottomMargin: Theme.space.xs
                    cacheBuffer: 800
                    currentIndex: -1

                    delegate: FileRow {
                        controller: controller
                        selected: controller.selectedPath === path
                        onSelectedRow: function (index) {
                            listView.currentIndex = index
                            listView.forceActiveFocus()
                            controller.select(index)
                        }
                        onActivated: controller.openEntry(controller.entryAt(index))
                    }

                    Keys.onPressed: function (event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            controller.openSelected()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Backspace) {
                            controller.up()
                            event.accepted = true
                        }
                    }
                    onCurrentIndexChanged: {
                        if (listView.activeFocus && currentIndex >= 0)
                            controller.select(currentIndex)
                    }
                }

                GridView {
                    id: gridView
                    anchors.fill: parent
                    visible: controller.viewMode === "grid"
                    clip: true
                    focus: controller.viewMode === "grid"
                    model: controller.model
                    reuseItems: true
                    boundsBehavior: Flickable.StopAtBounds
                    topMargin: Theme.space.sm
                    leftMargin: Theme.space.sm
                    bottomMargin: Theme.space.sm
                    cellWidth: Math.max(Theme.components.dp(118),
                                        Math.floor((width - Theme.space.sm) / 6))
                    cellHeight: cellWidth + Theme.components.dp(30)
                    cacheBuffer: 1000
                    currentIndex: -1

                    delegate: FileTile {
                        controller: controller
                        selected: controller.selectedPath === path
                        onSelectedTile: function (index) {
                            gridView.currentIndex = index
                            gridView.forceActiveFocus()
                            controller.select(index)
                        }
                        onActivated: controller.openEntry(controller.entryAt(index))
                    }

                    Keys.onPressed: function (event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            controller.openSelected()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Backspace) {
                            controller.up()
                            event.accepted = true
                        }
                    }
                    onCurrentIndexChanged: {
                        if (gridView.activeFocus && currentIndex >= 0)
                            controller.select(currentIndex)
                    }
                }

                // Empty state: an empty folder and a filter with no matches
                // need different words.
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - Theme.space.xxl, Theme.components.dp(360))
                    spacing: Theme.space.sm
                    visible: !controller.loading && controller.error.length === 0
                        && controller.model.count === 0

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: controller.query.length > 0 ? FU.ICON.search : FU.ICON.folderOpen
                        color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                        font.family: Theme.type.icons
                        font.pixelSize: Theme.type.iconXL
                        opacity: 0.7
                    }
                    ThemedText {
                        Layout.fillWidth: true
                        text: controller.query.length > 0
                            ? "Nothing matches “" + controller.query + "”"
                            : "This folder is empty"
                        style: Theme.linear ? Theme.type.data : Theme.type.bodyLarge
                        color: Theme.linear ? ThemeLinear.muted : Theme.color.fgSurfaceVariant
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                    }
                    LinearLabel {
                        visible: Theme.linear
                        Layout.alignment: Qt.AlignHCenter
                        value: controller.query.length > 0 ? "FILTER" : "EMPTY"
                        tone: ThemeLinear.muted
                    }
                }

                // Error strip, dismissable.
                Rectangle {
                    z: 20
                    visible: controller.error.length > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.space.sm
                    implicitHeight: errorRow.implicitHeight + Theme.space.sm * 2
                    radius: Theme.linear ? Theme.shape.xs : Theme.shape.card
                    color: Theme.color.errorContainer
                    border.width: 1
                    border.color: Theme.color.error
                    RowLayout {
                        id: errorRow
                        anchors.fill: parent
                        anchors.margins: Theme.space.sm
                        spacing: Theme.space.sm
                        Text {
                            text: FU.ICON.info
                            color: Theme.color.error
                            font.family: Theme.type.icons
                            font.pixelSize: Theme.type.iconS
                        }
                        ThemedText {
                            Layout.fillWidth: true
                            text: controller.error
                            style: Theme.linear ? Theme.type.data : Theme.type.bodySmall
                            color: Theme.color.fgErrorContainer
                            wrapMode: Text.Wrap
                        }
                        MaterialIconButton {
                            icon: FU.ICON.close
                            tooltip: "Dismiss"
                            onClicked: controller.error = ""
                        }
                    }
                }

                // Thin indeterminate line while a directory is scanned.
                Item {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 2
                    clip: true
                    visible: controller.loading
                    Rectangle {
                        id: scanLine
                        width: Math.max(Theme.components.dp(100), parent.width * 0.22)
                        height: parent.height
                        color: Theme.linear ? ThemeLinear.accent : Theme.color.primary
                        NumberAnimation on x {
                            from: -scanLine.width
                            to: content.width
                            duration: 850
                            loops: Animation.Infinite
                            running: controller.loading
                        }
                    }
                }
            }
        }

        FilesStatus {
            Layout.fillWidth: true
            controller: controller
        }
    }

    Connections {
        target: controller
        function onSelectRequested(index) {
            listView.currentIndex = index
            gridView.currentIndex = index
            listView.positionViewAtIndex(index, ListView.Contain)
            gridView.positionViewAtIndex(index, GridView.Contain)
        }
        function onViewModeChanged() {
            if (controller.viewMode === "grid") gridView.currentIndex = listView.currentIndex
            else listView.currentIndex = gridView.currentIndex
        }
    }
}
