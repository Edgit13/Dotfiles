import "root:/theme"
import QtQuick

// AuroraWave — багатошарова «північна» хвиля історії CPU/RAM.
// Material/Punktum: плавні градієнтні шари + світіння.
// Nothing: точкова матриця. Linear: тонкі лінії зі скан-променем.
Item {
    id: root

    property var cpuHist: []
    property var ramHist: []
    property bool active: true
    property real phase: 0

    readonly property bool nothingDesign: Theme.settings.nothing
    readonly property bool linearDesign: Theme.linear
    readonly property real lastCpu: cpuHist && cpuHist.length > 0 ? Number(cpuHist[cpuHist.length - 1]) : 0
    readonly property real lastRam: ramHist && ramHist.length > 0 ? Number(ramHist[ramHist.length - 1]) : 0
    readonly property color cpuInk: lastCpu >= 85 ? Theme.color.error : Theme.color.primary
    readonly property color ramInk: lastRam >= 85 ? Theme.color.error : Theme.color.tertiary

    Timer {
        interval: 55
        repeat: true
        running: root.active && ThemeMotion.enabled
        onTriggered: {
            root.phase += 0.03
            if (root.phase > Math.PI * 400) root.phase = 0
            canvas.requestPaint()
        }
    }

    onCpuHistChanged: canvas.requestPaint()
    onRamHistChanged: canvas.requestPaint()
    onCpuInkChanged: canvas.requestPaint()
    onRamInkChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            const w = width, h = height
            if (w <= 0 || h <= 0) return
            ctx.clearRect(0, 0, w, h)

            const padL = 2, padR = 2, padT = 8, padB = 4
            const plotW = Math.max(1, w - padL - padR)
            const plotH = Math.max(1, h - padT - padB)
            const ph = root.phase
            const nothing = root.nothingDesign
            const linear = root.linearDesign

            function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

            // ── горизонтальна сітка ──
            const rows = 4
            for (let r = 1; r <= rows; r++) {
                const gy = padT + plotH * (r / rows)
                if (nothing) {
                    for (let x = padL; x < w - padR; x += 8) {
                        ctx.beginPath()
                        ctx.arc(x, gy, 0.8, 0, Math.PI * 2)
                        ctx.fillStyle = rgba(Theme.color.fgSurface, 0.16)
                        ctx.fill()
                    }
                } else {
                    ctx.beginPath()
                    ctx.moveTo(padL, gy)
                    ctx.lineTo(w - padR, gy)
                    ctx.strokeStyle = rgba(Theme.color.fgSurface, linear ? 0.10 : 0.07)
                    ctx.lineWidth = linear ? 1 : 1
                    ctx.stroke()
                }
            }

            // ── допоміжні функції серії ──
            function pointsFor(hist) {
                if (!hist || hist.length < 1) return []
                const total = 60
                const step = plotW / (total - 1)
                const n = Math.min(hist.length, total)
                const x0 = padL + plotW - (n - 1) * step
                const pts = []
                for (let i = 0; i < n; i++) {
                    const v = Math.max(0, Math.min(100, Number(hist[hist.length - n + i]) || 0))
                    pts.push({
                        x: x0 + i * step,
                        y: padT + (1 - v / 100) * plotH
                    })
                }
                return pts
            }

            function traceSmooth(pts) {
                ctx.beginPath()
                if (pts.length === 0) return
                ctx.moveTo(pts[0].x, pts[0].y)
                for (let i = 0; i < pts.length - 1; i++) {
                    const p0 = pts[i], p1 = pts[i + 1]
                    const mx = (p0.x + p1.x) / 2
                    ctx.bezierCurveTo(mx, p0.y, mx, p1.y, p1.x, p1.y)
                }
            }

            function drawSeries(hist, col, isCpu) {
                const pts = pointsFor(hist)
                if (pts.length === 0) return
                const baseY = padT + plotH
                const last = pts[pts.length - 1]

                if (nothing) {
                    // точкова хвиля: крапки + тонка зв'язка
                    if (pts.length > 1) {
                        ctx.beginPath()
                        traceSmooth(pts)
                        ctx.strokeStyle = rgba(col, 0.28)
                        ctx.lineWidth = 1
                        ctx.stroke()
                    }
                    for (let i = 0; i < pts.length; i++) {
                        const p = pts[i]
                        const recent = i >= pts.length - 4
                        const rr = recent ? 2.1 : 1.35
                        ctx.beginPath()
                        ctx.arc(p.x, p.y, rr, 0, Math.PI * 2)
                        ctx.fillStyle = rgba(col, recent ? 0.95 : 0.62)
                        ctx.fill()
                        if (recent) {
                            ctx.beginPath()
                            ctx.arc(p.x, p.y, rr * 2.2, 0, Math.PI * 2)
                            ctx.fillStyle = rgba(col, 0.12)
                            ctx.fill()
                        }
                    }
                } else if (linear) {
                    if (pts.length > 1) {
                        traceSmooth(pts)
                        ctx.strokeStyle = rgba(col, 0.92)
                        ctx.lineWidth = 1.5
                        ctx.lineJoin = "round"
                        ctx.lineCap = "round"
                        ctx.stroke()
                    }
                    // маркер останньої точки
                    ctx.beginPath()
                    ctx.arc(last.x, last.y, 2.2, 0, Math.PI * 2)
                    ctx.fillStyle = rgba(col, 0.98)
                    ctx.fill()
                    ctx.beginPath()
                    ctx.arc(last.x, last.y, 5, 0, Math.PI * 2)
                    ctx.strokeStyle = rgba(col, 0.35)
                    ctx.lineWidth = 1
                    ctx.stroke()
                } else {
                    // заповнення під кривою
                    if (pts.length > 1) {
                        traceSmooth(pts)
                        ctx.lineTo(last.x, baseY)
                        ctx.lineTo(pts[0].x, baseY)
                        ctx.closePath()
                        const grad = ctx.createLinearGradient(0, padT, 0, baseY)
                        const shimmer = 0.03 * Math.sin(ph + (isCpu ? 0 : 1.2))
                        grad.addColorStop(0, rgba(col, (isCpu ? 0.34 : 0.24) + shimmer))
                        grad.addColorStop(0.65, rgba(col, (isCpu ? 0.12 : 0.08)))
                        grad.addColorStop(1, rgba(col, 0))
                        ctx.fillStyle = grad
                        ctx.fill()

                        // світіння лінії
                        traceSmooth(pts)
                        ctx.strokeStyle = rgba(col, 0.14)
                        ctx.lineWidth = 7
                        ctx.lineJoin = "round"
                        ctx.lineCap = "round"
                        ctx.stroke()

                        // основна лінія
                        traceSmooth(pts)
                        ctx.strokeStyle = rgba(col, 0.95)
                        ctx.lineWidth = isCpu ? 2.4 : 1.9
                        ctx.stroke()
                    }
                    // пульсуюча точка на останньому значенні
                    const pulse = 0.55 + 0.45 * Math.sin(ph * 2.1 + (isCpu ? 0 : 1.7))
                    ctx.beginPath()
                    ctx.arc(last.x, last.y, 4 + pulse * 3, 0, Math.PI * 2)
                    ctx.fillStyle = rgba(col, 0.16 * pulse)
                    ctx.fill()
                    ctx.beginPath()
                    ctx.arc(last.x, last.y, 2.4, 0, Math.PI * 2)
                    ctx.fillStyle = rgba(col, 0.98)
                    ctx.fill()
                }
            }

            drawSeries(root.ramHist, root.ramInk, false)
            drawSeries(root.cpuHist, root.cpuInk, true)

            // ── м'який скан-промінь (не для Nothing) ──
            if (!nothing && root.active) {
                const sx = padL + ((ph * 0.55) % 1) * plotW
                const sw = Math.max(18, plotW * 0.06)
                const scan = ctx.createLinearGradient(sx - sw, 0, sx + sw, 0)
                scan.addColorStop(0, rgba(Theme.color.fgSurface, 0))
                scan.addColorStop(0.5, rgba(Theme.color.fgSurface, linear ? 0.07 : 0.045))
                scan.addColorStop(1, rgba(Theme.color.fgSurface, 0))
                ctx.fillStyle = scan
                ctx.fillRect(sx - sw, padT, sw * 2, plotH)
            }
        }
    }
}
