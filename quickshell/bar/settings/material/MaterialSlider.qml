pragma ComponentBehavior: Bound
import "root:/theme"
import "root:/linear"
import QtQuick

// M3 Expressive Slider: активна/неактивна частини з проміжком навколо handle.
// Linear: тонка рейка, поділки, квадратний повзунок.
Item {
    id: sl

    property real value: 0.5
    property bool enabled_: true
    property bool showValue: false
    property string suffix: ""
    property int decimals: 2
    signal moved(real v)

    readonly property real trackH: Theme.components.sliderXS
    property bool _pressed: false
    readonly property real handleW: Theme.components.sliderHandleW * (_pressed ? 0.5 : 1)
    readonly property real handleH: trackH + Theme.components.dp(12)
    readonly property real gap: Theme.components.dp(6)
    readonly property bool nothing: Theme.settings.nothing
    readonly property bool punktum: Theme.punktum

    implicitHeight: Theme.linear ? Theme.components.dp(30) : handleH + Theme.space.sm
    opacity: enabled_ ? 1 : Theme.components.disabledContent

    LinearSlider {
        visible: Theme.linear
        anchors.fill: parent
        value: sl.value
        enabled_: sl.enabled_
        showValue: sl.showValue
        suffix: sl.suffix
        decimals: sl.decimals
        onMoved: v => sl.moved(v)
    }

    Item {
        id: m3
        visible: !Theme.linear
        anchors.fill: parent

        property bool _dragging: false
        property real _dragValue: 0
        readonly property real clamped: Math.max(0, Math.min(1, sl.value))
        property real shown: _dragging ? _dragValue : clamped
        Behavior on shown { enabled: !m3._dragging; MotionAnimation { role: "move" } }

        readonly property real hx: width * Math.max(0, Math.min(1, shown))
        readonly property int segCount: Math.max(8, Math.floor((width + 5) / 10))

        function _fromMouse(mx) { return Math.max(0, Math.min(1, mx / width)) }

        // ---- Nothing: сегментований слайдер ----
        Row {
            visible: sl.nothing
            anchors.fill: parent
            spacing: 5
            Repeater {
                model: sl.nothing ? m3.segCount : 0
                delegate: Rectangle {
                    required property int index
                    readonly property bool lit: (index + 0.5) / m3.segCount <= m3.shown
                    width: (m3.width - (m3.segCount - 1) * 5) / m3.segCount
                    height: ma.pressed ? 22 : 16
                    anchors.verticalCenter: parent.verticalCenter
                    radius: width / 2
                    color: lit ? Theme.color.primary : Theme.color.fgSurface
                    opacity: lit ? 1.0 : ThemeNothing.dotOpacityOff
                    Behavior on height  { NumberAnimation { duration: 120 } }
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                }
            }
        }

        // ---- Punktum: доріжка з крапок (дві шкали: яскрава й тьмяна) ----
        Row {
            visible: sl.punktum
            anchors.fill: parent
            spacing: 4
            Repeater {
                model: sl.punktum ? Math.max(8, Math.floor((m3.width + 4) / 11)) : 0
                delegate: Rectangle {
                    required property int index
                    readonly property int n: Math.max(8, Math.floor((m3.width + 4) / 11))
                    readonly property bool lit: (index + 0.5) / n <= m3.shown
                    width: (m3.width - (n - 1) * 4) / n
                    height: width
                    anchors.verticalCenter: parent.verticalCenter
                    radius: width / 2
                    color: lit ? Theme.color.primary : Theme.color.fgSurface
                    opacity: lit ? 1.0 : ThemePunktum.dotOff
                    Behavior on opacity { NumberAnimation { duration: ThemePunktum.ms("press") } }
                }
            }
        }

        // активна частина
        Rectangle {
            visible: !sl.nothing && !sl.punktum
            x: 0
            y: (m3.height - sl.trackH) / 2
            width: Math.max(0, m3.hx - sl.handleW / 2 - sl.gap)
            height: sl.trackH
            color: Theme.color.primary
            topLeftRadius: height / 2
            bottomLeftRadius: height / 2
            topRightRadius: Theme.shape.xs
            bottomRightRadius: Theme.shape.xs
        }

        // неактивна частина
        Rectangle {
            visible: !sl.nothing && !sl.punktum
            x: Math.min(m3.width, m3.hx + sl.handleW / 2 + sl.gap)
            y: (m3.height - sl.trackH) / 2
            width: Math.max(0, m3.width - x)
            height: sl.trackH
            color: Theme.color.secondaryContainer
            topLeftRadius: Theme.shape.xs
            bottomLeftRadius: Theme.shape.xs
            topRightRadius: height / 2
            bottomRightRadius: height / 2
        }

        // handle
        Rectangle {
            id: handle
            visible: !sl.nothing
            width: sl.handleW
            height: sl.handleH
            radius: width / 2
            x: m3.hx - width / 2
            y: (m3.height - height) / 2
            color: Theme.color.primary
            Behavior on width { MotionAnimation { role: "press" } }
        }

        // value indicator
        Rectangle {
            anchors.horizontalCenter: handle.horizontalCenter
            anchors.bottom: handle.top
            anchors.bottomMargin: Theme.space.xs
            implicitWidth: valTxt.implicitWidth + Theme.space.lg
            implicitHeight: Theme.components.chipHeight
            radius: Theme.shape.full
            color: Theme.color.inverseSurface
            opacity: sl.showValue && ma.pressed ? 1 : 0
            visible: opacity > 0.01
            scale: ma.pressed ? 1 : 0.8
            Behavior on opacity { MotionAnimation { role: "hover" } }
            Behavior on scale { MotionAnimation { role: "morph" } }
            ThemedText {
                id: valTxt
                anchors.centerIn: parent
                text: m3.shown.toFixed(sl.decimals) + sl.suffix
                style: Theme.type.labelLarge
                color: Theme.color.inverseOnSurface
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            enabled: sl.enabled_
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPressed: m => { sl._pressed = true; m3._dragging = true; m3._dragValue = m3._fromMouse(m.x) }
            onPositionChanged: m => { if (pressed) m3._dragValue = m3._fromMouse(m.x) }
            onReleased: m => {
                m3._dragValue = m3._fromMouse(m.x)
                m3._dragging = false
                sl._pressed = false
                sl.moved(m3._dragValue)
            }
            onCanceled: { m3._dragging = false; sl._pressed = false }
        }
    }
}
