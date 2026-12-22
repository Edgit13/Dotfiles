import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Battery ring — 24 dots.
CustomWidget {
    id: root
    Component.onCompleted: PowerService.subscribe()
    Component.onDestruction: PowerService.unsubscribe()
    readonly property real level: PowerService.level
    readonly property bool low: level < 20 && !PowerService.charging

    Item {
        id: ring
        anchors.fill: parent
        readonly property real radius: Math.min(width, height) / 2 - root.unit * 0.03
        Repeater {
            model: 24
            Rectangle {
                required property int index
                readonly property real a: index * Math.PI / 12
                width: root.unit * 0.05
                height: width
                radius: width / 2
                x: ring.width / 2 + Math.sin(a) * ring.radius - width / 2
                y: ring.height / 2 - Math.cos(a) * ring.radius - height / 2
                color: root.low ? Theme.color.error : root.accentColor
                opacity: index < Math.round(root.level / 100 * 24) ? 1 : 0.15
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
        }
        Column {
            anchors.centerIn: parent
            spacing: 0
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: PowerService.hasBattery ? Math.round(root.level) : "AC"
                color: root.onColor
                font { family: ThemePunktum.dot; pixelSize: root.unit * 0.3; weight: Font.Black }
            }
            Text {
                visible: root.opt("showState", true) && PowerService.hasBattery
                anchors.horizontalCenter: parent.horizontalCenter
                text: PowerService.charging ? "bolt" : PowerService.full ? "check" : "battery_std"
                color: root.onColor
                opacity: 0.7
                font { family: Theme.type.icons; pixelSize: root.unit * 0.12 }
            }
        }
    }
}
