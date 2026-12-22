import qs.theme
import qs.punktum
import qs.services
import qs.widgets.desktop
import QtQuick
import Quickshell

// Moon phase — a 15x15 dot disc.
CustomWidget {
    id: root
    SystemClock { id: clk; precision: SystemClock.Minutes }
    readonly property real period: 29.530588
    readonly property real age: (((clk.date.getTime() - Date.UTC(2000, 0, 6, 18, 14)) / 86400000) % period + period) % period
    readonly property real theta: 2 * Math.PI * age / period
    readonly property real phi: theta > Math.PI ? 2 * Math.PI - theta : theta
    readonly property bool waxing: age < period / 2
    readonly property bool flip: root.opt("south", false)
    readonly property int n: 15
    readonly property real cell: Math.min(root.contentItem.width, root.contentItem.height) / n

    Grid {
        anchors.centerIn: parent
        columns: root.n
        Repeater {
            model: root.n * root.n
            Item {
                required property int index
                readonly property real nx: ((index % root.n) - (root.n - 1) / 2) / ((root.n - 1) / 2)
                readonly property real ny: (Math.floor(index / root.n) - (root.n - 1) / 2) / ((root.n - 1) / 2)
                readonly property real edge: Math.cos(root.phi) * Math.sqrt(Math.max(0, 1 - ny * ny))
                readonly property real sx: root.flip ? -nx : nx
                readonly property bool inside: nx * nx + ny * ny <= 1.02
                readonly property bool lit: root.waxing ? sx >= edge : sx <= -edge
                width: root.cell
                height: root.cell
                Rectangle {
                    visible: parent.inside
                    anchors.centerIn: parent
                    width: root.cell * 0.62
                    height: width
                    radius: width / 2
                    color: parent.lit ? root.onColor : root.accentColor
                    opacity: parent.lit ? 1 : 0.16
                }
            }
        }
    }
}
