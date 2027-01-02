import "root:/theme"
import "root:/settings"
import QtQuick

// HubAction — невелика дія над хабом (сканувати / оновити)
Item {
    id: root

    property string icon: "search"
    property string label: ""
    property color accent: Theme.color.primary
    property bool enabled: true
    property bool busy: false
    property real spinAngle: 0

    signal clicked()

    readonly property bool nothingDesign: Theme.settings.nothing
    readonly property bool linearDesign: Theme.linear
    readonly property bool hovered: mouse.containsMouse && root.enabled
    readonly property bool pressed: mouse.pressed && root.enabled

    function dp(v) { return Theme.components.dp(v) }

    implicitWidth: actionRow.implicitWidth + dp(22)
    implicitHeight: dp(27)
    opacity: root.enabled ? (root.hovered ? 1 : 0.88) : 0.5
    Behavior on opacity { MotionAnimation { role: "hover" } }
    Behavior on implicitWidth { MotionAnimation { role: "morph" } }

    Timer {
        interval: 40
        repeat: true
        running: root.busy && root.enabled && ThemeMotion.enabled
        onTriggered: {
            root.spinAngle += 9
            if (root.spinAngle >= 360) root.spinAngle -= 360
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.linearDesign || root.nothingDesign ? root.dp(3) : height / 2
        color: Theme.alpha(root.accent, root.pressed ? 0.24 : root.hovered ? 0.18 : 0.11)
        border.width: 1
        border.color: Theme.alpha(root.accent, root.hovered ? 0.55 : 0.32)
        Behavior on color { MotionColorAnimation { role: "hover" } }
    }

    Row {
        id: actionRow
        anchors.centerIn: parent
        spacing: root.dp(5)

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: root.dp(15)
            height: root.dp(15)

            Text {
                anchors.centerIn: parent
                text: root.icon
                font {
                    family: Theme.type.icons
                    pixelSize: root.dp(15)
                }
                color: root.accent
                rotation: root.busy ? root.spinAngle : 0
            }
        }

        ThemedText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            style: Theme.type.labelSmall
            emphasized: true
            color: root.accent
            font.family: root.linearDesign ? Theme.type.mono : Theme.type.labelSmall.family
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled && !root.busy
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
