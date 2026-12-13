import "root:/theme"
import "root:/settings"
import "root:/services"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// ==========================================================================
// PortalScreenPicker — нативний вибір екрана для ScreenCast.
//
// xdg-desktop-portal-wlr з chooser_type=simple запускає
// portal/edots-portal-chooser, той створює FIFO і викликає
// `qs -c bar ipc call portal screen <fifo>`. Тут на кожному моніторі
// показується прев'ю (grim -o) з підсвіткою; клік або Enter віддає
// `Monitor: <name>` назад у FIFO, Esc скасовує.
// ==========================================================================
Item {
    id: root

    property bool active: false
    property bool standalone: false
    signal chosen(string name)
    signal dismissed()
    property string fifo: ""
    property string portalBin: "edots-portal"
    property string appName: ""
    property string title: ""
    property string hoverScreen: ""
    property string selectedScreen: ""

    readonly property var targetScreen: {
        const list = Quickshell.screens
        const name = MangoService.focusedMonitor
        for (let i = 0; i < list.length; i++) if (list[i].name === name) return list[i]
        return list.length > 0 ? list[0] : null
    }
    readonly property string heading: {
        const custom = String(root.title || "").replace(/_/g, "").trim()
        if (custom.length > 0) return custom
        return Lang.t("ui.portal.shareScreen")
    }

    function d(v) { return Theme.components.dp(v) }

    function open(path, helper, heading, app) {
        root.standalone = false
        root.fifo = String(path || "")
        root.portalBin = String(helper || "edots-portal")
        root.title = String(heading || "")
        root.appName = String(app || "")
        root.hoverScreen = ""
        root.selectedScreen = ""
        root.active = root.fifo.length > 0
    }

    // Edots Picker app: pick a monitor and report it through `chosen`.
    function openStandalone() {
        root.standalone = true
        root.fifo = ""
        root.portalBin = "edots-portal"
        root.title = Lang.t("ui.picker.pickScreen")
        root.appName = ""
        root.hoverScreen = ""
        root.selectedScreen = ""
        root.active = true
    }

    function choose(name) {
        if (!root.active || !name) return
        root.selectedScreen = String(name)
        if (root.standalone) {
            const picked = root.selectedScreen
            root.standalone = false
            root.active = false
            root.chosen(picked)
            return
        }
        Quickshell.execDetached([root.portalBin, "screen", root.fifo, String(name)])
        root.active = false
    }

    function cancel() {
        if (!root.active) return
        if (root.standalone) {
            root.standalone = false
            root.active = false
            root.dismissed()
            return
        }
        Quickshell.execDetached([root.portalBin, "screen", root.fifo, "-"])
        root.active = false
    }

    function dismiss() {
        root.standalone = false
        root.active = false
        root.fifo = ""
        root.hoverScreen = ""
        root.selectedScreen = ""
    }

    // The chooser script gives up after 300 s; do not leave a stale overlay.
    Timer {
        interval: 302000
        running: root.active
        repeat: false
        onTriggered: root.dismiss()
    }

    function isFocusedScreen(screenName) {
        return String(screenName) === String(MangoService.focusedMonitor)
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property bool focused: root.isFocusedScreen(modelData.name)
            readonly property bool keyboard: root.active && root.targetScreen
                && String(modelData.name) === String(root.targetScreen.name)
            readonly property string shotPath: "/tmp/edots-portal-screen-" +
                String(modelData.name).replace(/[^A-Za-z0-9._-]/g, "_") + ".png"

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"
            visible: root.active
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "edots-portal-screen"
            WlrLayershell.keyboardFocus: win.keyboard
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Process {
                id: grab
                command: ["grim", "-o", win.modelData.name, win.shotPath]
                onExited: win.ready = true
            }
            property bool ready: false

            onVisibleChanged: {
                if (visible) { win.ready = false; grab.running = true }
                else win.ready = false
            }

            FocusScope {
                anchors.fill: parent
                focus: win.keyboard
                Keys.onEscapePressed: root.cancel()
                Keys.onReturnPressed: root.choose(win.modelData.name)
                Keys.onEnterPressed: root.choose(win.modelData.name)

                // затемнення + легка підсвітка вибраного монітора
                Rectangle {
                    anchors.fill: parent
                    color: Theme.color.scrim
                    opacity: root.hoverScreen === String(win.modelData.name) ? 0.42 : 0.58
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: root.d(3)
                    border.color: Theme.color.primary
                    opacity: root.hoverScreen === String(win.modelData.name) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.hoverScreen = String(win.modelData.name)
                    onExited: if (root.hoverScreen === String(win.modelData.name)) root.hoverScreen = ""
                    onClicked: root.choose(win.modelData.name)
                }

                // картка з прев'ю
                ElevationShadow {
                    id: card
                    level: 5
                    radius: Theme.shape.dialog
                    color: Theme.color.surfaceContainerLow

                    readonly property real cardWidth: Math.min(win.width - root.d(72), root.d(660))
                    width: cardWidth
                    height: Math.min(win.height - root.d(72), root.d(520))
                    anchors.centerIn: parent
                    scale: root.hoverScreen === String(win.modelData.name) ? 1.015 : 1
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: root.d(18)
                        spacing: root.d(12)

                        // заголовок
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.d(12)

                            Rectangle {
                                width: root.d(38); height: root.d(38)
                                radius: Theme.shape.card
                                color: Theme.color.primaryContainer
                                Text {
                                    anchors.centerIn: parent
                                    text: "screen_share"
                                    font.family: Theme.type.icons
                                    font.pixelSize: root.d(21)
                                    color: Theme.color.fgPrimaryContainer
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                ThemedText {
                                    Layout.fillWidth: true
                                    text: root.heading
                                    style: Theme.type.titleMedium
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                                ThemedText {
                                    Layout.fillWidth: true
                                    text: root.standalone ? Lang.t("ui.picker.pickScreenHint")
                                                          : Lang.t("ui.portal.chooseScreen")
                                    style: Theme.type.bodySmall
                                    color: Theme.color.fgSurfaceVariant
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }
                            Rectangle {
                                visible: win.focused
                                width: focusedText.implicitWidth + root.d(18)
                                height: root.d(26)
                                radius: Theme.shape.chip
                                color: Theme.color.secondaryContainer
                                ThemedText {
                                    id: focusedText
                                    anchors.centerIn: parent
                                    text: Lang.t("ui.portal.currentScreen")
                                    style: Theme.type.labelSmall
                                    color: Theme.color.fgSecondaryContainer
                                }
                            }
                        }

                        // прев'ю монітора
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.shape.card
                            color: Theme.color.surfaceContainerHigh
                            clip: true
                            border.width: 1
                            border.color: root.hoverScreen === String(win.modelData.name)
                                ? Theme.color.primary : Theme.color.outlineVariant

                            Image {
                                id: preview
                                anchors.fill: parent
                                anchors.margins: root.d(6)
                                source: win.ready ? ("file://" + win.shotPath + "?t=" + Date.now()) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: false
                            }
                            ThemedText {
                                anchors.centerIn: parent
                                visible: !win.ready
                                text: Lang.t("ui.portal.loading")
                                style: Theme.type.bodyMedium
                                color: Theme.color.fgSurfaceVariant
                            }
                            // накладка «поділитися цим екраном» при наведенні
                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(Theme.color.primary.r, Theme.color.primary.g,
                                               Theme.color.primary.b, 0.10)
                                opacity: root.hoverScreen === String(win.modelData.name) ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                Column {
                                    anchors.centerIn: parent
                                    spacing: root.d(8)
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "screen_share"
                                        font.family: Theme.type.icons
                                        font.pixelSize: root.d(44)
                                        color: Theme.color.primary
                                    }
                                    ThemedText {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.standalone ? Lang.t("ui.picker.useScreen")
                                                              : Lang.t("ui.portal.shareThisScreen")
                                        style: Theme.type.titleSmall
                                        color: Theme.color.primary
                                    }
                                }
                            }
                        }

                        // інфо + кнопки
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.d(10)

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                ThemedText {
                                    Layout.fillWidth: true
                                    text: String(win.modelData.name)
                                    style: Theme.type.titleSmall
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                                ThemedText {
                                    Layout.fillWidth: true
                                    text: Math.round(win.modelData.width) + " × " + Math.round(win.modelData.height)
                                        + "  ·  " + (win.modelData.devicePixelRatio || 1).toFixed(2) + "×"
                                    style: Theme.type.bodySmall
                                    color: Theme.color.fgSurfaceVariant
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }
                            DialogButton {
                                label: root.standalone ? Lang.t("ui.picker.useScreen")
                                                       : Lang.t("ui.portal.shareThisScreen")
                                primary: true
                                onClicked: root.choose(win.modelData.name)
                            }
                            DialogButton {
                                label: Lang.t("ui.portal.cancel")
                                onClicked: root.cancel()
                            }
                        }
                    }
                }
            }
        }
    }

    component DialogButton: Rectangle {
        id: btn
        property string label: ""
        property bool primary: false
        signal clicked()

        implicitWidth: btnText.implicitWidth + root.d(38)
        implicitHeight: root.d(40)
        radius: Theme.shape.button
        color: btn.primary
            ? (hover.hovered ? Theme.mix(Theme.color.primary, Theme.color.fgSurface, 0.08)
                             : Theme.color.primary)
            : (hover.hovered ? Theme.stateLayer(Theme.color.surfaceContainer,
                                                Theme.color.fgSurface, 0.08) : "transparent")
        border.width: btn.primary ? 0 : 1
        border.color: Theme.color.outline

        ThemedText {
            id: btnText
            anchors.centerIn: parent
            text: btn.label
            style: Theme.type.labelLarge
            emphasized: true
            color: btn.primary ? Theme.color.fgPrimary : Theme.color.fgSurface
        }
        HoverHandler { id: hover }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
}
