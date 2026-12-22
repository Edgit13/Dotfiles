import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Volume dots.
CustomWidget {
    id: root
    Component.onCompleted: AudioService.subscribe()
    Component.onDestruction: AudioService.unsubscribe()
    readonly property var sink: AudioService.defaultSink
    readonly property real vol: sink ? Math.max(0, Math.min(100, sink.volume)) : 0
    readonly property bool muted: sink ? sink.muted : false
    function setPct(p) { if (sink) AudioService.setSinkVolume(sink.name, Math.round(Math.max(0, Math.min(100, p)))) }

    Row {
        anchors.centerIn: parent
        spacing: root.unit * 0.08
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.muted || root.vol === 0 ? "volume_off" : root.vol < 50 ? "volume_down" : "volume_up"
            color: root.muted ? Theme.alpha(root.onColor, 0.5) : root.onColor
            font { family: Theme.type.icons; pixelSize: root.unit * 0.2 }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.sink) AudioService.toggleSinkMute(root.sink.name)
            }
        }
        Item {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            width: root.contentItem.width * 0.62
            height: root.unit * 0.18
            DotMeter {
                anchors.fill: parent
                value: root.muted ? 0 : root.vol / 100
                count: Math.round(root.opt("dots", 20))
                dot: Math.max(3, track.width / (count * 1.7))
                color: root.accentColor
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onPressed: m => root.setPct(m.x / width * 100)
                onPositionChanged: m => { if (pressed) root.setPct(m.x / width * 100) }
                onWheel: w => root.setPct(root.vol + (w.angleDelta.y > 0 ? 5 : -5))
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(root.vol)
            color: root.onColor
            font { family: ThemePunktum.dot; pixelSize: root.unit * 0.17; weight: Font.Black }
        }
    }
}
