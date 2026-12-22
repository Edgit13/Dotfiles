import "root:/theme"
import QtQuick

// DotField — напіврастрове поле з крапок: два шари (15° і 75°), радіус росте біля «центра поля».
//   track: true  — центр плавно йде за курсором над елементом
//   auto:  true  — центр повільно дрейфує сам (екрани очікування, лоадери)
// Малює лише поки видимий; коли поле заспокоїлось — таймер зупиняється.
Item {
    id: root

    property bool auto: false
    property bool track: true
    property real cell: 13
    property real density: 0.6              // 0..1: чим більше, тим ширше поле
    property color colorA: Theme.color.fgSurface
    property color colorB: Theme.color.outline
    property real alphaB: 0.9
    property real driftSpeed: 1             // 1 = спокійно
    readonly property bool running: visible && width > 0 && height > 0 && !Theme.motion.reduced

    property real fx: 0.5
    property real fy: 0.5
    property real tx: 0.5
    property real ty: 0.5

    function repaint() { canvas.requestPaint() }
    onColorAChanged: repaint()
    onColorBChanged: repaint()
    onAlphaBChanged: repaint()
    onWidthChanged: repaint()
    onHeightChanged: repaint()
    onDensityChanged: repaint()
    onCellChanged: repaint()
    onVisibleChanged: if (visible) repaint()

    Timer {
        interval: 33
        repeat: true
        running: root.running && (root.auto || Math.abs(root.tx - root.fx) + Math.abs(root.ty - root.fy) > 0.002)
        onTriggered: {
            if (root.auto) {
                const t = Date.now() / 1000 * root.driftSpeed
                root.tx = 0.5 + 0.34 * Math.cos(t / 1.9)
                root.ty = 0.5 + 0.30 * Math.sin(t / 2.5)
            }
            const e = root.auto ? 0.05 : 0.12
            root.fx += (root.tx - root.fx) * e
            root.fy += (root.ty - root.fy) * e
            canvas.requestPaint()
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.track && !root.auto
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onPositionChanged: function (m) {
            root.tx = Math.max(0, Math.min(1, m.x / Math.max(1, root.width)))
            root.ty = Math.max(0, Math.min(1, m.y / Math.max(1, root.height)))
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            const W = width, H = height
            ctx.clearRect(0, 0, W, H)
            if (W <= 0 || H <= 0) return
            const cell = Math.max(4, root.cell)

            function layer(color, alpha, angle, cx, cy) {
                const a = angle * Math.PI / 180
                const c = Math.cos(a), s = Math.sin(a)
                const n = Math.ceil(Math.sqrt(W * W + H * H) / cell)
                ctx.globalAlpha = alpha
                ctx.fillStyle = color
                ctx.beginPath()
                for (let i = -n; i < n; i++) {
                    for (let j = -n; j < n; j++) {
                        const x = W / 2 + (i * c - j * s) * cell
                        const y = H / 2 + (i * s + j * c) * cell
                        if (x < -cell || y < -cell || x > W + cell || y > H + cell) continue
                        const dx = (x - cx * W) / W
                        const dy = (y - cy * H) / H * (H / W) * 1.25
                        const d = Math.sqrt(dx * dx + dy * dy)
                        let v = Math.max(0, 1 - d * (2.2 - root.density * 1.2))
                        v = v * v * (3 - 2 * v)
                        const r = cell * 0.72 * Math.sqrt(v)
                        if (r > 0.4) {
                            ctx.moveTo(x + r, y)
                            ctx.arc(x, y, r, 0, Math.PI * 2, false)
                        }
                    }
                }
                ctx.fill()
            }
            layer(root.colorA, 1.0, 15, root.fx, root.fy)
            layer(root.colorB, root.alphaB, 75, 1 - root.fx, 1 - root.fy)
            ctx.globalAlpha = 1.0
        }
    }
}
