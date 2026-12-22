import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Dot ticker — Doto text on a loop.
CustomWidget {
    id: root
    readonly property string msg: root.opt("text", "") !== "" ? root.opt("text", "") : "EDOTS  ●  "
    Text { id: measure; visible: false; text: root.msg; font { family: ThemePunktum.dot; pixelSize: root.unit * 0.26; weight: Font.Black } }

    Item {
        anchors.fill: parent
        clip: true
        Row {
            id: strip
            height: parent.height
            Repeater {
                model: Math.ceil(root.contentItem.width / Math.max(8, measure.width)) + 2
                Text {
                    height: strip.height
                    verticalAlignment: Text.AlignVCenter
                    text: root.msg
                    color: root.onColor
                    renderType: Text.NativeRendering
                    font: measure.font
                }
            }
            NumberAnimation on x {
                from: 0
                to: -measure.width
                duration: Math.max(1500, measure.width * (14 - root.opt("speed", 4)) * 9)
                loops: Animation.Infinite
                running: measure.width > 0 && root.visible && !Theme.motion.reduced
            }
        }
    }
}
