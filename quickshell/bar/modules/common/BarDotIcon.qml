import "root:/theme"
import "root:/punktum"
import QtQuick

// BarDotIcon — точкова іконка Edots для бару (DotIcon) стандартного розміру.
// Той самий контракт, що й BarIcon: name замість text, size, color, м'яка поява при зміні.
Item {
    id: root

    property string name: "edots"
    property int size: BarTheme.type.iconS
    property color color: Theme.color.fgSurface
    property bool animate: true

    implicitWidth: size
    implicitHeight: size

    DotIcon {
        anchors.centerIn: parent
        name: root.name
        size: root.size
        ink: root.color
    }

    property bool _ready: false
    Component.onCompleted: _ready = true

    onNameChanged: if (_ready && animate && ThemeMotion.enabled) glyphSwap.restart()

    SequentialAnimation {
        id: glyphSwap
        NumberAnimation {
            target: root
            property: "opacity"
            from: 0.25
            to: 1
            duration: ThemeMotion.duration("stateChange")
            easing.type: Easing.BezierSpline
            easing.bezierCurve: ThemeMotion.curveFor("stateChange")
        }
    }
}
