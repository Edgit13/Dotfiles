import "root:/theme"
import QtQuick

// DotParallax — напіврастрове тло для екранів, де важлива плавність (локскрін).
//
// DotField перемальовує Canvas на CPU при кожному русі курсора — на весь екран це блокує GUI-потік.
// Тут навпаки: растр малюється ОДИН раз (і ще раз лише при зміні розміру/кольору/сили), а «пік поля»
// рухається за курсором ГПУ-зсувом двох готових текстур у протилежні боки (так само, як паралакс у LockNothing).
//   • полотно у overscan разів більше за екран, малюється в половинній роздільності (м'яке й дешеве)
//   • зсув = (пік − 0.5) · розмір екрана; другий шар зсувається дзеркально
//   • point(x, y) тягне пік до курсора, release() повертає в центр
Item {
    id: root

    property real cell: 18
    property real density: 0.55
    property color colorA: Theme.color.fgSurface
    property color colorB: Theme.color.outline
    property real alphaB: 0.8
    property bool twoLayers: ThemePunktum.twoLayers
    property bool animated: ThemePunktum.animated
    property real fx: 0.5                 // куди тягнемо пік поля, 0.15 .. 0.85
    property real fy: 0.5
    readonly property real overscan: 1.7  // 1 + 2·0.35: рівно вистачає для зсуву пік-центру до 0.15/0.85
    readonly property real res: 0.5       // роздільність малювання відносно розміру полотна

    clip: true

    Behavior on fx { enabled: root.animated; NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
    Behavior on fy { enabled: root.animated; NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }

    function point(x, y) {
        if (width <= 0 || height <= 0) return
        fx = Math.max(0.15, Math.min(0.85, x / width))
        fy = Math.max(0.15, Math.min(0.85, y / height))
    }
    function release() { fx = 0.5; fy = 0.5 }

    // перемальовуємо лише коли розмір «заспокоївся» (під час анімації розміру не лагаємо)
    Timer { id: settle; interval: 160; onTriggered: root.restartAll() }
    function repaint() { settle.restart() }
    function restartAll() { layerA.restart(); layerB.restart() }
    onWidthChanged: repaint()
    onHeightChanged: repaint()
    onCellChanged: repaint()
    onDensityChanged: repaint()
    onColorAChanged: repaint()
    onColorBChanged: repaint()
    onAlphaBChanged: repaint()
    Connections {
        target: ThemePunktum
        function onFieldCellScaleChanged() { root.repaint() }
        function onTwoLayersChanged() { root.repaint() }
    }

    component Layer: Canvas {
        property color col: "white"
        property real alpha: 1
        property real angle: 15
        property real shift: 1                       // +1: за курсором, −1: дзеркально
        property int _step: 0                        // скільки рядків растру вже намальовано
        property bool _fresh: true
        function restart() { _fresh = true; _step = 0; requestPaint() }
        // requestPaint() усередині onPaint наступного кадру не планує — продовжуємо таймером
        Timer { id: next; interval: 1; onTriggered: parent.requestPaint() }
        // полотно фізично менше (res), а на екран розтягується GPU-масштабом: дешевше малювати й тримати в пам'яті
        width: Math.round(root.width * root.overscan * root.res)
        height: Math.round(root.height * root.overscan * root.res)
        scale: 1 / root.res
        transformOrigin: Item.Center
        x: (root.width - width) / 2 + shift * (root.fx - 0.5) * root.width
        y: (root.height - height) / 2 + shift * (root.fy - 0.5) * root.height
        onPaint: {
            const ctx = getContext("2d")
            const W = width, H = height
            if (_fresh) { ctx.clearRect(0, 0, W, H); _fresh = false }
            if (W <= 1 || H <= 1) return
            const cell = Math.max(3, root.cell * ThemePunktum.fieldCellScale * root.res)
            const a = angle * Math.PI / 180
            const c = Math.cos(a), s = Math.sin(a)
            const n = Math.ceil(Math.sqrt(W * W + H * H) / cell)
            const t0 = Date.now()
            const budget = ThemePunktum.dotBudgetMs
            const total = 2 * n
            let step = _step
            ctx.globalAlpha = alpha
            ctx.fillStyle = col
            ctx.beginPath()
            while (step < total) {
                // порядок рядків «від центра»: 0, 1, -1, 2, -2 … — поле розростається з піка
                const i = (step % 2 === 1) ? (step + 1) / 2 : -(step / 2)
                step++
                for (let j = -n; j < n; j++) {
                    const x = W / 2 + (i * c - j * s) * cell
                    const y = H / 2 + (i * s + j * c) * cell
                    if (x < -cell || y < -cell || x > W + cell || y > H + cell) continue
                    const dx = (x - W / 2) / W
                    const dy = (y - H / 2) / H * (H / W) * 1.25
                    const d = Math.sqrt(dx * dx + dy * dy) * root.overscan
                    let v = Math.max(0, 1 - d * (2.2 - root.density * 1.2))
                    v = v * v * (3 - 2 * v)
                    const r = cell * 0.72 * Math.sqrt(v)
                    if (r > 0.4) {
                        ctx.moveTo(x + r, y)
                        ctx.arc(x, y, r, 0, Math.PI * 2, false)
                    }
                }
                if (Date.now() - t0 > budget) break      // решту — у наступних кадрах
            }
            ctx.fill()
            ctx.globalAlpha = 1.0
            _step = step
            if (step < total) next.start()
        }
    }

    Layer { id: layerA; col: root.colorA; alpha: 1.0; angle: 15; shift: 1 }
    Layer { id: layerB; visible: root.twoLayers; col: root.colorB; alpha: root.alphaB; angle: 75; shift: -1 }
}
