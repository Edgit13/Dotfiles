import "root:/theme"
import "root:/settings"
import QtQuick

// ConnectionSwitch — нижній перемикач екранів Wi-Fi ↔ Bluetooth
Item {
    id: root

    property string current: "wifi"
    property color wifiAccent: Theme.color.primary
    property color btAccent: Theme.color.primary

    signal selected(string mode)

    readonly property bool nothingDesign: Theme.settings.nothing
    readonly property bool linearDesign: Theme.linear
    readonly property color activeAccent: current === "wifi" ? wifiAccent : btAccent
    readonly property color onAccent: Theme.readableOn(activeAccent)
    readonly property real pad: dp(3)
    readonly property real halfW: (width - pad * 2) / 2

    function dp(v) { return Theme.components.dp(v) }

    implicitWidth: dp(212)
    implicitHeight: dp(30)

    Rectangle {
        anchors.fill: parent
        radius: root.linearDesign || root.nothingDesign ? root.dp(3) : height / 2
        color: Theme.alpha(Theme.color.surfaceContainerHighest,
            root.linearDesign ? 0.40 : root.nothingDesign ? 0.65 : 0.82)
        border.width: root.linearDesign || root.nothingDesign ? 1 : 0
        border.color: Theme.alpha(Theme.color.fgSurface, 0.18)
    }

    Rectangle {
        id: thumb
        y: root.pad
        height: parent.height - root.pad * 2
        width: root.halfW
        x: root.pad + (root.current === "bluetooth" ? root.halfW : 0)
        radius: root.linearDesign || root.nothingDesign ? root.dp(2) : height / 2
        color: root.activeAccent
        Behavior on x { MotionAnimation { role: "move" } }
        Behavior on color { MotionColorAnimation { role: "stateChange" } }
    }

    Repeater {
        model: [
            { mode: "wifi", icon: "wifi", label: Lang.t("ui.res.graph.wifi") },
            { mode: "bluetooth", icon: "bluetooth", label: Lang.t("ui.res.graph.bluetooth") }
        ]

        Item {
            id: seg
            required property var modelData
            readonly property bool active: root.current === seg.modelData.mode
            readonly property bool hovered: segMouse.containsMouse

            y: 0
            width: root.halfW
            height: root.height
            x: root.pad + (seg.modelData.mode === "bluetooth" ? root.halfW : 0)

            Row {
                anchors.centerIn: parent
                spacing: root.dp(5)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: seg.modelData.icon
                    font {
                        family: Theme.type.icons
                        pixelSize: root.dp(15)
                    }
                    color: seg.active ? root.onAccent
                        : seg.hovered ? Theme.color.fgSurface : Theme.color.fgSurfaceVariant
                    Behavior on color { MotionColorAnimation { role: "stateChange" } }
                }

                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: seg.modelData.label
                    style: Theme.type.labelSmall
                    emphasized: seg.active
                    color: seg.active ? root.onAccent
                        : seg.hovered ? Theme.color.fgSurface : Theme.color.fgSurfaceVariant
                    Behavior on color { MotionColorAnimation { role: "stateChange" } }
                }
            }

            MouseArea {
                id: segMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.selected(seg.modelData.mode)
            }
        }
    }
}
