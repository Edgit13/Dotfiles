import "root:/theme"
import QtQuick

// PulseBlob — «живе» ядро графіка: морфуюча форма навантаження
// + три орбітальні дуги (CPU / RAM / диск).
// Адаптується до дизайнів: Material/Punktum — градієнтна форма,
// Nothing — точкова матриця, Linear — тонкий контур зі скан-лінією.
Item {
    id: root

    property real cpu: 0
    property real ram: 0
    property real disk: 0
    property real temp: 0
    property bool active: true

    readonly property bool nothingDesign: Theme.settings.nothing
    readonly property bool linearDesign: Theme.linear
    readonly property bool alert: cpu >= 85 || ram >= 85 || disk >= 90 || temp >= 80
    readonly property color ink: alert ? Theme.color.error : Theme.color.primary
    readonly property color ink2: alert ? Theme.color.error : Theme.color.tertiary
    readonly property color ink3: Theme.color.secondary

    property real phase: 0

    Timer {
        interval: root.alert ? 32 : 48
        repeat: true
        running: root.active && ThemeMotion.enabled
        onTriggered: {
            root.phase += root.alert ? 0.06 : 0.045
            if (root.phase > Math.PI * 200) root.phase = 0
            canvas.requestPaint()
        }
    }

    onCpuChanged: canvas.requestPaint()
    onRamChanged: canvas.requestPaint()
    onDiskChanged: canvas.requestPaint()
    onTempChanged: canvas.requestPaint()
    onInkChanged: canvas.requestPaint()
    onInk2Changed: canvas.requestPaint()
    onInk3Changed: canvas.requestPaint()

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

            const cx = w / 2, cy = h / 2
            const m = Math.min(w, h)
            const maxR = m * 0.46
            const cCpu = root.cpu, cRam = root.ram, cDisk = root.disk
            const load = Math.max(0, Math.min(1, (cCpu * 0.55 + cRam * 0.30 + cDisk * 0.15) / 100))
            const baseR = m * (0.225 + 0.065 * load)
            const ph = root.phase

            function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

            function dot(x, y, r, col) {
                ctx.beginPath()
                ctx.arc(x, y, r, 0, Math.PI * 2)
                ctx.fillStyle = col
                ctx.fill()
            }

            function blobPath(cx0, cy0, r, phase0, wobble) {
                ctx.beginPath()
                const steps = 84
                const amp = wobble * (0.72 + 0.5 * load + (root.alert ? 0.25 : 0))
                for (let i = 0; i <= steps; i++) {
                    const t = i / steps * Math.PI * 2
                    const k = 1 + amp * (0.060 * Math.sin(3 * t + phase0 * 1.35)
                                      + 0.040 * Math.sin(5 * t - phase0 * 0.9)
                                      + 0.025 * Math.cos(2 * t + phase0 * 0.6))
                    const px = cx0 + Math.cos(t) * r * k
                    const py = cy0 + Math.sin(t) * r * k
                    if (i === 0) ctx.moveTo(px, py)
                    else ctx.lineTo(px, py)
                }
                ctx.closePath()
            }

            function drawRing(value, col, radius, lw, dotted) {
                const val = Math.max(0, Math.min(100, value))
                // трек
                if (dotted || root.nothingDesign) {
                    const n = 44
                    for (let i = 0; i < n; i++) {
                        const a = -Math.PI / 2 + i / n * Math.PI * 2
                        const lit = i / n < val / 100
                        dot(cx + Math.cos(a) * radius, cy + Math.sin(a) * radius,
                            lit ? lw * 0.62 : lw * 0.42,
                            lit ? rgba(col, 0.95) : rgba(col, 0.16))
                    }
                    return
                }
                ctx.beginPath()
                ctx.arc(cx, cy, radius, 0, Math.PI * 2)
                ctx.strokeStyle = rgba(col, 0.12)
                ctx.lineWidth = lw
                ctx.stroke()

                if (val > 0.5) {
                    const end = -Math.PI / 2 + Math.PI * 2 * (val / 100)
                    ctx.beginPath()
                    ctx.arc(cx, cy, radius, -Math.PI / 2, end)
                    ctx.strokeStyle = rgba(col, 0.95)
                    ctx.lineWidth = lw
                    ctx.lineCap = "round"
                    ctx.stroke()
                    // яскрава точка на кінці дуги
                    dot(cx + Math.cos(end) * radius, cy + Math.sin(end) * radius,
                        lw * 0.72, rgba(Theme.color.fgSurface, 0.95))
                }
                if (root.linearDesign) {
                    // дрібні поділки на треку
                    for (let k = 0; k < 24; k++) {
                        const a = k / 24 * Math.PI * 2
                        const r1 = radius - lw * 0.9, r2 = radius + lw * 0.9
                        ctx.beginPath()
                        ctx.moveTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1)
                        ctx.lineTo(cx + Math.cos(a) * r2, cy + Math.sin(a) * r2)
                        ctx.strokeStyle = rgba(col, 0.22)
                        ctx.lineWidth = 1
                        ctx.stroke()
                    }
                }
            }

            // ── м'яке сяйво ──
            if (!root.linearDesign) {
                const halo = ctx.createRadialGradient(cx, cy, baseR * 0.55, cx, cy, maxR)
                halo.addColorStop(0, rgba(root.ink, root.nothingDesign ? 0.12 : 0.20))
                halo.addColorStop(0.65, rgba(root.ink2, root.nothingDesign ? 0.04 : 0.08))
                halo.addColorStop(1, rgba(root.ink, 0))
                ctx.fillStyle = halo
                ctx.beginPath()
                ctx.arc(cx, cy, maxR, 0, Math.PI * 2)
                ctx.fill()
            }

            // ── орбітальні дуги ──
            const lwOuter = root.linearDesign ? 1.4 : (root.nothingDesign ? 2.2 : 3.2)
            drawRing(cCpu, root.ink, maxR, lwOuter, root.nothingDesign)
            drawRing(cRam, root.ink2, maxR * 0.885, lwOuter * 0.86, root.nothingDesign)
            drawRing(cDisk, root.ink3, maxR * 0.77, lwOuter * 0.74, root.nothingDesign)

            // ── центральна форма ──
            if (root.nothingDesign) {
                // точкова матриця: контур + кілька внутрішніх орбіт точок
                for (let ringI = 0; ringI < 4; ringI++) {
                    const rr = baseR * (0.42 + ringI * 0.19)
                    const steps = 34 + ringI * 10
                    const wob = ringI === 3 ? 1 : 0
                    for (let i = 0; i < steps; i++) {
                        const t = i / steps * Math.PI * 2
                        const k = 1 + wob * (0.06 * Math.sin(3 * t + ph * 1.35)
                                           + 0.04 * Math.sin(5 * t - ph * 0.9)
                                           + 0.025 * Math.cos(2 * t + ph * 0.6))
                        const px = cx + Math.cos(t) * rr * k
                        const py = cy + Math.sin(t) * rr * k
                        const wave = 0.55 + 0.45 * Math.sin(t * 3 + ph * 1.4 + ringI)
                        dot(px, py, 1.15 + 0.55 * wave, rgba(root.ink, 0.35 + 0.55 * wave))
                    }
                }
                // ядро — велика точка
                dot(cx, cy, baseR * 0.16, rgba(root.ink, 0.9))
            } else if (root.linearDesign) {
                blobPath(cx, cy, baseR, ph, 0.55)
                ctx.strokeStyle = rgba(root.ink, 0.9)
                ctx.lineWidth = 1.6
                ctx.stroke()
                blobPath(cx, cy, baseR * 0.72, -ph * 0.6, 0.45)
                ctx.strokeStyle = rgba(root.ink2, 0.45)
                ctx.lineWidth = 1
                ctx.stroke()
                // скан-лінія
                const scanY = cy - baseR + ((ph * 0.45) % 1) * baseR * 2
                ctx.beginPath()
                ctx.moveTo(cx - baseR * 1.1, scanY)
                ctx.lineTo(cx + baseR * 1.1, scanY)
                ctx.strokeStyle = rgba(root.ink, 0.55)
                ctx.lineWidth = 1
                ctx.stroke()
                // орбітальна точка
                const ang = ph * 0.8
                dot(cx + Math.cos(ang) * maxR, cy + Math.sin(ang) * maxR, 2.1, rgba(root.ink, 0.95))
            } else {
                // глибший шар
                blobPath(cx, cy, baseR * 0.74, -ph * 0.65, 0.55)
                ctx.fillStyle = rgba(root.ink2, 0.13)
                ctx.fill()

                // основний градієнтний шар
                const grad = ctx.createLinearGradient(cx - baseR, cy - baseR, cx + baseR, cy + baseR)
                grad.addColorStop(0, rgba(root.ink, 0.62))
                grad.addColorStop(0.55, rgba(root.ink2, 0.40))
                grad.addColorStop(1, rgba(root.ink, 0.18))
                blobPath(cx, cy, baseR, ph, 1.0)
                ctx.fillStyle = grad
                ctx.fill()
                ctx.strokeStyle = rgba(root.ink, 0.78)
                ctx.lineWidth = 2
                ctx.stroke()

                // блиск у верхньому лівому секторі
                const hi = ctx.createRadialGradient(cx - baseR * 0.35, cy - baseR * 0.4, 1, cx - baseR * 0.35, cy - baseR * 0.4, baseR * 0.7)
                hi.addColorStop(0, rgba(Theme.color.fgSurface, 0.16))
                hi.addColorStop(1, rgba(Theme.color.fgSurface, 0))
                ctx.fillStyle = hi
                ctx.beginPath()
                ctx.arc(cx - baseR * 0.35, cy - baseR * 0.4, baseR * 0.7, 0, Math.PI * 2)
                ctx.fill()

                // орбітальна точка-іскра
                const ang = ph * 0.8
                dot(cx + Math.cos(ang) * maxR, cy + Math.sin(ang) * maxR, 2.4, rgba(root.ink, 0.95))
            }
        }
    }
}
