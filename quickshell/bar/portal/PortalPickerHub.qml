import "root:/theme"
import "root:/settings"
import "root:/services"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// ==========================================================================
// PortalPickerHub — маленьке меню окремої програми «Edots Picker».
//
// `edots picker` (або лаунчер із меню застосунків) відкриває цю картку:
// відкрити файл, відкрити папку або вибрати екран. Далі ShellNext запускає
// PortalFilePicker / PortalScreenPicker у standalone-режимі.
// ==========================================================================
Item {
    id: root

    property bool active: false
    property int currentIndex: 0
    signal chosen(string mode)
    signal dismissed()

    readonly property var actions: [
        {
            mode: "file",
            icon: "description",
            title: Lang.t("ui.picker.openFile"),
            detail: Lang.t("ui.picker.openFileHint")
        },
        {
            mode: "folder",
            icon: "folder_open",
            title: Lang.t("ui.picker.openFolder"),
            detail: Lang.t("ui.picker.openFolderHint")
        },
        {
            mode: "screen",
            icon: "screen_share",
            title: Lang.t("ui.picker.pickScreen"),
            detail: Lang.t("ui.picker.pickScreenHint")
        }
    ]

    readonly property var targetScreen: {
        const list = Quickshell.screens
        const name = MangoService.focusedMonitor
        for (let i = 0; i < list.length; i++) if (list[i].name === name) return list[i]
        return list.length > 0 ? list[0] : null
    }

    function d(v) { return Theme.components.dp(v) }

    function open() {
        root.currentIndex = 0
        root.active = true
    }

    function close() {
        root.active = false
    }

    function activate(index) {
        if (!root.active) return
        const action = root.actions[index]
        if (!action) return
        root.active = false
        root.chosen(String(action.mode))
    }

    function cancel() {
        if (!root.active) return
        root.active = false
        root.dismissed()
    }

    function move(delta) {
        const count = root.actions.length
        if (count === 0) return
        root.currentIndex = (root.currentIndex + delta + count) % count
    }

    PanelWindow {
        id: win
        screen: root.targetScreen
        visible: root.active
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "edots-picker"
        WlrLayershell.keyboardFocus: root.active
            ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            color: Theme.color.scrim
            opacity: 0.62
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }
        MouseArea { anchors.fill: parent }

        FocusScope {
            id: keys
            anchors.fill: parent
            focus: root.active

            Keys.onUpPressed: root.move(-1)
            Keys.onDownPressed: root.move(1)
            Keys.onReturnPressed: root.activate(root.currentIndex)
            Keys.onEnterPressed: root.activate(root.currentIndex)
            Keys.onEscapePressed: root.cancel()

            ElevationShadow {
                id: card
                level: 5
                radius: Theme.shape.dialog
                color: Theme.color.surfaceContainerLow
                width: Math.min(win.width - root.d(80), root.d(520))
                height: layout.implicitHeight + root.d(44)
                anchors.centerIn: parent
                opacity: root.active ? 1 : 0
                scale: root.active ? 1 : 0.975
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                ColumnLayout {
                    id: layout
                    anchors.fill: parent
                    anchors.margins: root.d(22)
                    spacing: root.d(12)

                    // ── header ──
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.d(12)

                        Rectangle {
                            width: root.d(42); height: root.d(42)
                            radius: Theme.shape.card
                            color: Theme.color.primaryContainer
                            Text {
                                anchors.centerIn: parent
                                text: "widgets"
                                font.family: Theme.type.icons
                                font.pixelSize: root.d(22)
                                color: Theme.color.fgPrimaryContainer
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            ThemedText {
                                Layout.fillWidth: true
                                text: Lang.t("ui.picker.title")
                                style: Theme.type.titleLarge
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                            ThemedText {
                                Layout.fillWidth: true
                                text: Lang.t("ui.picker.subtitle")
                                style: Theme.type.bodySmall
                                color: Theme.color.fgSurfaceVariant
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Theme.color.outlineVariant
                        opacity: 0.6
                    }

                    // ── actions ──
                    Repeater {
                        model: root.actions

                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: root.d(64)
                            radius: Theme.shape.card
                            color: root.currentIndex === row.index
                                ? Theme.stateLayer(Theme.color.surfaceContainerHigh,
                                                   Theme.color.primary, 0.12)
                                : (rowHover.hovered ? Theme.color.surfaceContainerHigh
                                                    : "transparent")
                            border.width: root.currentIndex === row.index ? 1 : 0
                            border.color: Theme.color.primary
                            Behavior on color { ColorAnimation { duration: 120 } }

                            MouseArea {
                                id: rowHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.currentIndex = row.index
                                onClicked: root.activate(row.index)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.d(14)
                                anchors.rightMargin: root.d(14)
                                spacing: root.d(12)

                                Rectangle {
                                    width: root.d(38); height: root.d(38)
                                    radius: Theme.shape.card
                                    color: root.currentIndex === row.index
                                        ? Theme.color.primary : Theme.color.surfaceContainerHighest
                                    Text {
                                        anchors.centerIn: parent
                                        text: String(row.modelData.icon)
                                        font.family: Theme.type.icons
                                        font.pixelSize: root.d(20)
                                        color: root.currentIndex === row.index
                                            ? Theme.color.fgPrimary : Theme.color.fgSurfaceVariant
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: String(row.modelData.title)
                                        style: Theme.type.titleSmall
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: String(row.modelData.detail)
                                        style: Theme.type.bodySmall
                                        color: Theme.color.fgSurfaceVariant
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }
                                Text {
                                    text: "chevron_right"
                                    font.family: Theme.type.icons
                                    font.pixelSize: root.d(18)
                                    color: Theme.color.fgSurfaceVariant
                                }
                            }
                        }
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        Layout.topMargin: root.d(2)
                        text: Lang.t("ui.picker.hint")
                        style: Theme.type.labelSmall
                        color: Theme.color.fgSurfaceVariant
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}
