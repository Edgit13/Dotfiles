import "root:/theme"
import "root:/settings"
import QtQuick

// ConnectionHub — фокусне ядро для окремих екранів Wi-Fi / Bluetooth:
// центральний хаб із назвою активної мережі/пристрою та анімованим
// ореолом. Material — градієнтні хвилі й орбітальна дуга; Nothing —
// точкові кільця-матриці; Linear — тонкі кола, поділки й кутові скоби.
Item {
    id: root

    property string icon: "wifi"
    property string title: ""
    property string subtitle: ""
    property color accent: Theme.color.primary
    property bool active: true
    property bool alert: false
    property real hubSize: dp(108)

    readonly property bool nothingDesign: Theme.settings.nothing
    readonly property bool linearDesign: Theme.linear

    property real phase: 0
    property real spin: 0

    function dp(v) { return Theme.components.dp(v) }

    implicitWidth: hubSize + dp(72)
    implicitHeight: hubSize + dp(72)

    Timer {
        interval: 50
        repeat: true
        running: root.active && ThemeMotion.enabled
        onTriggered: {
            root.phase += root.alert ? 0.036 : 0.024
            if (root.phase > 1) root.phase -= 1
            root.spin += root.alert ? 0.16 : 0.09
            if (root.spin > Math.PI * 200) root.spin = 0
            canvas.requestPaint()
        }
    }

    onAccentChanged: canvas.requestPaint()
    onAlertChanged: canvas.requestPaint()
    onActiveChanged: canvas.requestPaint()
    onHubSizeChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
    onNothingDesignChanged: canvas.requestPaint()
    onLinearDesignChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d")
            const w = width, h = height
            if (w <= 0 || h <= 0) return
            ctx.clearRect(0, 0, w, h)

            const cx = w / 2, cy = h / 2
            const R = root.hubSize / 2
            const m = Math.min(w, h)
            const maxR = m / 2 - root.dp(2)
            const acc = root.accent
            const nothing = root.nothingDesign
            const linear = root.linearDesign
            const ph = root.phase
            const sp = root.spin
            const TAU = Math.PI * 2

            function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
            function dot(x, y, r, col) {
                ctx.beginPath()
                ctx.arc(x, y, r, 0, TAU)
                ctx.fillStyle = col
                ctx.fill()
            }
            function ring(radius, col, alpha, lw) {
                ctx.beginPath()
                ctx.arc(cx, cy, radius, 0, TAU)
                ctx.strokeStyle = rgba(col, alpha)
                ctx.lineWidth = lw
                ctx.stroke()
            }
            function arc(radius, a0, len, col, alpha, lw, cap) {
                ctx.beginPath()
                ctx.arc(cx, cy, radius, a0, a0 + len)
                ctx.strokeStyle = rgba(col, alpha)
                ctx.lineWidth = lw
                ctx.lineCap = cap || "butt"
                ctx.stroke()
            }

            if (nothing) {
                // ── Nothing: точкові кільця з біжучими акцентами ──
                for (let j = 0; j < 3; j++) {
                    const rr = R + root.dp(6) + j * root.dp(12)
                    if (rr > maxR) continue
                    const n = 42 + j * 8
                    const dir = j % 2 === 0 ? 1 : -1
                    const base = sp * 0.35 * dir
                    for (let i = 0; i < n; i++) {
                        const a = i / n * TAU + base
                        let hi = Math.cos(a * 3 - sp * 1.4 * dir + j * 1.7)
                        hi = Math.max(0, hi)
                        hi = hi * hi * hi
                        const alpha = 0.10 + hi * 0.62
                        dot(cx + Math.cos(a) * rr, cy + Math.sin(a) * rr,
                            root.dp(1.15 + 0.5 * hi), rgba(acc, alpha))
                    }
                }
                // велика рухома точка на зовнішній орбіті
                const oa = sp * 0.9
                const orr = R + root.dp(30)
                if (orr < maxR) dot(cx + Math.cos(oa) * orr, cy + Math.sin(oa) * orr,
                    root.dp(2.1), rgba(acc, 0.95))
            } else if (linear) {
                // ── Linear: тонкі кола, поділки, скан-дуга, кутові скоби ──
                ring(R + root.dp(8), acc, 0.34, 1)
                ring(R + root.dp(19), acc, 0.16, 1)
                for (let i = 0; i < 36; i++) {
                    const a = i / 36 * TAU
                    const long = i % 6 === 0
                    const r1 = maxR - (long ? root.dp(5) : root.dp(2))
                    const r2 = maxR
                    ctx.beginPath()
                    ctx.moveTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1)
                    ctx.lineTo(cx + Math.cos(a) * r2, cy + Math.sin(a) * r2)
                    ctx.strokeStyle = rgba(acc, long ? 0.42 : 0.18)
                    ctx.lineWidth = 1
                    ctx.stroke()
                }
                const scanR = R + root.dp(13)
                arc(scanR, sp, 1.25, acc, 0.9, 1.6, "round")
                arc(scanR, sp + Math.PI, 0.45, acc, 0.28, 1, "round")
                dot(cx + Math.cos(sp + 1.25) * scanR,
                    cy + Math.sin(sp + 1.25) * scanR, root.dp(2), rgba(acc, 0.95))
                // кутові скоби навколо квадратного хаба
                const s = R + root.dp(6)
                const l = root.dp(7)
                ctx.strokeStyle = rgba(acc, 0.55)
                ctx.lineWidth = 1.2
                for (let q = 0; q < 4; q++) {
                    const sx = q % 2 === 0 ? -1 : 1
                    const sy = q < 2 ? -1 : 1
                    const x = cx + sx * s, y = cy + sy * s
                    ctx.beginPath()
                    ctx.moveTo(x - sx * l, y)
                    ctx.lineTo(x, y)
                    ctx.lineTo(x, y - sy * l)
                    ctx.stroke()
                }
            } else {
                // ── Material / Punktum: сяйво, хвилі, орбітальна дуга ──
                const halo = ctx.createRadialGradient(cx, cy, R * 0.75, cx, cy, maxR)
                halo.addColorStop(0, rgba(acc, 0.24))
                halo.addColorStop(0.55, rgba(acc, 0.07))
                halo.addColorStop(1, rgba(acc, 0))
                ctx.fillStyle = halo
                ctx.beginPath()
                ctx.arc(cx, cy, maxR, 0, TAU)
                ctx.fill()

                // поділки по краю
                for (let i = 0; i < 48; i++) {
                    const a = i / 48 * TAU
                    const long = i % 4 === 0
                    const r1 = maxR - (long ? root.dp(4) : root.dp(2))
                    ctx.beginPath()
                    ctx.moveTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1)
                    ctx.lineTo(cx + Math.cos(a) * maxR, cy + Math.sin(a) * maxR)
                    ctx.strokeStyle = rgba(acc, long ? 0.24 : 0.10)
                    ctx.lineWidth = 1
                    ctx.stroke()
                }

                // розбіжні хвилі
                const waveSpan = maxR - R - root.dp(3)
                for (let i = 0; i < 3; i++) {
                    const p = (ph + i / 3) % 1
                    const rr = R + root.dp(3) + p * waveSpan
                    const alpha = (1 - p) * (1 - p) * 0.44
                    ring(rr, acc, alpha, 1.2 + (1 - p) * 1.4)
                }

                // орбітальна дуга + супутники
                const orbitR = R + (maxR - R) * 0.66
                arc(orbitR, sp, 1.1, acc, 0.62, 2.4, "round")
                arc(orbitR, sp + Math.PI, 0.48, acc, 0.24, 1.4, "round")
                dot(cx + Math.cos(sp) * orbitR, cy + Math.sin(sp) * orbitR,
                    root.dp(2.2), rgba(acc, 0.95))
                dot(cx + Math.cos(sp + Math.PI + 0.48) * orbitR,
                    cy + Math.sin(sp + Math.PI + 0.48) * orbitR,
                    root.dp(1.6), rgba(acc, 0.7))
            }
        }
    }

    // ── сам хаб ──
    Item {
        id: hub
        anchors.centerIn: parent
        width: root.hubSize
        height: root.hubSize
        z: 2

        readonly property real hubRadius: root.linearDesign ? root.dp(4)
            : root.nothingDesign ? width * 0.24 : width / 2

        Rectangle {
            anchors.fill: parent
            radius: hub.hubRadius
            color: Theme.color.surfaceContainerHigh
            border.width: root.linearDesign ? 1 : 1.5
            border.color: Theme.alpha(root.accent, root.linearDesign ? 0.85 : 0.55)
        }

        // м'який акцентний градієнт (Material / Punktum)
        Rectangle {
            anchors.fill: parent
            radius: hub.hubRadius
            visible: !root.nothingDesign && !root.linearDesign
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Theme.alpha(root.accent, Theme.dark ? 0.30 : 0.16)
                }
                GradientStop {
                    position: 0.55
                    color: Theme.alpha(root.accent, Theme.dark ? 0.10 : 0.05)
                }
                GradientStop {
                    position: 1.0
                    color: Theme.alpha(root.accent, 0.01)
                }
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - root.dp(18)
            spacing: root.dp(1)

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.icon
                font {
                    family: Theme.type.icons
                    pixelSize: root.dp(27)
                }
                color: root.accent
                horizontalAlignment: Text.AlignHCenter
            }

            ThemedText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.title
                style: Theme.type.labelMedium
                emphasized: true
                color: Theme.color.fgSurface
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            ThemedText {
                visible: root.subtitle.length > 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.subtitle
                style: Theme.type.labelSmall
                color: Theme.color.fgSurfaceVariant
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }
    }
}
