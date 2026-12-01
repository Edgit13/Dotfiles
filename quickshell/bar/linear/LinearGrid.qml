import "root:/theme"
import QtQuick

// LinearGrid — фонова «міліметрова» сітка. Малюється на Canvas, не створює
// сотні Rectangle, тож безпечна навіть на великому локскріні.
Item {
    id: root

    property real step: Math.round(26 * Theme.settings.uiScale)
    property int majorEvery: 5
    property color lineColor: ThemeLinear.grid
    property color majorColor: ThemeLinear.alpha(ThemeLinear.line, 0.42)
    property bool major: true
    clip: true
    visible: ThemeLinear.showGrid

    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
    onStepChanged: canvas.requestPaint()
    onMajorChanged: canvas.requestPaint()
    onLineColorChanged: canvas.requestPaint()
    onMajorColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const s = Math.max(8, root.step)
            ctx.lineWidth = 1

            ctx.strokeStyle = root.lineColor
            ctx.beginPath()
            for (let x = 0.5; x < width; x += s) {
                ctx.moveTo(x, 0)
                ctx.lineTo(x, height)
            }
            for (let y = 0.5; y < height; y += s) {
                ctx.moveTo(0, y)
                ctx.lineTo(width, y)
            }
            ctx.stroke()

            if (!root.major || root.majorEvery < 2) return
            const m = s * root.majorEvery
            ctx.strokeStyle = root.majorColor
            ctx.beginPath()
            for (let x = 0.5; x < width; x += m) {
                ctx.moveTo(x, 0)
                ctx.lineTo(x, height)
            }
            for (let y = 0.5; y < height; y += m) {
                ctx.moveTo(0, y)
                ctx.lineTo(width, y)
            }
            ctx.stroke()
        }
    }
}
