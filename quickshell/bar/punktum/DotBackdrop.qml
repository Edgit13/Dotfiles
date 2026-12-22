import "root:/theme"
import QtQuick

// DotBackdrop — тиха сітка з крапок як фактура панелі (малюється один раз на розмір/колір).
Canvas {
    id: root

    property color dotColor: Theme.color.fgSurface
    property real pitch: ThemePunktum.texturePitch
    property real dotRadius: 1.1
    opacity: ThemePunktum.texture
    antialiasing: true

    onDotColorChanged: requestPaint()
    onPitchChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        if (width <= 0 || height <= 0 || pitch < 4) return
        ctx.fillStyle = dotColor
        ctx.beginPath()
        for (let y = pitch / 2; y < height; y += pitch)
            for (let x = pitch / 2; x < width; x += pitch) {
                ctx.moveTo(x + dotRadius, y)
                ctx.arc(x, y, dotRadius, 0, Math.PI * 2, false)
            }
        ctx.fill()
    }
}
