import "root:/theme"
import QtQuick

// ResourceBar — рядок «підпис · смуга · %» для ResourcesWidget у стилі bars.
Item {
    id: br

    property string label: ""
    property real value: 0              // 0..1
    property real unit: 200             // розмір віджета (як root.unit)
    property color onColor: "white"     // колір тексту
    property color barColor: "white"    // колір заливки

    width: parent ? parent.width : 100
    height: unit * 0.1

    ThemedText {
        anchors.verticalCenter: parent.verticalCenter
        text: br.label
        style: Theme.type.labelMedium
        font.pixelSize: br.unit * 0.06
        color: Theme.alpha(br.onColor, 0.75)
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: br.unit * 0.17
        width: parent.width - x - br.unit * 0.17
        height: br.unit * 0.05; radius: height / 2
        color: Theme.alpha(br.onColor, 0.16)
        Rectangle {
            width: Math.max(parent.height, parent.width * Math.max(0, Math.min(1, br.value)))
            height: parent.height; radius: height / 2
            color: br.barColor
            Behavior on width { MotionAnimation { role: "stateChange" } }
        }
    }
    ThemedText {
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        text: Math.round(br.value * 100) + "%"
        style: Theme.type.labelMedium
        font.pixelSize: br.unit * 0.06
        emphasized: true
        color: br.onColor
    }
}
