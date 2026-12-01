import "root:/theme"
import QtQuick

// LinearFrame — плоска панель із 1px контуром і кутовими засічками.
// Замість тіні — рамка; замість округлення — кутові «креслярські» мітки.
//
//   LinearFrame {
//       LinearLabel { value: "SYSTEM" }
//       ...
//   }
Rectangle {
    id: root

    property bool brackets: ThemeLinear.bracket > 0
    property bool grid: false
    property color bracketColor: ThemeLinear.accent
    property color panelColor: ThemeLinear.panel
    property color lineColor: ThemeLinear.line
    property real pad: Theme.space.md
    property string edge: "none"            // none | top | bottom | left | right
    default property alias content: body.data

    radius: Theme.shape.card
    color: panelColor
    border.width: ThemeLinear.hairline
    border.color: lineColor

    LinearGrid {
        anchors.fill: parent
        visible: root.grid
        opacity: 0.75
        z: -1
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.pad
        clip: true
    }

    // ── кутові засічки ──
    Repeater {
        model: 4
        Item {
            required property int index
            readonly property bool right: index === 1 || index === 3
            readonly property bool bottom: index >= 2
            width: ThemeLinear.bracket
            height: ThemeLinear.bracket
            x: right ? root.width - width : 0
            y: bottom ? root.height - height : 0
            visible: root.brackets

            Rectangle {
                width: ThemeLinear.bracket
                height: ThemeLinear.hairline
                color: root.bracketColor
                y: parent.bottom ? parent.height - height : 0
                x: parent.right ? parent.width - width : 0
            }
            Rectangle {
                width: ThemeLinear.hairline
                height: ThemeLinear.bracket
                color: root.bracketColor
                x: parent.right ? parent.width - width : 0
                y: parent.bottom ? parent.height - height : 0
            }
        }
    }

    // ── акцентний край ──
    Rectangle {
        visible: root.edge !== "none"
        color: ThemeLinear.accent
        width: root.edge === "left" || root.edge === "right" ? 2 : parent.width
        height: root.edge === "top" || root.edge === "bottom" ? 2 : parent.height
        x: root.edge === "right" ? parent.width - width : 0
        y: root.edge === "bottom" ? parent.height - height : 0
    }
}
