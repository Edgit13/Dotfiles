import "root:/theme"
import QtQuick

// LinearSlider — тонка рейка з поділками і квадратним повзунком.
// API сумісний з MaterialSlider: value / enabled_ / showValue / suffix / decimals / moved.
Item {
    id: sl

    property real value: 0.5
    property bool enabled_: true
    property bool showValue: false
    property string suffix: ""
    property int decimals: 2
    signal moved(real v)

    readonly property real clamped: Math.max(0, Math.min(1, value))
    property bool _dragging: false
    property real _dragValue: 0
    property real shown: _dragging ? _dragValue : clamped
    readonly property real hx: width * Math.max(0, Math.min(1, shown))
    readonly property bool hot: ma.containsMouse || _dragging
    readonly property int tickCount: 9

    implicitHeight: Theme.components.dp(30)
    opacity: enabled_ ? 1 : Theme.components.disabledContent

    Behavior on shown {
        enabled: !sl._dragging
        NumberAnimation { duration: ThemeLinear.ms("move"); easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeLinear.curveStd }
    }

    function _fromMouse(mx) { return Math.max(0, Math.min(1, mx / Math.max(1, width))) }

    // ── поділки ──
    Row {
        visible: ThemeLinear.showTicks
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: ThemeLinear.tick
        Repeater {
            model: sl.tickCount
            Item {
                id: tickCell
                required property int index
                width: (sl.width - (sl.tickCount - 1) * ThemeLinear.tickGap) / sl.tickCount
                height: ThemeLinear.tick
                Rectangle {
                    width: ThemeLinear.hairline
                    height: tickCell.index % 4 === 0 ? ThemeLinear.tick : Math.round(ThemeLinear.tick * 0.55)
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    color: (tickCell.index / (sl.tickCount - 1)) <= sl.shown ? ThemeLinear.accentLine : ThemeLinear.tickColor
                    opacity: (tickCell.index / (sl.tickCount - 1)) <= sl.shown ? 1 : 0.55
                }
            }
        }
    }

    // ── неактивна рейка ──
    Rectangle {
        x: 0
        y: Math.round((sl.height - height) / 2)
        width: sl.width
        height: 2
        radius: 1
        color: ThemeLinear.alpha(ThemeLinear.ink, 0.12)
    }

    // ── активна рейка ──
    Rectangle {
        x: 0
        y: Math.round((sl.height - height) / 2)
        width: sl.hx
        height: 2
        radius: 1
        color: ThemeLinear.accent
    }

    // ── повзунок ──
    Rectangle {
        id: handle
        width: sl.hot ? 14 : 12
        height: width
        x: Math.round(sl.hx - width / 2)
        y: Math.round((sl.height - height) / 2)
        radius: width / 2
        color: ThemeLinear.accent
        Behavior on width { NumberAnimation { duration: ThemeLinear.ms("press") } }
    }

    // ── значення ──
    Rectangle {
        anchors.horizontalCenter: handle.horizontalCenter
        anchors.bottom: handle.top
        anchors.bottomMargin: Theme.space.xs
        implicitWidth: val.implicitWidth + Theme.space.sm * 2
        implicitHeight: Theme.components.tooltipHeight
        radius: Theme.shape.tooltip
        color: ThemeLinear.panel
        border.width: ThemeLinear.hairline
        border.color: ThemeLinear.accentLine
        visible: sl.showValue && (sl.hot || sl._dragging)
        opacity: visible ? 1 : 0
        Text {
            id: val
            anchors.centerIn: parent
            text: sl.shown.toFixed(sl.decimals) + sl.suffix
            color: ThemeLinear.accent
            font.family: Theme.type.data.family
            font.pixelSize: Theme.type.data.size
            font.weight: 500
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: sl.enabled_
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: m => { sl._dragging = true; sl._dragValue = sl._fromMouse(m.x) }
        onPositionChanged: m => { if (pressed) sl._dragValue = sl._fromMouse(m.x) }
        onReleased: m => {
            sl._dragValue = sl._fromMouse(m.x)
            sl._dragging = false
            sl.moved(sl._dragValue)
        }
        onCanceled: sl._dragging = false
    }
}
