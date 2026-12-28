pragma ComponentBehavior: Bound

import "root:/theme"
import "root:/services"
import "root:/settings"
import "root:/shell"
import "root:/punktum"
import Quickshell
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes

// BindsSurface — повноекранний пошук гарячих клавіш (Super+/) у стилі огляду віджетів:
//   • ліворуч — нахилена 3D-картка з клавіатурою, підсвічує клавіші вибраного сполучення;
//   • праворуч — діагональний піддон-віяло з пошуком і картками сполучень;
//   • пошук одразу в фокусі, ↑↓ — гортати, Esc — закрити.
Item {
    id: stage

    property string query: ""
    property int selected: 0
    property int hoverIndex: -1
    property real intro: 0
    property bool previewHot: false

    // внутрішній масштаб сцени (контент 1:1 зменшений у прев'ю)
    readonly property real previewScale: 0.46
    readonly property real previewW: width * previewScale
    readonly property real previewH: height * previewScale
    readonly property real previewX: previewHot ? width * 0.068 : width * 0.060
    readonly property real previewY: previewHot
        ? (height - previewH) * 0.44
        : (height - previewH) * 0.52
    readonly property real previewRight: previewX + previewW
    readonly property real previewBoost: previewHot ? 1.05 : 1.0

    // зона піддона справа від прев'ю
    readonly property real zoneX: (width * 0.04 + previewW) + width * 0.018
    readonly property real zoneRight: width - width * 0.012
    readonly property real zoneW: Math.max(1, zoneRight - zoneX)

    readonly property real wedgeTop: height * 0.04
    readonly property real wedgeBot: height * 0.96
    readonly property real wedgeRight: zoneRight
    // ліва грань — діагональ (широка вгорі → вужча внизу), дивиться в бік прев'ю
    readonly property real wedgeLeftTop: zoneX + zoneW * 0.02
    readonly property real wedgeLeftBot: zoneX + zoneW * 0.46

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

    readonly property string accentSvgPath: {
        const r = _wedgeMaxR
        const ux = _wedgeUx, uy = _wedgeUy
        const p = (x, y) => x.toFixed(2) + " " + y.toFixed(2)
        return "M " + p(wedgeLeftBot - ux * r, wedgeBot - uy * r)
            + " L " + p(wedgeLeftTop + ux * r, wedgeTop + uy * r)
    }

    function dp(v) { return Theme.components.dp(v) }
    function _clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    function _lerp(a, b, t) { return a + (b - a) * t }
    function _pad2(v) { return v < 10 ? "0" + v : String(v) }
    function wedgeLeftAt(y) {
        const t = _clamp((y - wedgeTop) / Math.max(1, wedgeBot - wedgeTop), 0, 1)
        return _lerp(wedgeLeftTop, wedgeLeftBot, t)
    }
    function _inWedge(px, py) {
        if (py < wedgeTop || py > wedgeBot) return false
        return px >= wedgeLeftAt(py) && px <= wedgeRight
    }

    // ── модель: згруповані + пласкі рядки для клавіатурної навігації ──────
    function _buildModel() {
        const q = stage.query.trim().toLowerCase()
        const map = {}, groups = [], rows = []
        const all = BindsService.entries || []
        for (let i = 0; i < all.length; i++) {
            const e = all[i]
            const desc = BindsService.describe(e)
            const g = BindsService.groupLabel(e.group)
            const keys = e.keys || []
            const cmd = e.cmd || ""
            const hay = (desc + " " + keys.join(" ") + " " + cmd + " " + g).toLowerCase()
            if (q.length > 0 && hay.indexOf(q) < 0) continue
            let grp = map[g]
            if (!grp) { grp = { name: g, rows: [] }; map[g] = grp; groups.push(grp) }
            const row = { desc: desc, keys: keys, cmd: cmd, group: g, index: rows.length }
            grp.rows.push(row)
            rows.push(row)
        }
        return { groups: groups, rows: rows }
    }

    readonly property var bindModel: {
        BindsService.entries
        return _buildModel()
    }
    readonly property var groups: bindModel.groups
    readonly property var rows: bindModel.rows
    readonly property int total: rows.length
    readonly property int activeIndex: {
        if (total <= 0) return -1
        if (hoverIndex >= 0 && hoverIndex < total) return hoverIndex
        return _clamp(selected, 0, total - 1)
    }
    readonly property var activeRow: activeIndex >= 0 ? rows[activeIndex] : null
    readonly property string displayGroup: {
        if (hoverIndex >= 0 && hoverIndex < total) return rows[hoverIndex].group
        return ""
    }

    onQueryChanged: {
        selected = 0
        hoverIndex = -1
        if (flickScroll) flickScroll.stop()
        if (flick) flick.contentY = 0
    }
    onTotalChanged: {
        if (selected >= total) selected = Math.max(0, total - 1)
        if (hoverIndex >= total) hoverIndex = -1
    }

    Connections {
        target: BindsService
        function onEntriesChanged() {
            stage.selected = 0
            stage.hoverIndex = -1
            if (flick) flick.contentY = 0
        }
    }

    // ── розкладка списку (групи + картки) у координатах контенту ─────────
    function _buildListLayout() {
        const items = []
        let y = dp(6)
        for (let gi = 0; gi < groups.length; gi++) {
            const grp = groups[gi]
            items.push({ type: "group", label: grp.name, y: y, h: dp(30) })
            y += dp(30)
            for (let ri = 0; ri < grp.rows.length; ri++) {
                items.push({ type: "row", row: grp.rows[ri], y: y, h: dp(64) })
                y += dp(64) + dp(8)
            }
            y += dp(6)
        }
        return { items: items, height: y + dp(24) }
    }
    readonly property var listLayout: {
        bindModel
        return _buildListLayout()
    }
    readonly property var listItems: listLayout.items
    readonly property real listHeight: listLayout.height

    readonly property real searchH: dp(58)
    readonly property real listTop: height * 0.175

    function focusSearch() {
        if (search) search.forceActiveFocus()
    }

    function moveSelection(delta) {
        if (total <= 0) return
        let next = selected + delta
        if (next < 0) next = 0
        if (next >= total) next = total - 1
        if (next === selected) return
        selected = next
        hoverIndex = -1
        ensureSelectedVisible()
    }

    function ensureSelectedVisible() {
        if (!flick || total <= 0) return
        let itemY = -1
        for (let i = 0; i < listItems.length; i++) {
            const it = listItems[i]
            if (it.type === "row" && it.row.index === selected) { itemY = it.y; break }
        }
        if (itemY < 0) return
        const top = flick.contentY
        const bottom = top + flick.height
        const h = dp(64)
        const maxY = Math.max(0, flick.contentHeight - flick.height)
        let target = top
        if (itemY < top + dp(10)) target = Math.max(0, itemY - dp(10))
        else if (itemY + h > bottom - dp(10)) target = Math.min(maxY, itemY + h - flick.height + dp(10))
        else return
        flickScroll.stop()
        flickScroll.to = target
        flickScroll.start()
    }

    onWidthChanged: introAnim.restart()
    onHeightChanged: introAnim.restart()

    Component.onCompleted: {
        introAnim.start()
        Qt.callLater(focusSearch)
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

    NumberAnimation {
        id: flickScroll
        target: flick
        property: "contentY"
        duration: ThemeMotion.duration("move")
        easing.type: Easing.BezierSpline
        easing.bezierCurve: ThemeMotion.curveFor("move")
    }

    // ── затемнення + клік поза панелями ──────────────────────────────────
    Rectangle {
        anchors.fill: parent
        opacity: stage.intro
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha(Theme.color.scrim, Theme.settings.resolvedDark ? 0.72 : 0.46) }
            GradientStop { position: 0.55; color: Theme.alpha(Theme.color.scrim, Theme.settings.resolvedDark ? 0.58 : 0.32) }
            GradientStop { position: 1.0; color: Theme.alpha(Theme.color.surfaceContainerLowest, Theme.settings.resolvedDark ? 0.82 : 0.60) }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 0
        onClicked: (e) => {
            if (stage._inWedge(e.x, e.y)) {
                stage.focusSearch()
                return
            }
            if (e.x >= stage.previewX && e.x <= stage.previewRight
                && e.y >= stage.previewY && e.y <= stage.previewY + stage.previewH) {
                stage.focusSearch()
                return
            }
            ShellState.closeSurfaces()
        }
    }

    // ── ліворуч: 3D-прев'ю вибраного сполучення + клавіатура ─────────────
    Item {
        id: previewPlane
        x: stage.previewX
        y: stage.previewY
        width: stage.previewW
        height: stage.previewH
        opacity: Math.min(1, stage.intro * 1.35)
        scale: (0.92 + 0.08 * stage.intro) * stage.previewBoost
        transformOrigin: Item.Center
        z: stage.previewHot ? 40 : 5

        Behavior on x { MotionAnimation { role: "move" } }
        Behavior on y { MotionAnimation { role: "move" } }
        Behavior on scale { MotionAnimation { role: "expand" } }

        ThemedText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            anchors.topMargin: stage.dp(14)
            opacity: stage.previewHot ? 1 : 0.55
            text: stage.previewHot ? Lang.t("ui.binds.previewHot") : Lang.t("ui.binds.previewIdle")
            style: Theme.type.labelMedium
            color: Theme.color.fgSurfaceVariant
            Behavior on opacity { MotionAnimation { role: "hover" } }
        }

        Item {
            id: previewTilt
            anchors.fill: parent

            HoverHandler {
                id: previewHover
                onHoveredChanged: {
                    if (hovered) {
                        previewExitTimer.stop()
                        stage.previewHot = true
                    } else {
                        previewExitTimer.restart()
                    }
                }
            }

            Timer {
                id: previewExitTimer
                interval: 80
                onTriggered: if (!previewHover.hovered) stage.previewHot = false
            }

            property real yaw: stage.previewHot ? 0 : -8
            property real pitch: stage.previewHot ? 0 : 3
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

            // тінь під карткою
            Rectangle {
                x: -stage.dp(10)
                y: stage.dp(14)
                width: parent.width + stage.dp(20)
                height: parent.height + stage.dp(20)
                radius: Theme.shape.cardLarge
                color: Theme.alpha(Theme.color.shadow, stage.previewHot ? 0.40 : 0.28)
                Behavior on color { MotionColorAnimation { role: "hover" } }
            }
            Rectangle {
                x: 0
                y: stage.dp(10)
                width: parent.width
                height: parent.height
                radius: Theme.shape.cardLarge
                color: Theme.alpha(Theme.color.shadow, stage.previewHot ? 0.70 : 0.55)
                Behavior on color { MotionColorAnimation { role: "hover" } }
            }

            Item {
                id: previewClip
                anchors.fill: parent
                clip: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: previewMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.mix(Theme.color.primaryContainer, Theme.color.surfaceContainerLow, 0.30) }
                        GradientStop { position: 0.55; color: Theme.color.surfaceContainerHigh }
                        GradientStop { position: 1.0; color: Theme.color.surfaceContainerLow }
                    }
                }
                DotBackdrop {
                    visible: Theme.punktum
                    anchors.fill: parent
                }

                // верх: група + лічильник
                Row {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.topMargin: stage.dp(24)
                    anchors.leftMargin: stage.dp(26)
                    anchors.rightMargin: stage.dp(26)
                    spacing: stage.dp(10)

                    Rectangle {
                        visible: stage.activeRow !== null
                        anchors.verticalCenter: parent.verticalCenter
                        width: stage.dp(8)
                        height: width
                        radius: width / 2
                        color: Theme.color.primary
                    }
                    ThemedText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - stage.dp(92)
                        text: stage.activeRow ? stage.activeRow.group.toUpperCase() : Lang.t("ui.binds.title").toUpperCase()
                        style: Theme.type.labelMedium
                        emphasized: true
                        color: Theme.color.primary
                        elide: Text.ElideRight
                        font.letterSpacing: 1.2 * Theme.space.k
                    }
                    ThemedText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: stage.activeIndex >= 0
                        text: stage.activeIndex >= 0
                            ? stage._pad2(stage.activeIndex + 1) + " / " + stage.total
                            : ""
                        style: Theme.type.labelMedium
                        color: Theme.color.fgSurfaceVariant
                    }
                }

                // опис вибраного сполучення
                ThemedText {
                    anchors.top: parent.top
                    anchors.topMargin: stage.dp(48)
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: stage.dp(26)
                    anchors.rightMargin: stage.dp(26)
                    height: stage.dp(52)
                    text: stage.activeRow ? stage.activeRow.desc : ""
                    style: Theme.type.headlineSmall
                    emphasized: true
                    color: Theme.color.fgSurface
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }

                // клавіатура
                KeysDeck {
                    id: keyDeck
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: stage.dp(108)
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: cmdPill.visible ? stage.dp(50) : stage.dp(22)
                    anchors.leftMargin: stage.dp(26)
                    anchors.rightMargin: stage.dp(26)
                    activeKeys: stage.activeRow ? stage.activeRow.keys : []
                    opacity: stage.activeRow ? 1 : 0
                    visible: stage.activeRow !== null
                    Behavior on opacity { MotionAnimation { role: "fade" } }
                }

                // команда
                Rectangle {
                    id: cmdPill
                    visible: stage.activeRow !== null && stage.activeRow.cmd.length > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: stage.dp(26)
                    anchors.rightMargin: stage.dp(26)
                    anchors.bottomMargin: stage.dp(22)
                    height: stage.dp(32)
                    radius: Theme.shape.card
                    color: Theme.alpha(Theme.color.surfaceContainerHighest, 0.72)
                    border.width: 1
                    border.color: Theme.alpha(Theme.color.fgSurface, 0.12)

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: stage.dp(12)
                        anchors.rightMargin: stage.dp(12)
                        spacing: stage.dp(8)
                        ThemedText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "›"
                            style: Theme.type.labelLarge
                            color: Theme.color.primary
                        }
                        ThemedText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - stage.dp(28)
                            text: stage.activeRow ? stage.activeRow.cmd : ""
                            style: Theme.type.monoSmall
                            color: Theme.color.fgSurfaceVariant
                            elide: Text.ElideMiddle
                        }
                    }
                }

                // порожній стан прев'ю
                Column {
                    anchors.centerIn: parent
                    visible: stage.activeRow === null
                    spacing: stage.dp(10)
                    DotIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "keybinds"
                        size: stage.dp(58)
                        ink: Theme.color.fgSurfaceVariant
                        opacity: 0.5
                    }
                    ThemedText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Lang.t("ui.binds.empty")
                        style: Theme.type.titleSmall
                        color: Theme.color.fgSurfaceVariant
                    }
                }
            }

            Item {
                id: previewMask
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
                border.width: stage.previewHot ? 2 : 1
                border.color: stage.previewHot
                    ? Theme.alpha(Theme.color.primary, 0.55)
                    : Theme.alpha(Theme.color.fgSurface, 0.22)
                Behavior on border.color { MotionColorAnimation { role: "hover" } }
            }
        }
    }

    // ── праворуч: діагональний піддон ────────────────────────────────────
    Shape {
        id: wedge
        anchors.fill: parent
        opacity: stage.intro
        antialiasing: true
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            fillGradient: LinearGradient {
                x1: stage.wedgeRight
                y1: stage.wedgeTop
                x2: stage.wedgeLeftTop
                y2: stage.wedgeBot
                GradientStop { position: 0.0; color: Theme.alpha(Theme.color.surfaceContainerHigh, 0.94) }
                GradientStop { position: 0.55; color: Theme.alpha(Theme.color.surfaceContainer, 0.88) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.color.surfaceContainerLow, 0.80) }
            }
            strokeWidth: 1
            strokeColor: Theme.alpha(Theme.color.fgSurface, 0.16)
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: stage.wedgeSvgPath }
        }
    }

    Shape {
        anchors.fill: parent
        opacity: stage.intro
        antialiasing: true
        ShapePath {
            fillColor: "transparent"
            strokeWidth: 2
            strokeColor: Theme.alpha(Theme.color.primary, 0.55)
            capStyle: ShapePath.RoundCap
            PathSvg { path: stage.accentSvgPath }
        }
    }

    // пошук
    Rectangle {
        id: searchBox
        x: stage.wedgeLeftAt(y) + stage.dp(26)
        y: stage.height * 0.085
        width: Math.max(stage.dp(260), stage.wedgeRight - x - stage.dp(30))
        height: stage.searchH
        radius: Theme.shape.radius("xl", height)
        color: Theme.alpha(Theme.color.surfaceContainerHighest, 0.88)
        border.width: search.activeFocus ? 2 : 1
        border.color: search.activeFocus
            ? Theme.color.primary
            : Theme.alpha(Theme.color.fgSurface, 0.16)
        opacity: stage.intro
        z: 20

        Behavior on border.color { MotionColorAnimation { role: "hover" } }

        MouseArea {
            anchors.fill: parent
            onClicked: stage.focusSearch()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: stage.dp(20)
            anchors.rightMargin: stage.dp(14)
            spacing: stage.dp(12)

            Text {
                text: "\ue8b6"
                color: search.activeFocus ? Theme.color.primary : Theme.color.fgSurfaceVariant
                font { family: Theme.type.icons; pixelSize: Theme.type.iconM }
                Behavior on color { MotionColorAnimation { role: "hover" } }
            }
            TextInput {
                id: search
                Layout.fillWidth: true
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.color.fgSurface
                font.family: Theme.type.bodyLarge.family
                font.pixelSize: Theme.type.bodyLarge.size
                font.weight: Theme.type.bodyLarge.weight
                selectByMouse: true
                clip: true
                selectionColor: Theme.color.primary
                selectedTextColor: Theme.color.fgPrimary
                onTextChanged: stage.query = text
                Keys.onEscapePressed: (e) => {
                    ShellState.closeSurfaces()
                    e.accepted = true
                }
                Keys.onUpPressed: (e) => {
                    stage.moveSelection(-1)
                    e.accepted = true
                }
                Keys.onDownPressed: (e) => {
                    stage.moveSelection(1)
                    e.accepted = true
                }
                Keys.onPressed: (e) => {
                    if (e.key === Qt.Key_PageUp) {
                        stage.moveSelection(-6)
                        e.accepted = true
                    } else if (e.key === Qt.Key_PageDown) {
                        stage.moveSelection(6)
                        e.accepted = true
                    }
                }
                ThemedText {
                    anchors.fill: parent
                    visible: search.text.length === 0
                    text: Lang.t("ui.binds.search")
                    style: Theme.type.bodyLarge
                    color: Theme.color.fgSurfaceVariant
                }
            }
            ThemedText {
                Layout.alignment: Qt.AlignVCenter
                text: stage.total === (BindsService.entries || []).length
                    ? String(stage.total)
                    : stage.total + "/" + (BindsService.entries || []).length
                style: Theme.type.labelMedium
                color: Theme.color.fgSurfaceVariant
            }
            Rectangle {
                visible: search.text.length > 0
                Layout.preferredWidth: stage.dp(30)
                Layout.preferredHeight: stage.dp(30)
                radius: width / 2
                color: clearMa.containsMouse
                    ? Theme.alpha(Theme.color.fgSurface, 0.14)
                    : Theme.alpha(Theme.color.fgSurface, 0.06)
                Behavior on color { MotionColorAnimation { role: "hover" } }
                Text {
                    anchors.centerIn: parent
                    text: "\ue5cd"
                    color: Theme.color.fgSurfaceVariant
                    font { family: Theme.type.icons; pixelSize: Math.round(Theme.type.iconS * 0.85) }
                }
                MouseArea {
                    id: clearMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        search.text = ""
                        stage.focusSearch()
                    }
                }
            }
        }
    }

    // список результатів
    Flickable {
        id: flick
        x: stage.wedgeLeftTop
        y: stage.listTop
        width: Math.max(1, stage.wedgeRight - stage.wedgeLeftTop)
        height: Math.max(1, stage.height - stage.listTop - stage.dp(46))
        clip: true
        contentWidth: width
        contentHeight: Math.max(height, stage.listHeight)
        boundsBehavior: Flickable.StopAtBounds
        opacity: stage.intro
        z: 14

        Repeater {
            model: stage.listItems

            Item {
                id: listItem
                required property var modelData
                x: 0
                y: modelData.y
                width: flick.width
                height: modelData.h

                readonly property real cardLeft: stage.wedgeLeftAt(stage.listTop + listItem.y - flick.contentY)
                    + stage.dp(30) - flick.x
                readonly property real cardRight: stage.wedgeRight - stage.dp(30) - flick.x
                readonly property real cardWidth: Math.max(stage.dp(180), cardRight - cardLeft)

                // заголовок групи
                Item {
                    visible: listItem.modelData.type === "group"
                    x: listItem.cardLeft
                    y: 0
                    width: listItem.cardWidth
                    height: listItem.modelData.h

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: stage.dp(18)
                        height: 2
                        radius: 1
                        color: Theme.alpha(Theme.color.primary, 0.75)
                    }
                    ThemedText {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: stage.dp(28)
                        anchors.right: parent.right
                        text: String(listItem.modelData.label || "").toUpperCase()
                        style: Theme.type.labelMedium
                        emphasized: true
                        color: Theme.color.primary
                        elide: Text.ElideRight
                        font.letterSpacing: 1.3 * Theme.space.k
                    }
                }

                // картка сполучення
                Rectangle {
                    id: bindCard
                    visible: listItem.modelData.type === "row"
                    x: listItem.cardLeft
                    y: 0
                    width: listItem.cardWidth
                    height: listItem.modelData.h
                    radius: Theme.shape.card

                    property var rowData: listItem.modelData.type === "row" ? listItem.modelData.row : null
                    readonly property int rowIndex: rowData ? rowData.index : -1
                    readonly property bool isSelected: rowIndex === stage.selected
                    readonly property bool isHot: rowIndex === stage.hoverIndex
                    property real reveal: 0

                    color: isSelected
                        ? Theme.alpha(Theme.color.primary, isHot ? 0.24 : 0.15)
                        : (isHot ? Theme.alpha(Theme.color.fgSurface, 0.11) : Theme.alpha(Theme.color.fgSurface, 0.035))
                    border.width: isSelected ? 2 : 1
                    border.color: isSelected
                        ? Theme.color.primary
                        : Theme.alpha(Theme.color.fgSurface, isHot ? 0.30 : 0.09)
                    scale: isHot ? 1.015 : 1.0
                    opacity: stage.intro * reveal
                    z: isHot ? 30 : 1
                    transformOrigin: Item.Center

                    Behavior on color { MotionColorAnimation { role: "hover" } }
                    Behavior on border.color { MotionColorAnimation { role: "hover" } }
                    Behavior on scale { MotionAnimation { role: "move" } }
                    Behavior on reveal { MotionStagger { role: "enter"; delay: Math.min(8, Math.max(0, bindCard.rowIndex)) * 18 } }

                    Component.onCompleted: reveal = 1

                    // внутрішній контент
                    ThemedText {
                        anchors.top: parent.top
                        anchors.topMargin: stage.dp(9)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: stage.dp(16)
                        anchors.rightMargin: stage.dp(16)
                        text: bindCard.rowData ? bindCard.rowData.desc : ""
                        style: Theme.type.labelLarge
                        emphasized: bindCard.isSelected
                        color: Theme.color.fgSurface
                        elide: Text.ElideRight
                    }

                    Item {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: stage.dp(9)
                        anchors.left: parent.left
                        anchors.leftMargin: stage.dp(16)
                        anchors.right: parent.right
                        anchors.rightMargin: stage.dp(16)
                        height: stage.dp(24)

                        Row {
                            id: keysRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: stage.dp(5)

                            Repeater {
                                model: bindCard.rowData ? bindCard.rowData.keys : []
                                Rectangle {
                                    id: cap
                                    required property string modelData
                                    implicitHeight: stage.dp(24)
                                    implicitWidth: Math.max(stage.dp(24), capText.implicitWidth + stage.dp(14))
                                    radius: Theme.shape.xs
                                    color: bindCard.isSelected
                                        ? Theme.alpha(Theme.color.primary, 0.22)
                                        : Theme.color.surfaceContainerHighest
                                    border.width: 1
                                    border.color: bindCard.isSelected
                                        ? Theme.alpha(Theme.color.primary, 0.55)
                                        : Theme.alpha(Theme.color.fgSurface, 0.14)
                                    Behavior on color { MotionColorAnimation { role: "hover" } }
                                    ThemedText {
                                        id: capText
                                        anchors.centerIn: parent
                                        text: cap.modelData
                                        style: Theme.type.labelSmall
                                        emphasized: true
                                        color: bindCard.isSelected ? Theme.color.fgSurface : Theme.color.fgSurfaceVariant
                                    }
                                }
                            }
                        }

                        ThemedText {
                            visible: bindCard.rowData !== null && bindCard.rowData.cmd.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: keysRow.right
                            anchors.leftMargin: stage.dp(8)
                            anchors.right: parent.right
                            text: bindCard.rowData ? bindCard.rowData.cmd : ""
                            style: Theme.type.monoSmall
                            color: Theme.color.fgSurfaceVariant
                            elide: Text.ElideMiddle
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: if (bindCard.rowIndex >= 0) stage.hoverIndex = bindCard.rowIndex
                        onExited: if (stage.hoverIndex === bindCard.rowIndex) stage.hoverIndex = -1
                        onClicked: {
                            if (bindCard.rowIndex >= 0) stage.selected = bindCard.rowIndex
                            stage.focusSearch()
                        }
                    }
                }
            }
        }
    }

    // скролбар
    Rectangle {
        visible: stage.total > 0 && flick.contentHeight > flick.height + 1
        x: stage.wedgeRight - stage.dp(17)
        width: stage.dp(4)
        height: Math.max(stage.dp(28), flick.height * (flick.height / Math.max(1, flick.contentHeight)))
        radius: width / 2
        color: Theme.alpha(Theme.color.primary, 0.45)
        y: {
            const maxY = Math.max(1, flick.contentHeight - flick.height)
            const avail = Math.max(1, flick.height - height)
            return flick.y + stage.dp(6) + stage._clamp(flick.contentY / maxY, 0, 1) * avail
        }
        opacity: stage.intro * (flick.moving || flick.flicking ? 0.95 : 0.55)
        Behavior on opacity { MotionAnimation { role: "hover" } }
        z: 25
    }

    // порожній стан списку
    Item {
        visible: stage.total === 0
        x: stage.wedgeLeftTop
        y: stage.height * 0.4
        width: Math.max(1, stage.wedgeRight - stage.wedgeLeftTop)
        height: stage.dp(160)
        opacity: stage.intro
        scale: 0.94 + 0.06 * stage.intro

        Column {
            anchors.centerIn: parent
            spacing: stage.dp(12)
            DotIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "keybinds"
                size: stage.dp(68)
                ink: Theme.color.fgSurfaceVariant
                opacity: 0.5
            }
            ThemedText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Lang.t("ui.binds.empty")
                style: Theme.type.titleMedium
                color: Theme.color.fgSurfaceVariant
            }
        }
    }

    // ── шапка ────────────────────────────────────────────────────────────
    Rectangle {
        x: stage.previewX
        y: stage.height * 0.048
        width: headerRow.implicitWidth + stage.dp(36)
        height: stage.dp(66)
        radius: Theme.shape.cardLarge
        color: Theme.alpha(Theme.color.surfaceContainerHigh, 0.88)
        border.width: 1
        border.color: Theme.alpha(Theme.color.fgSurface, 0.14)
        opacity: stage.intro
        z: 30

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
                color: Theme.color.primaryContainer
                DotIcon {
                    anchors.centerIn: parent
                    name: "keybinds"
                    size: stage.dp(25)
                    ink: Theme.color.fgPrimaryContainer
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: stage.dp(2)
                ThemedText {
                    text: Lang.t("ui.binds.title")
                    style: Theme.type.headlineSmall
                    emphasized: true
                    color: Theme.color.fgSurface
                }
                ThemedText {
                    text: Lang.t("ui.binds.hint")
                    style: Theme.type.bodySmall
                    color: Theme.color.fgSurfaceVariant
                }
            }
        }
        MouseArea { anchors.fill: parent; onClicked: stage.focusSearch() }
    }

    // ── верх-праворуч: інфо-пігулка + кнопка «Готово» ─────────────────────
    Row {
        id: topActions
        x: stage.wedgeRight - width - stage.dp(4)
        y: stage.height * 0.018
        spacing: stage.dp(10)
        opacity: stage.intro
        z: 35

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: pillRow.implicitWidth + stage.dp(32)
            height: stage.dp(40)
            radius: height / 2
            color: Theme.alpha(Theme.color.surfaceContainerHighest, 0.92)
            border.width: 1
            border.color: Theme.alpha(Theme.color.fgSurface, 0.14)

            Row {
                id: pillRow
                anchors.centerIn: parent
                spacing: stage.dp(8)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: stage.dp(9)
                    height: width
                    radius: width / 2
                    color: Theme.color.primary
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: stage.displayGroup.length > 0
                        ? stage.displayGroup
                        : Lang.tn("ui.binds.count", stage.total)
                    style: Theme.type.labelLarge
                    color: Theme.color.fgSurface
                }
            }
            MouseArea { anchors.fill: parent; onClicked: stage.focusSearch() }
        }

        Rectangle {
            id: doneBtn
            anchors.verticalCenter: parent.verticalCenter
            width: doneRow.implicitWidth + stage.dp(34)
            height: stage.dp(44)
            radius: height / 2
            color: Theme.color.primary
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
                    color: Theme.color.fgPrimary
                }
                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Lang.t("ui.binds.done")
                    style: Theme.type.labelLarge
                    color: Theme.color.fgPrimary
                }
            }
            MouseArea {
                id: doneMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.closeSurfaces()
            }
        }
    }

    // ── клавіатура в прев'ю ───────────────────────────────────────────────
    component KeysDeck: Item {
        id: deck

        property var activeKeys: []
        readonly property var activeSet: _buildSet(activeKeys)

        readonly property var rows: [
            [ { id: "esc", label: "Esc", w: 1.25, mod: false },
              { id: "1", label: "1", w: 1 }, { id: "2", label: "2", w: 1 }, { id: "3", label: "3", w: 1 },
              { id: "4", label: "4", w: 1 }, { id: "5", label: "5", w: 1 }, { id: "6", label: "6", w: 1 },
              { id: "7", label: "7", w: 1 }, { id: "8", label: "8", w: 1 }, { id: "9", label: "9", w: 1 },
              { id: "0", label: "0", w: 1 }, { id: "-", label: "−", w: 1 }, { id: "=", label: "=", w: 1 },
              { id: "backspace", label: "⌫", w: 1.75 } ],
            [ { id: "tab", label: "Tab", w: 1.5 },
              { id: "q", label: "Q", w: 1 }, { id: "w", label: "W", w: 1 }, { id: "e", label: "E", w: 1 },
              { id: "r", label: "R", w: 1 }, { id: "t", label: "T", w: 1 }, { id: "y", label: "Y", w: 1 },
              { id: "u", label: "U", w: 1 }, { id: "i", label: "I", w: 1 }, { id: "o", label: "O", w: 1 },
              { id: "p", label: "P", w: 1 }, { id: "[", label: "[", w: 1 }, { id: "]", label: "]", w: 1 },
              { id: "\\", label: "\\", w: 1.5 } ],
            [ { id: "caps", label: "Caps", w: 1.75 },
              { id: "a", label: "A", w: 1 }, { id: "s", label: "S", w: 1 }, { id: "d", label: "D", w: 1 },
              { id: "f", label: "F", w: 1 }, { id: "g", label: "G", w: 1 }, { id: "h", label: "H", w: 1 },
              { id: "j", label: "J", w: 1 }, { id: "k", label: "K", w: 1 }, { id: "l", label: "L", w: 1 },
              { id: ";", label: ";", w: 1 }, { id: "'", label: "'", w: 1 }, { id: "enter", label: "Enter", w: 2.25 } ],
            [ { id: "shift", label: "Shift", w: 2.25, mod: true },
              { id: "z", label: "Z", w: 1 }, { id: "x", label: "X", w: 1 }, { id: "c", label: "C", w: 1 },
              { id: "v", label: "V", w: 1 }, { id: "b", label: "B", w: 1 }, { id: "n", label: "N", w: 1 },
              { id: "m", label: "M", w: 1 }, { id: ",", label: ",", w: 1 }, { id: ".", label: ".", w: 1 },
              { id: "/", label: "/", w: 1 }, { id: "shift", label: "Shift", w: 2.75, mod: true } ],
            [ { id: "ctrl", label: "Ctrl", w: 1.25, mod: true }, { id: "super", label: "Super", w: 1.25, mod: true },
              { id: "alt", label: "Alt", w: 1.25, mod: true }, { id: "space", label: "Space", w: 4.5 },
              { id: "alt", label: "Alt", w: 1.25, mod: true }, { id: "super", label: "Super", w: 1.25, mod: true },
              { id: "ctrl", label: "Ctrl", w: 1.25, mod: true },
              { id: "left", label: "←", w: 0.75 }, { id: "down", label: "↓", w: 0.75 },
              { id: "up", label: "↑", w: 0.75 }, { id: "right", label: "→", w: 0.75 } ]
        ]

        function _norm(raw) {
            const r = String(raw || "").trim().toLowerCase()
            if (r === "mod4" || r === "super") return "super"
            if (r === "ctrl" || r === "control") return "ctrl"
            if (r === "alt" || r === "mod1" || r === "option") return "alt"
            if (r === "shift") return "shift"
            if (r === "return" || r === "enter") return "enter"
            if (r === "escape" || r === "esc") return "esc"
            if (r === "slash" || r === "/") return "/"
            if (r === "backslash" || r === "\\") return "\\"
            if (r === "minus" || r === "−" || r === "-") return "-"
            if (r === "equal" || r === "=") return "="
            if (r === "comma" || r === ",") return ","
            if (r === "period" || r === ".") return "."
            if (r === "space" || r === "spacebar") return "space"
            if (r === "caps" || r === "capslock") return "caps"
            if (r === "tab") return "tab"
            if (r === "backspace") return "backspace"
            if (r === "left" || r === "←") return "left"
            if (r === "right" || r === "→") return "right"
            if (r === "up" || r === "↑") return "up"
            if (r === "down" || r === "↓") return "down"
            if (r === "pgup" || r === "page_up") return "pgup"
            if (r === "pgdn" || r === "page_down") return "pgdn"
            return r
        }

        function _buildSet(keys) {
            const set = {}
            const list = keys || []
            for (let i = 0; i < list.length; i++) {
                const raw = String(list[i] || "").trim().toLowerCase()
                if (raw === "1–9" || raw === "1-9") {
                    for (let d = 1; d <= 9; d++) set[String(d)] = true
                    continue
                }
                set[_norm(raw)] = true
            }
            return set
        }

        function _layout() {
            if (width < 2 || height < 2) return []
            const u = Math.min(width / 15, height / 5.31)
            const keyH = u * 0.95
            const gap = u * 0.08
            const rowGap = u * 0.14
            const totalW = u * 15
            const totalH = keyH * 5 + rowGap * 4
            const ox = (width - totalW) / 2
            const oy = (height - totalH) / 2
            const out = []
            for (let r = 0; r < rows.length; r++) {
                const row = rows[r]
                let cx = 0
                for (let j = 0; j < row.length; j++) {
                    const k = row[j]
                    out.push({
                        id: k.id, label: k.label, mod: k.mod === true,
                        x: ox + cx * u + gap / 2,
                        y: oy + r * (keyH + rowGap),
                        w: Math.max(1, k.w * u - gap),
                        h: keyH
                    })
                    cx += k.w
                }
            }
            return out
        }

        readonly property var keyLayout: _layout()

        Repeater {
            model: deck.keyLayout

            Rectangle {
                id: keyCap
                required property var modelData
                readonly property bool hot: deck.activeSet[modelData.id] === true
                readonly property bool isMod: modelData.mod === true

                x: modelData.x
                y: modelData.y
                width: modelData.w
                height: modelData.h
                radius: Math.min(Theme.shape.sm, height * 0.24)
                z: hot ? 3 : 1
                scale: hot ? 1.055 : 1.0
                color: hot
                    ? (isMod ? Theme.color.secondaryContainer : Theme.color.primary)
                    : Theme.alpha(Theme.color.surfaceContainerHighest, 0.88)
                border.width: 1
                border.color: hot
                    ? (isMod ? Theme.color.secondary : Theme.color.primary)
                    : Theme.alpha(Theme.color.fgSurface, 0.16)

                Behavior on scale { MotionAnimation { role: "move" } }
                Behavior on color { MotionColorAnimation { role: "stateChange" } }
                Behavior on border.color { MotionColorAnimation { role: "stateChange" } }

                // легкий блиск зверху
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 2
                    height: parent.height * 0.34
                    radius: parent.radius * 0.8
                    color: Theme.alpha(keyCap.hot ? Theme.color.fgPrimary : Theme.color.fgSurface, keyCap.hot ? 0.10 : 0.035)
                }

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2
                    text: keyCap.modelData.label
                    color: keyCap.hot
                        ? (keyCap.isMod ? Theme.color.fgSecondaryContainer : Theme.color.fgPrimary)
                        : Theme.color.fgSurfaceVariant
                    font.family: Theme.type.labelLarge.family
                    font.pixelSize: Math.max(8, Math.min(Math.round(stage.dp(14)), Math.round(keyCap.height * 0.34)))
                    font.weight: keyCap.hot ? Font.DemiBold : Font.Medium
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }
        }
    }
}
