import "root:/theme"
import QtQuick

// LinearBrackets — чотири кутові засічки (креслярські «crop marks»).
// Накладається поверх рамки; не бере участі в layout.
Item {
    id: root

    property color color: ThemeLinear.accent
    property real length: ThemeLinear.bracket
    property bool topLeft: true
    property bool topRight: true
    property bool bottomLeft: true
    property bool bottomRight: true
    property real inset: 0

    Repeater {
        model: 4
        Item {
            id: corner
            required property int index
            readonly property bool isRight: index === 1 || index === 3
            readonly property bool isBottom: index >= 2
            readonly property bool shown: isRight ? (isBottom ? root.bottomRight : root.topRight)
                                                : (isBottom ? root.bottomLeft : root.topLeft)
            visible: shown && root.length > 0
            width: root.length
            height: root.length
            x: isRight ? root.width - width - root.inset : root.inset
            y: isBottom ? root.height - height - root.inset : root.inset

            Rectangle {
                width: root.length
                height: ThemeLinear.hairline
                color: root.color
                x: 0
                y: corner.isBottom ? parent.height - height : 0
            }
            Rectangle {
                width: ThemeLinear.hairline
                height: root.length
                color: root.color
                x: corner.isRight ? parent.width - width : 0
                y: 0
            }
        }
    }
}
