import QtQuick
import "dotglyphs.js" as Glyphs

// DotIcon — іконки Edots, намальовані крапками. Ті самі малюнки, що в SVG/PNG пакеті (qml/punktum/dotglyphs.js).
//   DotIcon { name: "resources"; size: 48; ink: Theme.color.fgSurface }
//   DotIcon { name: "settings"; size: 96; tile: true }          // з плиткою, як іконка додатка
// Імена: edots installer files player picker tasks resources settings audio-studio screentool clipboard wallpapers
//        diagnostics widgets launcher keybinds updates display game lock notifications polkit media dock
// Малюється один раз (≤256 крапок) і лише при зміні імені, розміру чи кольору — на ГПУ не коштує нічого.
Item {
    id: root

    property string name: "edots"
    property real size: 32
    property color ink: "#ececef"            // яскрава крапка (середня й слабка — її прозорі версії)
    property bool tile: false
    property color tileColor: "#0d0d0f"
    property bool ghost: tile                 // тьмяна сітка під малюнком
    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    onNameChanged: canvas.requestPaint()
    onSizeChanged: canvas.requestPaint()
    onInkChanged: canvas.requestPaint()
    onTileChanged: canvas.requestPaint()
    onTileColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            const W = width
            ctx.clearRect(0, 0, W, W)
            if (W < 4) return
            if (root.tile) {
                const r = W * 28 / 128
                ctx.fillStyle = root.tileColor
                ctx.beginPath()
                ctx.moveTo(r, 0); ctx.lineTo(W - r, 0); ctx.quadraticCurveTo(W, 0, W, r)
                ctx.lineTo(W, W - r); ctx.quadraticCurveTo(W, W, W - r, W)
                ctx.lineTo(r, W); ctx.quadraticCurveTo(0, W, 0, W - r)
                ctx.lineTo(0, r); ctx.quadraticCurveTo(0, 0, r, 0)
                ctx.fill()
            }
            const pitch = root.tile ? W * 6.4 / 128 : W / 16
            const m = (W - 16 * pitch) / 2
            const small = W <= 32
            const rad = small ? [0, 0.30, 0.46, 0.52] : [0, 0.21, 0.37, 0.45]
            const alpha = [0, 0.32, 0.62, 1.0]
            const rows = Glyphs.get(root.name)
            for (let level = 1; level <= 3; level++) {
                ctx.globalAlpha = alpha[level]
                ctx.fillStyle = root.ink
                ctx.beginPath()
                for (let y = 0; y < 16; y++) {
                    for (let x = 0; x < 16; x++) {
                        const c = rows[y].charAt(x)
                        const v = c === "#" ? 3 : c === "o" ? 2 : c === "." ? 1 : 0
                        if (v !== level) continue
                        const cx = m + (x + 0.5) * pitch, cy = m + (y + 0.5) * pitch, r = rad[level] * pitch
                        ctx.moveTo(cx + r, cy)
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                    }
                }
                ctx.fill()
            }
            if (root.ghost && !small) {
                ctx.globalAlpha = 0.085
                ctx.fillStyle = root.ink
                ctx.beginPath()
                for (let y = 0; y < 16; y++) {
                    for (let x = 0; x < 16; x++) {
                        if (rows[y].charAt(x) !== " ") continue
                        const cx = m + (x + 0.5) * pitch, cy = m + (y + 0.5) * pitch, r = 0.13 * pitch
                        ctx.moveTo(cx + r, cy)
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                    }
                }
                ctx.fill()
            }
            ctx.globalAlpha = 1.0
        }
    }
}
