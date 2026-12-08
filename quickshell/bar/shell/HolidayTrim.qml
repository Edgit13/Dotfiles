import "root:/theme"
import "root:/states"
import QtQuick

// HolidayTrim — a small string of lights on the screen-facing edge of the bar.
//
// It is deliberately not a layout item: no width/height request, no input
// handlers, and every light is placed on the existing bar body.  The trim
// therefore works in the full strip and the compact pill without moving a
// single module.  Islands keep the clock snowflake only.
//
// It follows the design:
//   material — soft glowing bulbs in the winter palette
//   nothing  — flat dots, red and ink only, blinking in hard steps
//   linear   — 4 px square ticks inside the strip, no glow, no motion
Item {
    id: root

    // Bar edge: top | bottom | left | right.  The lights hang on the inner
    // (screen-facing) edge, never on the outer edge.
    property string edge: "top"
    property bool vertical: false
    property int count: vertical ? 7 : 11

    readonly property string look: HolidayState.look
    readonly property real margin: Math.max(Theme.space.lg, 56)
    readonly property real span: Math.max(0, (vertical ? height : width) - margin * 2)
    readonly property real step: count > 1 ? span / (count - 1) : 0
    // Keep the lights inside the bar body.  Sitting exactly on the edge made
    // them look like chips in the border (Linear draws its accent line there).
    readonly property real inset: look === "linear" ? 9 : 7

    visible: HolidayState.active
    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    // The wire is intentionally faint: it reads as a detail, not as an extra
    // border around the bar.  Linear already draws an accent hairline, so it
    // gets ticks only.
    Rectangle {
        visible: root.look !== "linear"
        x: root.vertical ? (root.edge === "right" ? root.inset : root.width - root.inset)
                         : root.margin
        y: root.vertical ? root.margin
                         : (root.edge === "bottom" ? root.inset : root.height - root.inset)
        width: root.vertical ? 1 : root.span
        height: root.vertical ? root.span : 1
        color: HolidayState.palette[1]
        opacity: root.look === "nothing" ? 0.22 : 0.16
    }

    Repeater {
        model: root.count

        delegate: Item {
            id: bulb

            required property int index

            // 0..1, driven by the animation below; 1 whenever motion is off.
            property real twinkle: 1
            readonly property color tone: HolidayState.colorFor(index)

            width: 12
            height: 12
            x: root.vertical
               ? (root.edge === "right" ? root.inset - width / 2 : root.width - root.inset - width / 2)
               : root.margin + index * root.step - width / 2
            y: root.vertical
               ? root.margin + index * root.step - height / 2
               : (root.edge === "bottom" ? root.inset - height / 2 : root.height - root.inset - height / 2)

            opacity: HolidayState.animated && root.look !== "linear" ? twinkle : 1

            // Material: halo + bulb.
            Rectangle {
                visible: root.look === "material"
                anchors.centerIn: parent
                width: 20
                height: 20
                radius: 10
                color: bulb.tone
                opacity: 0.16
            }
            Rectangle {
                visible: root.look === "material"
                anchors.centerIn: parent
                width: 5
                height: 5
                radius: 2.5
                color: bulb.tone
            }

            // Nothing: one flat dot.
            Rectangle {
                visible: root.look === "nothing"
                anchors.centerIn: parent
                width: 4
                height: 4
                radius: 2
                color: bulb.tone
            }

            // Linear: a square tick, every other one drawn in the muted ink.
            Rectangle {
                visible: root.look === "linear"
                anchors.centerIn: parent
                width: 4
                height: 4
                radius: 0
                color: bulb.tone
            }

            // Material: slow, uneven breathing so the bulbs never pulse together.
            SequentialAnimation {
                running: root.visible && HolidayState.animated && root.look === "material"
                loops: Animation.Infinite
                NumberAnimation {
                    target: bulb
                    property: "twinkle"
                    to: 0.45
                    duration: 1200 + bulb.index * 110
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: bulb
                    property: "twinkle"
                    to: 1.0
                    duration: 1200 + bulb.index * 110
                    easing.type: Easing.InOutSine
                }
            }

            // Nothing: hard steps, like a glyph LED.
            SequentialAnimation {
                running: root.visible && HolidayState.animated && root.look === "nothing"
                loops: Animation.Infinite
                PropertyAction { target: bulb; property: "twinkle"; value: 1 }
                PauseAnimation { duration: 900 + (bulb.index % 4) * 350 }
                PropertyAction { target: bulb; property: "twinkle"; value: 0.25 }
                PauseAnimation { duration: 450 }
            }
        }
    }
}
