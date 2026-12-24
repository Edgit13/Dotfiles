import "root:/theme"
import QtQuick

// DotBackdrop — тиха сітка з крапок як фактура панелі.
// Малюється ПОТРОХУ: за кадр лише стільки рядків, скільки вміщається у бюджет часу (ThemePunktum.dotBudgetMs),
// решта — у наступних кадрах. Тож на слабкому ПК панель не підвисає, поки фактура малюється.
// Вимкнути: Settings → Вигляд → «Поступові крапки» (тоді все малюється за один раз).
Canvas {
    id: root

    property color dotColor: Theme.color.fgSurface
    property real pitch: ThemePunktum.texturePitch
    property real dotRadius: 1.1
    opacity: ThemePunktum.textures ? ThemePunktum.texture : 0     // light: без фактури
    antialiasing: true

    property int _row: 0            // наступний рядок, який ще не намальовано
    property bool _fresh: true      // перший кадр нового проходу очищає полотно
    function restart() { _fresh = true; _row = 0; requestPaint() }
    // requestPaint() усередині onPaint наступного кадру не планує — продовжуємо таймером
    Timer { id: next; interval: 1; onTriggered: root.requestPaint() }

    onDotColorChanged: restart()
    onPitchChanged: restart()
    // панелі відкриваються анімацією розміру: перемальовуємо, лише коли розмір заспокоївся
    Timer { id: settle; interval: 140; onTriggered: root.restart() }
    onWidthChanged: settle.restart()
    onHeightChanged: settle.restart()
    Connections {
        target: ThemePunktum
        function onTexturesChanged() { root.restart() }
    }

    onPaint: {
        const ctx = getContext("2d")
        if (_fresh) { ctx.clearRect(0, 0, width, height); _fresh = false }
        if (!ThemePunktum.textures || width <= 0 || height <= 0 || pitch < 4) return
        const t0 = Date.now()
        const budget = ThemePunktum.dotBudgetMs
        ctx.fillStyle = dotColor
        ctx.beginPath()
        let row = _row
        while (true) {
            const y = pitch / 2 + row * pitch
            if (y >= height) { row = -1; break }
            for (let x = pitch / 2; x < width; x += pitch) {
                ctx.moveTo(x + dotRadius, y)
                ctx.arc(x, y, dotRadius, 0, Math.PI * 2, false)
            }
            row++
            if (Date.now() - t0 > budget) break
        }
        ctx.fill()
        if (row >= 0) { _row = row; next.start() } else { _row = 0 }
    }
}
