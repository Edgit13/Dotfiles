pragma ComponentBehavior: Bound

import "root:/theme"
import "root:/settings"
import "root:/services"
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// WidgetPickerStage — вміст огляду віджетів:
//   • ліворуч — зменшений і зсунутий прев'ю екрана (шпалери + справжні віджети);
//   • праворуч — піддон-віяло: рівна сторона flush до правого бортика екрана,
//     діагональ дивиться в бік десктопа (широка вгорі → вузька внизу),
//     торкається top / bottom / right; пункти — живі прев'ю віджетів, не текст.
Item {
    id: stage

    property string hoverKind: ""
    property real intro: 0
    property int layoutRev: 0
    property int fanRev: 0
    property string wallpaperUrl: ""
    // наведення / взаємодія з прев'ю десктопа
    property bool deskHot: false
    property bool deskDragging: false
    property string deskDragKind: ""
    property bool deskResizing: false
    property string deskResizeKind: ""
    property real deskResizeScale: 1
    readonly property bool deskActive: deskHot || deskDragging || deskResizing

    // внутрішній масштаб сцени (контент 1:1 зменшений у прев'ю)
    readonly property real previewScale: 0.48
    // базовий розмір кадру (без boost) — завжди той самий аспект, що й екран
    readonly property real previewW: width * previewScale
    readonly property real previewH: height * previewScale
    readonly property real previewX: deskActive ? width * 0.068 : width * 0.060
    readonly property real previewY: deskActive
        ? (height - previewH) * 0.44
        : (height - previewH) * 0.55
    readonly property real previewRight: previewX + previewW
    // зум тільки через scale, щоб width/height не роз’їжджались і не було чорної смуги
    readonly property real previewBoost: deskActive ? 1.07 : 1.0

    // зона пікера справа від прев'ю (базовий розмір, віяло не стрибає при zoom)
    readonly property real zoneX: (width * 0.04 + previewW) + width * 0.018
    // рівна (вертикальна) сторона піддона — прилипає до правого краю екрана
    readonly property real zoneRight: width - width * 0.012
    readonly property real zoneW: Math.max(1, zoneRight - zoneX)

    readonly property real wedgeTop: height * 0.04
    readonly property real wedgeBot: height * 0.96
    // права грань — вертикальна, flush з правим бортиком
    readonly property real wedgeRight: zoneRight
    // ліва грань — діагональ (широка вгорі → вузька внизу), дивиться в бік десктопа
    readonly property real wedgeLeftTop: zoneX + zoneW * 0.02
    readonly property real wedgeLeftBot: zoneX + zoneW * 0.58
    // сумісність зі старими формулами (центр + half)
    readonly property real wedgeCenterTop: (wedgeLeftTop + wedgeRight) / 2
    readonly property real wedgeCenterBot: (wedgeLeftBot + wedgeRight) / 2
    readonly property real wedgeHalfTop: (wedgeRight - wedgeLeftTop) / 2
    readonly property real wedgeHalfBot: (wedgeRight - wedgeLeftBot) / 2

    // заокруглення кутів піддона
    readonly property real wedgeRadius: dp(28)
    readonly property real _wedgeH: Math.max(1, wedgeBot - wedgeTop)
    readonly property real _wedgeDx: wedgeLeftBot - wedgeLeftTop
    readonly property real _wedgeDiagLen: Math.max(1, Math.hypot(_wedgeDx, _wedgeH))
    readonly property real _wedgeUx: _wedgeDx / _wedgeDiagLen
    readonly property real _wedgeUy: _wedgeH / _wedgeDiagLen
    readonly property real _wedgeMaxR: Math.min(
        wedgeRadius,
        _wedgeH * 0.45,
        Math.max(1, wedgeRight - wedgeLeftTop) * 0.45,
        Math.max(1, wedgeRight - wedgeLeftBot) * 0.45
    )

    readonly property string wedgeSvgPath: {
        const r = _wedgeMaxR
        const ltX = wedgeLeftTop, ltY = wedgeTop
        const rtX = wedgeRight, rtY = wedgeTop
        const rbX = wedgeRight, rbY = wedgeBot
        const lbX = wedgeLeftBot, lbY = wedgeBot
        const ux = _wedgeUx, uy = _wedgeUy
        const p = (x, y) => x.toFixed(2) + " " + y.toFixed(2)
        return "M " + p(ltX + r, ltY)
            + " L " + p(rtX - r, rtY)
            + " Q " + p(rtX, rtY) + " " + p(rtX, rtY + r)
            + " L " + p(rbX, rbY - r)
            + " Q " + p(rbX, rbY) + " " + p(rbX - r, rbY)
            + " L " + p(lbX + r, lbY)
            + " Q " + p(lbX, lbY) + " " + p(lbX - ux * r, lbY - uy * r)
            + " L " + p(ltX + ux * r, ltY + uy * r)
            + " Q " + p(ltX, ltY) + " " + p(ltX + r, ltY)
            + " Z"
    }

    readonly property string badgedBoundarySvgPath: {
        const r = _wedgeMaxR
        const ux = _wedgeUx, uy = _wedgeUy
        const p = (x, y) => x.toFixed(2) + " " + y.toFixed(2)
        return "M " + p(wedgeLeftBot - ux * r, wedgeBot - uy * r)
            + " L " + p(wedgeLeftTop + ux * r, wedgeTop + uy * r)
    }

    function dp(v) { return Theme.components.dp(v) }
    function _clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    function _lerp(a, b, t) { return a + (b - a) * t }
    function _snap(v, maxV, step) {
        if (!(step > 0) || maxV <= 0) return Math.max(0, Math.min(Math.max(0, maxV), v))
        const last = Math.floor(maxV / step) * step
        return Math.max(0, Math.min(last, Math.round(v / step) * step))
    }
    function _inWedge(px, py) {
        if (py < wedgeTop || py > wedgeBot) return false
        const t = (py - wedgeTop) / Math.max(1, wedgeBot - wedgeTop)
        const left = _lerp(wedgeLeftTop, wedgeLeftBot, t)
        return px >= left && px <= wedgeRight
    }

    onWidthChanged: introAnim.restart()
    onHeightChanged: introAnim.restart()

    Component.onCompleted: {
        introAnim.start()
        Qt.callLater(forceActiveFocus)
    }

    NumberAnimation {
        id: introAnim
        target: stage
        property: "intro"
        from: 0
        to: 1
        duration: ThemeMotion.enabled ? ThemeMotion.duration("expand") : 0
        easing.type: Easing.BezierSpline
        easing.bezierCurve: ThemeMotion.curveFor("expand")
    }

    Keys.onEscapePressed: (e) => {
        WidgetsConfig.closePicker()
        e.accepted = true
    }

    FileView {
        path: Quickshell.shellPath("../config/current-wallpaper.txt")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const t = text().trim()
            stage.wallpaperUrl = t.length > 0 ? "file://" + t : ""
        }
        onTextChanged: {
            const t = text().trim()
            stage.wallpaperUrl = t.length > 0 ? "file://" + t : ""
        }
    }

    Connections {
        target: Settings
        function onChanged(cat, key, value) {
            if (cat !== "widgets") return
            stage.layoutRev++
            if (["clockStyle", "weatherStyle", "mediaStyle", "resourcesStyle"].indexOf(key) >= 0)
                stage.fanRev++
        }
    }

    // ── модель віджетів для прев'ю екрана ───────────────────────────────
    function _enabledKinds() {
        const out = []
        for (const k of WidgetsConfig.kinds)
            if (WidgetsConfig.enabledOf(k)) out.push(k)
        const items = WidgetRegistry.items || []
        for (const d of items)
            if (d && d.id && WidgetsConfig.enabledOf(d.id)) out.push(d.id)
        return out
    }

    function _buildPreviewLayout() {
        const W = stage.width, H = stage.height
        if (W <= 1 || H <= 1) return []
        const baseUnit = Theme.components.dp(200) * WidgetsConfig.scale
        const all = []
        for (const kind of stage._enabledKinds()) {
            if (kind === "media" && WidgetsConfig.mediaHideIdle && !WidgetsConfig.editing && !MediaService.has)
                continue
            const f = WidgetsConfig.sizeFactors(kind)
            const sc = WidgetsConfig.scaleOf(kind)
            const u = baseUnit * sc
            all.push({
                kind: kind,
                w: u * f[0],
                h: u * f[1],
                unit: u,
                baseUnit: baseUnit,
                baseW: baseUnit * f[0],
                baseH: baseUnit * f[1],
                scale: sc,
                free: WidgetsConfig.placementOf(kind) === "free",
                opacity: WidgetsConfig.opacity
            })
        }

        const out = []
        const auto = all.filter(function (d) { return !d.free })
        const metric = WidgetsConfig.arrange === "column" ? 1
                     : WidgetsConfig.arrange === "grid" ? 2 : 4
        const gap = Math.max(0, WidgetsConfig.spacing)
        const colW = [], rowH = []
        const placed = []
        let col = 0, row = 0, usedCols = 0, usedRows = 0
        for (const d of auto) {
            const span = (WidgetsConfig.arrange === "grid" && (d.kind === "media" || d.kind === "calendar")) ? 2 : 1
            if (col + span > metric) { col = 0; row++ }
            placed.push({ d: d, col: col, row: row, span: span })
            const share = span > 1 ? d.w / 2 : d.w
            for (let c = col; c < col + span; c++)
                colW[c] = Math.max(colW[c] || 0, share)
            rowH[row] = Math.max(rowH[row] || 0, d.h)
            usedCols = Math.max(usedCols, col + span)
            usedRows = Math.max(usedRows, row + 1)
            col += span
        }
        let clusterW = 0, clusterH = 0
        for (let c = 0; c < usedCols; c++) clusterW += (colW[c] || 0) + (c > 0 ? gap : 0)
        for (let r = 0; r < usedRows; r++) clusterH += (rowH[r] || 0) + (r > 0 ? gap : 0)

        const anchor = WidgetsConfig.anchor || "top-right"
        const m = WidgetsConfig.margin
        const ox = anchor.endsWith("left") ? m
                 : anchor.endsWith("right") ? W - clusterW - m
                 : (W - clusterW) / 2
        const oy = anchor.startsWith("top") ? m
                 : anchor.startsWith("bottom") ? H - clusterH - m
                 : (H - clusterH) / 2

        for (const p of placed) {
            let x = ox, y = oy
            for (let c = 0; c < p.col; c++) x += (colW[c] || 0) + gap
            for (let r = 0; r < p.row; r++) y += (rowH[r] || 0) + gap
            out.push(Object.assign({}, p.d, {
                x: stage._clamp(x, 0, Math.max(0, W - p.d.w)),
                y: stage._clamp(y, 0, Math.max(0, H - p.d.h))
            }))
        }
        for (const d of all) {
            if (!d.free) continue
            out.push(Object.assign({}, d, {
                x: stage._clamp(WidgetsConfig.fxOf(d.kind) * (W - d.w), 0, Math.max(0, W - d.w)),
                y: stage._clamp(WidgetsConfig.fyOf(d.kind) * (H - d.h), 0, Math.max(0, H - d.h))
            }))
        }
        return out
    }

    readonly property var previewWidgets: {
        stage.layoutRev
        WidgetRegistry.items
        return stage._buildPreviewLayout()
    }

    // ── модель діагонального віяла віджетів ─────────────────────────────
    function _fanCounts(N, rows) {
        const maxPer = 3
        const counts = []
        for (let i = 0; i < rows; i++) counts.push(1)
        let left = N - rows
        while (left > 0) {
            let best = -1, bestScore = -1
            for (let i = 0; i < rows; i++) {
                if (counts[i] >= maxPer) continue
                const score = Math.pow(rows - i, 1.4) / Math.pow(counts[i], 1.2)
                if (score > bestScore) { bestScore = score; best = i }
            }
            if (best < 0) break
            counts[best]++
            left--
        }
        return counts
    }

    function _buildFanLayout() {
        const kinds = WidgetsConfig.allKinds
        const N = kinds.length
        if (N === 0 || stage.width <= 1 || stage.height <= 1) return []
        let rows = Math.max(1, Math.ceil(N / 2.6))
        rows = Math.min(8, Math.min(N, rows))
        const counts = stage._fanCounts(N, rows)

        // трохи всередині піддона, але ближче до top/bottom бортиків
        const fanTop = stage.wedgeTop + stage.height * 0.035
        const fanBottom = stage.wedgeBot - stage.height * 0.035
        const totalH = fanBottom - fanTop
        const weights = []
        let weightSum = 0
        for (let i = 0; i < rows; i++) {
            const w = rows === 1 ? 1 : 1 - 0.52 * i / (rows - 1)
            weights.push(w)
            weightSum += w
        }

        const padRatio = 0.065
        const gapRatio = 0.14
        const out = []
        let kindIndex = 0
        let cum = 0
        for (let r = 0; r < rows; r++) {
            const count = counts[r]
            const bandH = totalH * weights[r] / weightSum
            const centerY = fanTop + cum + bandH / 2
            cum += bandH
            if (count <= 0 || kindIndex >= N) continue

            const t = stage._clamp((centerY - stage.wedgeTop) / (stage.wedgeBot - stage.wedgeTop), 0, 1)
            // піддон: права грань вертикальна, ліва — діагональ
            const left = stage._lerp(stage.wedgeLeftTop, stage.wedgeLeftBot, t)
            const right = stage.wedgeRight
            const wedgeW = Math.max(1, right - left)
            // більше відступу від діагоналі, менше від рівного правого краю
            const padL = wedgeW * 0.10
            const padR = wedgeW * 0.04
            const usableW = Math.max(1, wedgeW - padL - padR)

            const rowKinds = kinds.slice(kindIndex, kindIndex + count)
            const factors = rowKinds.map(function (k) { return WidgetsConfig.sizeFactors(k) })
            let sumWF = 0, maxHF = 0.1
            for (const f of factors) { sumWF += f[0]; maxHF = Math.max(maxHF, f[1]) }
            const denomW = sumWF + rowKinds.length * 2 * padRatio + Math.max(0, rowKinds.length - 1) * gapRatio
            const unitH = bandH * 0.80 / maxHF
            const unitW = usableW / Math.max(0.1, denomW)
            const unit = Math.max(16, Math.min(unitH, unitW))
            const pad = unit * padRatio
            const gap = unit * gapRatio
            let innerW = 0
            for (const f of factors) innerW += unit * f[0] + pad * 2
            innerW += gap * Math.max(0, rowKinds.length - 1)
            // притискаємо ряд до правої рівної сторони
            let curX = right - padR - innerW
            if (curX < left + padL) curX = left + padL

            for (let j = 0; j < rowKinds.length; j++) {
                const f = factors[j]
                const w = unit * f[0], h = unit * f[1]
                const itemW = w + pad * 2, itemH = h + pad * 2
                out.push({
                    kind: rowKinds[j],
                    x: curX,
                    y: centerY - itemH / 2,
                    w: w, h: h,
                    itemW: itemW, itemH: itemH,
                    unit: unit, pad: pad,
                    order: kindIndex + j
                })
                curX += itemW + gap
            }
            kindIndex += count
        }
        return out
    }

    readonly property var fanItems: {
        stage.fanRev
        WidgetRegistry.items
        return stage._buildFanLayout()
    }

    // ── затемнення + прев'ю екрана ──────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        opacity: stage.intro
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha(ThemeColors.scrim, Theme.settings.resolvedDark ? 0.72 : 0.46) }
            GradientStop { position: 0.55; color: Theme.alpha(ThemeColors.scrim, Theme.settings.resolvedDark ? 0.58 : 0.32) }
            GradientStop { position: 1.0; color: Theme.alpha(ThemeColors.surfaceContainerLowest, Theme.settings.resolvedDark ? 0.82 : 0.60) }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 0
        onClicked: (e) => {
            // клік поза піддоном і поза прев'ю — закрити
            if (stage._inWedge(e.x, e.y)) return
            if (e.x >= stage.previewX && e.x <= stage.previewRight
                && e.y >= stage.previewY && e.y <= stage.previewY + stage.previewH)
                return
            WidgetsConfig.closePicker()
        }
    }

    // ── прев'ю десктопа: при наведенні вирівнюється, трохи росте; можна тягати віджети ──
    Item {
        id: previewPlane
        x: stage.previewX
        y: stage.previewY
        width: stage.previewW
        height: stage.previewH
        opacity: Math.min(1, stage.intro * 1.35)
        // intro + boost тільки через scale — розмір кадру фіксований, без чорних смуг
        scale: (0.92 + 0.08 * stage.intro) * stage.previewBoost
        transformOrigin: Item.Center
        z: stage.deskActive ? 40 : 5

        Behavior on x { MotionAnimation { role: "move" } }
        Behavior on y { MotionAnimation { role: "move" } }
        Behavior on scale { MotionAnimation { role: "expand" } }

        // підказка під прев'ю
        ThemedText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            anchors.topMargin: stage.dp(14)
            opacity: stage.deskActive ? 1 : 0.55
            text: stage.deskDragging
                ? Lang.t("ui.widgets.picker.moving").replace("{n}", WidgetsConfig.nameOf(stage.deskDragKind))
                : stage.deskResizing
                    ? Lang.t("ui.widgets.picker.resizing")
                        .replace("{n}", WidgetsConfig.nameOf(stage.deskResizeKind))
                        .replace("{p}", Math.round(stage.deskResizeScale * 100))
                    : (stage.deskActive
                        ? Lang.t("ui.widgets.picker.hintActive")
                        : Lang.t("ui.widgets.picker.hintIdle"))
            style: Theme.type.labelMedium
            color: ThemeColors.fgSurfaceVariant
            Behavior on opacity { MotionAnimation { role: "hover" } }
        }

        Item {
            id: previewTilt
            anchors.fill: parent

            HoverHandler {
                id: deskHoverHandler
                onHoveredChanged: {
                    if (hovered) {
                        deskExitTimer.stop()
                        stage.deskHot = true
                    } else if (!stage.deskDragging && !stage.deskResizing) {
                        deskExitTimer.restart()
                    }
                }
            }

            Timer {
                id: deskExitTimer
                interval: 80
                onTriggered: {
                    if (!deskHoverHandler.hovered && !stage.deskDragging && !stage.deskResizing)
                        stage.deskHot = false
                }
            }

            // кути нахилу: у спокої — 3D, при наведенні — вирівнюється в 0
            property real yaw: stage.deskActive ? 0 : -8
            property real pitch: stage.deskActive ? 0 : 3
            Behavior on yaw { MotionAnimation { role: "expand" } }
            Behavior on pitch { MotionAnimation { role: "expand" } }

            transform: [
                Rotation {
                    origin.x: previewTilt.width / 2
                    origin.y: previewTilt.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: previewTilt.yaw
                },
                Rotation {
                    origin.x: previewTilt.width / 2
                    origin.y: previewTilt.height / 2
                    axis { x: 1; y: 0; z: 0 }
                    angle: previewTilt.pitch
                }
            ]

            // тінь під «екраном»
            Rectangle {
                x: -stage.dp(10)
                y: stage.dp(14)
                width: parent.width + stage.dp(20)
                height: parent.height + stage.dp(20)
                radius: Theme.shape.cardLarge
                color: Theme.alpha(ThemeColors.shadow, stage.deskActive ? 0.40 : 0.28)
                Behavior on color { MotionColorAnimation { role: "hover" } }
            }
            Rectangle {
                x: 0
                y: stage.dp(10)
                width: parent.width
                height: parent.height
                radius: Theme.shape.cardLarge
                color: Theme.alpha(ThemeColors.shadow, stage.deskActive ? 0.70 : 0.55)
                Behavior on color { MotionColorAnimation { role: "hover" } }
            }

            Item {
                id: frameClip
                anchors.fill: parent
                clip: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: frameMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Item {
                    id: scene
                    width: stage.width
                    height: stage.height
                    // фіксований масштаб = розмір кадру / екран (кадр завжди того ж аспекту)
                    scale: stage.previewScale
                    transformOrigin: Item.TopLeft

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.mix(ThemeColors.primaryContainer, ThemeColors.surfaceContainerLow, 0.35) }
                            GradientStop { position: 0.55; color: ThemeColors.surfaceContainerHigh }
                            GradientStop { position: 1.0; color: ThemeColors.surfaceContainerLow }
                        }
                    }
                    Image {
                        anchors.fill: parent
                        source: stage.wallpaperUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        visible: status === Image.Ready
                    }

                    // сітка для прив'язки віджетів (вимикається кнопкою «Сітка»)
                    Item {
                        id: gridLayer
                        anchors.fill: parent
                        visible: WidgetsConfig.grid
                        opacity: (stage.deskDragging || stage.deskResizing) ? 1.0 : 0.78
                        Behavior on opacity { MotionAnimation { role: "hover" } }

                        readonly property real step: Math.max(1, WidgetsConfig.gridSize)
                        readonly property int cols: Math.floor(scene.width / step) + 1
                        readonly property int rows: Math.floor(scene.height / step) + 1
                        readonly property real hair: 1 / stage.previewScale

                        Repeater {
                            model: gridLayer.cols
                            Rectangle {
                                required property int index
                                x: index * gridLayer.step
                                y: 0
                                width: gridLayer.hair
                                height: scene.height
                                color: Theme.alpha(ThemeColors.primary, index % 4 === 0 ? 0.40 : 0.18)
                            }
                        }
                        Repeater {
                            model: gridLayer.rows
                            Rectangle {
                                required property int index
                                x: 0
                                y: index * gridLayer.step
                                width: scene.width
                                height: gridLayer.hair
                                color: Theme.alpha(ThemeColors.primary, index % 4 === 0 ? 0.40 : 0.18)
                            }
                        }
                    }

                    // інтерактивні віджети: можна тягати й ресайзити прямо тут
                    Repeater {
                        model: stage.previewWidgets
                        delegate: Item {
                            id: deskCard
                            required property var modelData

                            property string kind: modelData.kind
                            property bool dragging: false
                            property bool resizing: false
                            property real grabDX: 0
                            property real grabDY: 0
                            property real liveX: modelData.x
                            property real liveY: modelData.y
                            property real liveScale: modelData.scale
                            property real rsScale: 1
                            property real rsX: 0
                            property real rsY: 0

                            readonly property bool locked: WidgetsConfig.lockedOf(kind)
                            readonly property bool hot: deskMa.containsMouse || resizeMa.containsMouse
                                || dragging || resizing

                            x: liveX
                            y: liveY
                            width: modelData.baseW * liveScale
                            height: modelData.baseH * liveScale
                            opacity: modelData.opacity
                            z: dragging ? 50 : (resizing ? 55 : (modelData.free ? 2 : 1))
                            scale: dragging ? 1.06 : (resizing ? 1.0 : (hot ? 1.03 : 1.0))
                            transformOrigin: Item.Center

                            // коли layout оновлюється ззовні — підхоплюємо, якщо не тягнемо / не ресайзимо
                            onModelDataChanged: {
                                if (!dragging) {
                                    liveX = modelData.x
                                    liveY = modelData.y
                                }
                                if (!resizing) liveScale = modelData.scale
                            }
                            Component.onCompleted: {
                                liveX = modelData.x
                                liveY = modelData.y
                                liveScale = modelData.scale
                            }

                            Behavior on scale { MotionAnimation { role: "hover" } }
                            Behavior on opacity { MotionAnimation { role: "hover" } }
                            Behavior on liveX {
                                enabled: !deskCard.dragging && !deskCard.resizing
                                MotionAnimation { role: "move" }
                            }
                            Behavior on liveY {
                                enabled: !deskCard.dragging && !deskCard.resizing
                                MotionAnimation { role: "move" }
                            }

                            // підсвітка при ховері / драгу / ресайзі
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -stage.dp(4)
                                radius: Theme.shape.cardLarge
                                visible: deskCard.hot || deskCard.dragging || deskCard.resizing
                                color: (deskCard.dragging || deskCard.resizing)
                                    ? Theme.alpha(ThemeColors.primary, 0.18)
                                    : Theme.alpha(ThemeColors.primary, 0.08)
                                border.width: (deskCard.dragging || deskCard.resizing) ? 2 : 1
                                border.color: Theme.alpha(ThemeColors.primary, (deskCard.dragging || deskCard.resizing) ? 0.85 : 0.45)
                                Behavior on color { MotionColorAnimation { role: "hover" } }
                            }

                            WidgetPreview {
                                anchors.fill: parent
                                kind: deskCard.kind
                                unit: deskCard.modelData.baseUnit * deskCard.liveScale
                            }

                            MouseArea {
                                id: deskMa
                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                cursorShape: deskCard.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                onPressed: (m) => {
                                    deskCard.grabDX = m.x
                                    deskCard.grabDY = m.y
                                    deskCard.dragging = true
                                    stage.deskDragging = true
                                    stage.deskDragKind = deskCard.kind
                                    stage.deskHot = true
                                    // якщо був у авто-кластері — одразу переводимо у free
                                    if (WidgetsConfig.placementOf(deskCard.kind) !== "free") {
                                        const fx = stage._clamp(deskCard.liveX / Math.max(1, scene.width - deskCard.width), 0, 1)
                                        const fy = stage._clamp(deskCard.liveY / Math.max(1, scene.height - deskCard.height), 0, 1)
                                        WidgetsConfig.setFree(deskCard.kind, fx, fy)
                                    }
                                }
                                onPositionChanged: (m) => {
                                    if (!deskCard.dragging) return
                                    // координати в просторі scene
                                    const p = deskMa.mapToItem(scene, m.x, m.y)
                                    const maxX = Math.max(0, scene.width - deskCard.width)
                                    const maxY = Math.max(0, scene.height - deskCard.height)
                                    let nx = stage._clamp(p.x - deskCard.grabDX, 0, maxX)
                                    let ny = stage._clamp(p.y - deskCard.grabDY, 0, maxY)
                                    if (WidgetsConfig.grid) {
                                        nx = stage._snap(nx, maxX, WidgetsConfig.gridSize)
                                        ny = stage._snap(ny, maxY, WidgetsConfig.gridSize)
                                    }
                                    deskCard.liveX = nx
                                    deskCard.liveY = ny
                                }
                                onReleased: (m) => {
                                    if (!deskCard.dragging) return
                                    const rangeX = Math.max(1, scene.width - deskCard.width)
                                    const rangeY = Math.max(1, scene.height - deskCard.height)
                                    const fx = stage._clamp(deskCard.liveX / rangeX, 0, 1)
                                    const fy = stage._clamp(deskCard.liveY / rangeY, 0, 1)
                                    WidgetsConfig.setFree(deskCard.kind, fx, fy)
                                    deskCard.dragging = false
                                    stage.deskDragging = false
                                    stage.deskDragKind = ""
                                    stage.layoutRev++
                                }
                                onCanceled: {
                                    deskCard.dragging = false
                                    stage.deskDragging = false
                                    stage.deskDragKind = ""
                                }
                            }

                            // кутовий ресайз у прев'ю (50–250 %, однаковий масштаб для ширини й висоти)
                            Rectangle {
                                id: resizeHandle
                                visible: !deskCard.locked
                                z: 40
                                width: Math.max(24, stage.dp(16) / stage.previewScale)
                                height: width
                                radius: width / 2
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.rightMargin: Math.max(4, stage.dp(4) / stage.previewScale)
                                anchors.bottomMargin: Math.max(4, stage.dp(4) / stage.previewScale)
                                color: ThemeColors.primary
                                border.width: 2
                                border.color: ThemeColors.fgPrimary
                                opacity: deskCard.resizing || resizeMa.pressed ? 1
                                       : (deskCard.hot ? 0.96 : 0.55)
                                scale: resizeMa.pressed ? 0.92 : 1
                                Behavior on opacity { MotionAnimation { role: "hover" } }
                                Behavior on scale { MotionAnimation { role: "press" } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "south_east"
                                    font { family: Theme.type.icons; pixelSize: parent.width * 0.56 }
                                    color: ThemeColors.fgPrimary
                                }

                                MouseArea {
                                    id: resizeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: Qt.SizeFDiagCursor

                                    onPressed: (m) => {
                                        const p = resizeMa.mapToItem(scene, m.x, m.y)
                                        deskCard.rsScale = deskCard.liveScale
                                        deskCard.rsX = p.x
                                        deskCard.rsY = p.y
                                        deskCard.resizing = true
                                        stage.deskResizing = true
                                        stage.deskResizeKind = deskCard.kind
                                        stage.deskResizeScale = deskCard.liveScale
                                        stage.deskHot = true
                                    }
                                    onPositionChanged: (m) => {
                                        if (!deskCard.resizing) return
                                        const p = resizeMa.mapToItem(scene, m.x, m.y)
                                        const bw = Math.max(1, deskCard.modelData.baseW)
                                        const bh = Math.max(1, deskCard.modelData.baseH)
                                        const ax = (p.x - deskCard.rsX) / bw
                                        const ay = (p.y - deskCard.rsY) / bh
                                        let s = deskCard.rsScale + (Math.abs(ax) >= Math.abs(ay) ? ax : ay)
                                        s = stage._clamp(s, 0.5, 2.5)
                                        if (WidgetsConfig.grid) {
                                            const step = Math.max(1, WidgetsConfig.gridSize)
                                            const snapW = Math.max(step, Math.round(bw * s / step) * step)
                                            s = stage._clamp(snapW / bw, 0.5, 2.5)
                                        }
                                        deskCard.liveScale = s
                                        stage.deskResizeScale = s
                                        const maxX = Math.max(0, scene.width - bw * s)
                                        const maxY = Math.max(0, scene.height - bh * s)
                                        deskCard.liveX = stage._clamp(deskCard.liveX, 0, maxX)
                                        deskCard.liveY = stage._clamp(deskCard.liveY, 0, maxY)
                                    }
                                    onReleased: {
                                        if (!deskCard.resizing) return
                                        const s = deskCard.liveScale
                                        const w = deskCard.modelData.baseW * s
                                        const h = deskCard.modelData.baseH * s
                                        if (WidgetsConfig.placementOf(deskCard.kind) === "free") {
                                            const rangeX = Math.max(1, scene.width - w)
                                            const rangeY = Math.max(1, scene.height - h)
                                            WidgetsConfig.setFree(deskCard.kind,
                                                stage._clamp(deskCard.liveX / rangeX, 0, 1),
                                                stage._clamp(deskCard.liveY / rangeY, 0, 1))
                                        }
                                        deskCard.resizing = false
                                        stage.deskResizing = false
                                        stage.deskResizeKind = ""
                                        WidgetsConfig.setScale(deskCard.kind, s)
                                    }
                                    onCanceled: {
                                        if (!deskCard.resizing) return
                                        deskCard.liveScale = deskCard.rsScale
                                        deskCard.resizing = false
                                        stage.deskResizing = false
                                        stage.deskResizeKind = ""
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                id: frameMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.shape.cardLarge
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: Theme.shape.cardLarge
                color: "transparent"
                border.width: stage.deskActive ? 2 : 1
                border.color: stage.deskActive
                    ? Theme.alpha(ThemeColors.primary, 0.55)
                    : Theme.alpha(ThemeColors.fgSurface, 0.22)
                Behavior on border.color { MotionColorAnimation { role: "hover" } }
            }
        }
    }

    // ── діагональне віяло (вузький низ → широкий верх) ───────────────────
    Shape {
        id: wedge
        anchors.fill: parent
        antialiasing: true
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            fillGradient: LinearGradient {
                // від правої рівної грані → до лівої діагоналі
                x1: stage.wedgeRight
                y1: stage.wedgeTop
                x2: stage.wedgeLeftTop
                y2: stage.wedgeBot
                GradientStop { position: 0.0; color: Theme.alpha(ThemeColors.surfaceContainerHigh, 0.94) }
                GradientStop { position: 0.55; color: Theme.alpha(ThemeColors.surfaceContainer, 0.88) }
                GradientStop { position: 1.0; color: Theme.alpha(ThemeColors.surfaceContainerLow, 0.80) }
            }
            strokeWidth: 1
            strokeColor: Theme.alpha(ThemeColors.fgSurface, 0.16)
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: stage.wedgeSvgPath }
        }
    }

    Shape {
        anchors.fill: parent
        antialiasing: true
        ShapePath {
            fillColor: "transparent"
            strokeWidth: 2
            strokeColor: Theme.alpha(WidgetsConfig.plain ? ThemeColors.primary : WidgetsConfig.baseFill("clock"), 0.55)
            capStyle: ShapePath.RoundCap
            PathSvg { path: stage.badgedBoundarySvgPath }
        }
    }

    Item {
        id: fanLayer
        anchors.fill: parent
        opacity: stage.intro

        Repeater {
            model: stage.fanItems
            delegate: FanCard {
                required property var modelData
                kind: modelData.kind
                unitSize: modelData.unit
                cardW: modelData.w
                cardH: modelData.h
                cardPad: modelData.pad
                x: modelData.x
                y: modelData.y
                order: modelData.order
                onHovered: (kind) => stage.hoverKind = kind
                onUnhovered: (kind) => { if (stage.hoverKind === kind) stage.hoverKind = "" }
                onClicked: (kind) => WidgetsConfig.setEnabled(kind, !WidgetsConfig.enabledOf(kind))
            }
        }
    }

    // порожній стан (наприклад, реєстр ще не завантажився)
    ThemedText {
        anchors.centerIn: parent
        visible: stage.fanItems.length === 0
        text: Lang.t("ui.widgets.picker.empty")
        style: Theme.type.titleMedium
        color: ThemeColors.fgSurfaceVariant
    }

    // ── шапка / підказка ────────────────────────────────────────────────
    Rectangle {
        x: stage.previewX
        y: stage.height * 0.048
        width: headerRow.implicitWidth + stage.dp(36)
        height: stage.dp(66)
        radius: Theme.shape.cardLarge
        color: Theme.alpha(ThemeColors.surfaceContainerHigh, 0.88)
        border.width: 1
        border.color: Theme.alpha(ThemeColors.fgSurface, 0.14)

        Row {
            id: headerRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: stage.dp(18)
            spacing: stage.dp(14)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: stage.dp(44)
                height: width
                radius: Theme.shape.token("lg")
                color: ThemeColors.primaryContainer
                Text {
                    anchors.centerIn: parent
                    text: "widgets"
                    font { family: Theme.type.icons; pixelSize: stage.dp(23) }
                    color: ThemeColors.fgPrimaryContainer
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: stage.dp(2)
                ThemedText {
                    text: Lang.t("ui.widgets.picker.title")
                    style: Theme.type.headlineSmall
                    emphasized: true
                    color: ThemeColors.fgSurface
                }
                ThemedText {
                    text: Lang.t("ui.widgets.picker.hint")
                    style: Theme.type.bodySmall
                    color: ThemeColors.fgSurfaceVariant
                }
            }
        }
        MouseArea { anchors.fill: parent }
    }

    // ── верхній рядок: інфо, сітка, розмір сітки, «Готово» ───────────────
    Row {
        id: topActions
        x: stage.wedgeRight - width - stage.dp(4)
        y: stage.height * 0.018
        spacing: stage.dp(8)

        // пігулка: назва віджета під курсором або кількість віджетів
        Rectangle {
            id: infoPill
            width: pillRow.implicitWidth + stage.dp(32)
            height: stage.dp(40)
            radius: height / 2
            color: Theme.alpha(ThemeColors.surfaceContainerHighest, 0.92)
            border.width: 1
            border.color: Theme.alpha(ThemeColors.fgSurface, 0.14)

            Row {
                id: pillRow
                anchors.centerIn: parent
                spacing: stage.dp(8)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: stage.dp(9)
                    height: width
                    radius: width / 2
                    color: stage.hoverKind.length > 0 ? WidgetsConfig.accent(stage.hoverKind) : ThemeColors.primary
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: stage.hoverKind.length > 0
                        ? WidgetsConfig.nameOf(stage.hoverKind)
                        : Lang.tn("ui.widgets.picker.count", stage.fanItems.length)
                    style: Theme.type.labelLarge
                    color: ThemeColors.fgSurface
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: stage.hoverKind.length > 0
                    text: "· " + (WidgetsConfig.enabledOf(stage.hoverKind)
                        ? Lang.t("ui.widgets.picker.on") : Lang.t("ui.widgets.picker.off"))
                    style: Theme.type.labelMedium
                    color: ThemeColors.fgSurfaceVariant
                }
            }
            MouseArea { anchors.fill: parent }
        }

        // перемикач сітки
        Rectangle {
            id: gridBtn
            width: gridRow.implicitWidth + stage.dp(28)
            height: stage.dp(40)
            radius: height / 2
            color: WidgetsConfig.grid
                ? ThemeColors.primaryContainer
                : Theme.alpha(Theme.mix(ThemeColors.surfaceContainerHighest, ThemeColors.fgSurface,
                    gridMa.containsMouse ? 0.10 : 0.0), 0.92)
            border.width: 1
            border.color: WidgetsConfig.grid
                ? Theme.alpha(ThemeColors.primary, 0.65)
                : Theme.alpha(ThemeColors.fgSurface, 0.14)
            scale: gridMa.pressed ? 0.94 : 1
            Behavior on scale { MotionAnimation { role: "press" } }
            Behavior on color { MotionColorAnimation { role: "hover" } }
            Behavior on border.color { MotionColorAnimation { role: "hover" } }

            Row {
                id: gridRow
                anchors.centerIn: parent
                spacing: stage.dp(8)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "grid_view"
                    font { family: Theme.type.icons; pixelSize: stage.dp(20) }
                    color: WidgetsConfig.grid ? ThemeColors.fgPrimaryContainer : ThemeColors.fgSurfaceVariant
                    Behavior on color { MotionColorAnimation { role: "hover" } }
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Lang.t("ui.widgets.picker.grid")
                    style: Theme.type.labelLarge
                    color: WidgetsConfig.grid ? ThemeColors.fgPrimaryContainer : ThemeColors.fgSurface
                    Behavior on color { MotionColorAnimation { role: "hover" } }
                }
            }
            MouseArea {
                id: gridMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: WidgetsConfig.setGrid(!WidgetsConfig.grid)
            }
        }

        // регулятор кроку сітки (з'являється, коли сітка увімкнена)
        Rectangle {
            id: gridSizeBox
            visible: WidgetsConfig.grid
            width: visible ? gridSizeRow.implicitWidth + stage.dp(12) : 0
            height: stage.dp(40)
            radius: height / 2
            color: Theme.alpha(ThemeColors.surfaceContainerHighest, 0.92)
            border.width: 1
            border.color: Theme.alpha(ThemeColors.fgSurface, 0.14)

            Row {
                id: gridSizeRow
                anchors.centerIn: parent
                spacing: stage.dp(2)

                Rectangle {
                    width: stage.dp(28)
                    height: stage.dp(28)
                    radius: width / 2
                    color: minusMa.enabled && minusMa.containsMouse ? Theme.alpha(ThemeColors.fgSurface, 0.12) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "remove"
                        font { family: Theme.type.icons; pixelSize: stage.dp(18) }
                        color: minusMa.enabled ? ThemeColors.fgSurface : Theme.alpha(ThemeColors.fgSurface, 0.34)
                    }
                    MouseArea {
                        id: minusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: WidgetsConfig.gridSize > 16
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: WidgetsConfig.setGridSize(WidgetsConfig.gridSize - 8)
                    }
                }
                ThemedText {
                    id: gridSizeText
                    anchors.verticalCenter: parent.verticalCenter
                    width: stage.dp(44)
                    horizontalAlignment: Text.AlignHCenter
                    text: Math.round(WidgetsConfig.gridSize) + " px"
                    style: Theme.type.labelLarge
                    color: ThemeColors.fgSurface
                }
                Rectangle {
                    width: stage.dp(28)
                    height: stage.dp(28)
                    radius: width / 2
                    color: plusMa.enabled && plusMa.containsMouse ? Theme.alpha(ThemeColors.fgSurface, 0.12) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "add"
                        font { family: Theme.type.icons; pixelSize: stage.dp(18) }
                        color: plusMa.enabled ? ThemeColors.fgSurface : Theme.alpha(ThemeColors.fgSurface, 0.34)
                    }
                    MouseArea {
                        id: plusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: WidgetsConfig.gridSize < 160
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: WidgetsConfig.setGridSize(WidgetsConfig.gridSize + 8)
                    }
                }
            }
        }

        // кнопка «Готово»
        Rectangle {
            id: doneBtn
            width: doneRow.implicitWidth + stage.dp(34)
            height: stage.dp(40)
            radius: height / 2
            color: ThemeColors.primary
            scale: doneMa.pressed ? 0.94 : 1
            Behavior on scale { MotionAnimation { role: "press" } }

            Row {
                id: doneRow
                anchors.centerIn: parent
                spacing: stage.dp(8)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "check"
                    font { family: Theme.type.icons; pixelSize: stage.dp(20) }
                    color: ThemeColors.fgPrimary
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Lang.t("ui.widgets.done")
                    style: Theme.type.labelLarge
                    color: ThemeColors.fgPrimary
                }
            }
            MouseArea {
                id: doneMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: WidgetsConfig.closePicker()
            }
        }
    }

    // ── один пункт віяла ────────────────────────────────────────────────
    component FanCard: Item {
        id: card

        required property string kind
        required property real unitSize
        required property real cardW
        required property real cardH
        required property real cardPad
        property int order: 0

        signal hovered(string kind)
        signal unhovered(string kind)
        signal clicked(string kind)

        readonly property bool active: WidgetsConfig.enabledOf(kind)
        readonly property bool hot: ma.containsMouse

        width: cardW + cardPad * 2
        height: cardH + cardPad * 2
        // intro: з'являються злегка зі зсувом і fade
        opacity: stage.intro
        scale: (ma.pressed ? 0.96 : (hot ? 1.07 : 1)) * (0.88 + 0.12 * stage.intro)
        z: hot ? 60 : 1
        transformOrigin: Item.Center

        Behavior on scale { MotionAnimation { role: "move" } }
        Behavior on opacity { MotionAnimation { role: "expand" } }

        Rectangle {
            anchors.fill: parent
            radius: Theme.shape.cardLarge
            color: card.active
                ? Theme.alpha(ThemeColors.primary, card.hot ? 0.22 : 0.09)
                : (card.hot ? Theme.alpha(ThemeColors.fgSurface, 0.12) : Theme.alpha(ThemeColors.fgSurface, 0.03))
            border.width: card.active ? 2 : (card.hot ? 1 : 0)
            border.color: card.active
                ? ThemeColors.primary
                : Theme.alpha(ThemeColors.fgSurface, 0.45)
            Behavior on color { MotionColorAnimation { role: "hover" } }
        }

        Item {
            x: card.cardPad
            y: card.cardPad
            width: card.cardW
            height: card.cardH
            opacity: card.active ? 1 : (card.hot ? 0.96 : 0.68)
            Behavior on opacity { MotionAnimation { role: "hover" } }

            WidgetPreview {
                anchors.fill: parent
                kind: card.kind
                unit: card.unitSize
            }
        }

        Rectangle {
            width: stage.dp(28)
            height: width
            radius: width / 2
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: stage.dp(1)
            anchors.topMargin: stage.dp(1)
            color: card.active ? ThemeColors.primary : ThemeColors.surfaceContainerHighest
            border.width: card.active ? 0 : 1
            border.color: Theme.alpha(ThemeColors.fgSurface, 0.25)
            Behavior on color { MotionColorAnimation { role: "stateChange" } }

            Text {
                anchors.centerIn: parent
                text: card.active ? "check" : "add"
                font { family: Theme.type.icons; pixelSize: stage.dp(17) }
                color: card.active ? ThemeColors.fgPrimary : ThemeColors.fgSurfaceVariant
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            onEntered: card.hovered(card.kind)
            onExited: card.unhovered(card.kind)
            onClicked: card.clicked(card.kind)
        }
    }
}
