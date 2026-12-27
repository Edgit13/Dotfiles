import "root:/surfaces"
import "root:/theme"
import "root:/shell"
import "root:/services"
import "root:/settings"
import "root:/settings/material"
import "root:/linear"
import "root:/punktum"
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// SurfaceOverlay — поверхні (Launcher, Wifi, Mixer, Clipboard, Media, Power, Wallpaper) у стилі end-4:
// просто плаваюча панель біля бару — без scrim, без повноекранної поверхні (отже й без блюру).
//  • launcher / clipboard / wallpaper — по центру краю бару, як пошук в end-4
//  • mixer / wifi / media / power — ближче до кута (кінець бару)
//  • вікно = лише картка; закриття: повторний клік по модулю, Esc, ✕
// "dashboard" тут ігнорується: він морфиться з самої смуги (DashboardSurface у BarWindow).
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property string monitorName: modelData.name
    readonly property bool isCurrentMonitor: {
        if (ShellState.activeMonitor && ShellState.activeMonitor.length > 0)
            return ShellState.activeMonitor === monitorName
        return MangoService.focusedMonitor === monitorName
    }

    readonly property var overlaySurfaces: ["launcher", "wallpaper", "clipboard", "mixer", "audio", "display", "wifi", "bluetooth", "media", "power", "updates", "diagnostics", "binds", "resources", "dashboard"]
    readonly property string activeSurface: ShellState.activeSurface
    readonly property bool isPluginSurface: activeSurface.indexOf("plugin:") === 0
    readonly property string pluginId: isPluginSurface ? activeSurface.substring(7) : ""

    function isKnownSurface(surface) {
        return overlaySurfaces.indexOf(surface) >= 0
            || (surface.indexOf("plugin:") === 0 && PluginService.hasSurface(surface.substring(7)))
    }

    // дашборд тут лише коли він НЕ морфиться з бару
    readonly property bool isAllowedSurface: isKnownSurface(activeSurface)
        && (activeSurface !== "dashboard" || BarConfig.openMode !== "morph")
    // повний бар / острівці теж можуть морфити панелі (openMode: morph + підтримувана панель)
    readonly property bool handledByMorph: BarConfig.pillMorph
        || ((BarConfig.fullMorph || BarConfig.islandsMorph) && BarConfig.canMorph(activeSurface))
    readonly property bool isOpen: !handledByMorph && isAllowedSurface
        && (isCurrentMonitor || Quickshell.screens.length === 1)

    // режим подачі: window | spotlight | drawer (morph у повній смузі = window)
    readonly property string omode: BarConfig.openMode === "morph" ? "window" : BarConfig.openMode

    // тримаємо поверхню, поки грає анімація закриття
    property string shownSurface: "idle"
    // не покладаємось на isAllowedSurface: його binding може оновитись ПІСЛЯ цього обробника
    // Поверхню створює лише той монітор, на якому її відкрито: інакше кожен
    // SurfaceOverlay тримає власний екземпляр і прихований перехоплює one-shot
    // стан (mixerTab). У morph-режимі поверхні живуть у піллі (BarWindow).
    onActiveSurfaceChanged: if (!handledByMorph && isCurrentMonitor && isKnownSurface(activeSurface)) shownSurface = activeSurface
    onVisibleChanged: if (!visible) shownSurface = "idle"
    Component.onCompleted: if (!handledByMorph && isCurrentMonitor && isKnownSurface(activeSurface)) shownSurface = activeSurface

    readonly property var meta: ({
        launcher:  { icon: "\ue5c3", dot: "launcher",    title: "ui.surface.launcher",  w: 560, h: 520, end: false, typing: true },
        wallpaper: { icon: "\ue1bc", dot: "wallpapers",  title: "ui.surface.wallpaper", w: 620, h: 480, end: false, typing: false },
        clipboard: { icon: "\ue14f", dot: "clipboard",   title: "ui.surface.clipboard", w: 640, h: 600, end: false, typing: true },
        mixer:     { icon: "\ue429", dot: "audio-studio", title: "ui.surface.mixer",    w: 480, h: 420, end: true,  typing: false },
        audio:     { icon: "\ue050", dot: "audio-studio", title: "ui.surface.audio",    w: 600, h: 660, end: true,  typing: false },
        display:   { icon: "\ue30f", dot: "display",     title: "ui.surface.display",   w: 640, h: 680, end: true,  typing: false },
        wifi:      { icon: "\ue63e", dot: "",            title: "ui.surface.wifi",      w: 460, h: 440, end: true,  typing: false },
        bluetooth: { icon: "\ue1a7", dot: "",            title: "ui.surface.bluetooth", w: 460, h: 480, end: true,  typing: false },
        media:     { icon: "\ue405", dot: "media",       title: "ui.surface.media",     w: 460, h: 320, end: true,  typing: false },
        power:     { icon: "\ue8ac", dot: "",            title: "ui.surface.power",     w: 480, h: 700, end: true,  typing: false },
        updates:   { icon: "\ue5d5", dot: "updates",     title: "ui.surface.updates",   w: 620, h: 560, end: true,  typing: false },
        diagnostics: { icon: "\ue5d5", dot: "diagnostics", title: "ui.surface.diagnostics", w: 640, h: 620, end: true, typing: false },
        binds:     { icon: "\ue312", dot: "keybinds",    title: "ui.surface.binds",     w: 700, h: 620, end: false, typing: true },
        resources: { icon: "\ue322", dot: "resources",   title: "ui.surface.resources", w: 560, h: 620, end: false, typing: false },
        dashboard: { icon: "\ue871", dot: "edots",       title: "ui.surface.dashboard", w: 920, h: 760, end: false, typing: false }
    })

    // Plugin metadata comes from plugin.json; its title is already human text.
    function pluginMeta(surface) {
        if (surface.indexOf("plugin:") !== 0) return null
        const plugin = PluginService.surfaceFor(surface.substring(7))
        if (!plugin || !plugin.surface) return null
        return {
            icon: plugin.icon || "\ue5c3",
            title: plugin.name,
            rawTitle: true,
            w: plugin.surface.w,
            h: plugin.surface.h,
            end: !!plugin.surface.end,
            typing: !!plugin.surface.typing
        }
    }
    readonly property var m: meta[shownSurface] || pluginMeta(shownSurface) || meta.launcher

    // If a plugin is disabled while its surface is open, close it immediately.
    Connections {
        target: PluginService
        function onPluginsChanged() {
            if (win.isPluginSurface && !win.isAllowedSurface)
                ShellState.closeSurfaces()
        }
    }

    // ---- розташування відносно бару ----
    readonly property string _cfgBar: BarConfig.positionFor(monitorName)
    // pill / islands завжди горизонтальні (див. BarWindow) → для left/right вважаємо top
    readonly property string bar: (BarConfig.style !== "full" && (_cfgBar === "left" || _cfgBar === "right")) ? "top" : _cfgBar
    readonly property bool drawerLeft: bar === "right"          // шторка з протилежного від бару боку
    readonly property bool vertical: bar === "left" || bar === "right"
    readonly property real pad: Theme.components.dp(16)                       // запас під тінь і зсув
    readonly property real reserve: BarConfig.thicknessFor(monitorName) + BarTheme.space.md * 2
    readonly property real edgeM: Math.max(0, reserve - pad)                  // від краю екрана до картки = reserve
    readonly property real sideM: Math.max(0, Theme.space.lg - pad)
    readonly property real startM: Math.max(0, Theme.space.md - pad)

    visible: isOpen || card.opacity > 0.01 || scrim.opacity > 0.01
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    // window — картка біля бару; spotlight — на весь екран (затемнення); drawer — смуга на всю висоту збоку
    anchors {
        top: win.omode !== "window" || win.bar === "top" || win.vertical
        bottom: win.omode !== "window" || win.bar === "bottom"
        left: win.omode === "spotlight" || (win.omode === "drawer" && win.drawerLeft) || (win.omode === "window" && win.bar === "left")
        right: win.omode === "spotlight" || (win.omode === "drawer" && !win.drawerLeft)
               || (win.omode === "window" && (win.bar === "right" || (!win.vertical && win.m.end)))
    }
    margins {
        top: win.omode === "window" ? (win.bar === "top" ? win.edgeM : (win.vertical ? win.startM + pad : 0))
           : win.omode === "drawer" ? (win.bar === "top" ? win.edgeM : win.startM) : 0
        bottom: win.omode === "window" ? (win.bar === "bottom" ? win.edgeM : 0)
              : win.omode === "drawer" ? (win.bar === "bottom" ? win.edgeM : win.startM) : 0
        left: win.omode === "window" ? (win.bar === "left" ? win.edgeM : 0)
            : (win.omode === "drawer" && win.drawerLeft) ? win.startM : 0
        right: win.omode === "window" ? (win.bar === "right" ? win.edgeM : ((!win.vertical && win.m.end) ? win.sideM : 0))
             : (win.omode === "drawer" && !win.drawerLeft) ? win.startM : 0
    }

    implicitWidth: card.width + pad * 2
    implicitHeight: card.height + pad * 2
    mask: Region { item: win.omode === "spotlight" ? scrim : card }           // клік повз картку проходить наскрізь (крім spotlight — там він закриває)

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "m3-surface"
    WlrLayershell.keyboardFocus: isOpen
        ? ((m.typing || omode === "spotlight") ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
        : WlrKeyboardFocus.None

    onIsOpenChanged: if (isOpen) card.forceActiveFocus()

    // затемнення — лише spotlight; клік по ньому закриває
    Rectangle {
        id: scrim
        anchors.fill: parent
        visible: win.omode === "spotlight"
        color: "black"
        opacity: (win.isOpen && win.omode === "spotlight") ? Theme.color.scrimOpacity : 0
        Behavior on opacity { MotionAnimation { role: win.isOpen ? "enter" : "exit" } }
        MouseArea { anchors.fill: parent; onClicked: ShellState.closeSurfaces() }
    }

    Item {
        id: card
        // у spotlight/drawer картка не виходить за екран; шторка тягнеться на всю висоту
        width: Math.min(Theme.components.dp(win.m.w), win.screen.width - Theme.components.dp(48))
        height: win.omode === "drawer" ? Math.max(Theme.components.dp(win.m.h), win.height - win.pad * 2)
                                       : Math.min(Theme.components.dp(win.m.h), win.screen.height - Theme.components.dp(48))
        anchors.centerIn: parent
        focus: true

        // window: виїзд з боку бару; drawer: з краю екрана; spotlight: без зсуву (лише масштаб)
        readonly property real dirX: win.omode === "drawer" ? (win.drawerLeft ? -1 : 1)
                                   : win.omode === "window" ? (win.bar === "left" ? -1 : (win.bar === "right" ? 1 : 0)) : 0
        readonly property real dirY: win.omode === "window" ? (win.bar === "top" ? -1 : (win.bar === "bottom" ? 1 : 0)) : 0
        property real slide: win.isOpen ? 0 : Theme.components.dp(win.omode === "drawer" ? 72 : 14)
        anchors.horizontalCenterOffset: dirX * slide
        // spotlight трохи вище центру, як пошук
        anchors.verticalCenterOffset: dirY * slide - (win.omode === "spotlight" ? win.height * 0.06 : 0)

        scale: win.isOpen ? 1 : (win.omode === "window" ? 0.92 : win.omode === "spotlight" ? 0.94 : 1)
        opacity: win.isOpen ? 1 : 0
        transformOrigin: win.omode === "spotlight" ? Item.Center
                       : win.omode === "drawer" ? (win.drawerLeft ? Item.Left : Item.Right)
                       : (win.bar === "bottom" ? Item.Bottom : (win.bar === "top" ? Item.Top : (win.bar === "left" ? Item.Left : Item.Right)))
        Behavior on slide   { MotionAnimation { role: win.isOpen ? (win.omode === "drawer" ? "morphIn" : "move") : (win.omode === "drawer" ? "morphOut" : "exit") } }
        Behavior on scale   { MotionAnimation { role: win.isOpen ? (win.omode === "window" ? "expand" : "morphIn") : (win.omode === "window" ? "collapse" : "morphOut") } }
        Behavior on opacity { MotionAnimation { role: win.isOpen ? "enter" : "exit" } }

        Keys.onEscapePressed: function (e) {
            ShellState.closeSurfaces()
            e.accepted = true
        }

        ElevationShadow {
            visible: !Theme.linear
            anchors.fill: parent
            level: 0.5
            radius: Theme.shape.dialog
            color: Theme.color.surfaceContainerHigh
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.linear ? Theme.shape.md : Theme.shape.dialog
            color: Theme.linear ? ThemeLinear.panel : Theme.color.surfaceContainerHigh
            border.width: 1
            border.color: Theme.linear ? ThemeLinear.line : Theme.color.outlineVariant
            clip: true

            // Punktum: тиха сітка з крапок як фактура панелі
            DotBackdrop {
                visible: Theme.punktum
                anchors.fill: parent
            }

            // Linear: графітова сітка, accent-лінія та кутові засічки навколо поверхні
            LinearGrid {
                visible: Theme.linear
                anchors.fill: parent
                opacity: 0.22
            }
            Rectangle {
                visible: Theme.linear
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 2
                color: ThemeLinear.accent
            }
            LinearBrackets {
                visible: Theme.linear
                anchors.fill: parent
                color: ThemeLinear.accentLine
                inset: -1
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.space.lg
                spacing: Theme.space.md

                // заголовок
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.linear ? Theme.space.sm : Theme.space.sm

                    Rectangle {
                        implicitWidth: Theme.linear ? Theme.components.dp(30) : Theme.components.dp(36)
                        implicitHeight: implicitWidth
                        radius: Theme.linear ? 0 : Theme.shape.radius("lg", height)
                        color: Theme.linear ? "transparent" : Theme.color.primaryContainer
                        border.width: Theme.linear ? 1 : 0
                        border.color: ThemeLinear.accentLine
                        DotIcon {
                            anchors.centerIn: parent
                            visible: !!(win.m.dot && win.m.dot.length > 0)
                            name: visible ? win.m.dot : "edots"
                            size: Theme.linear ? Theme.components.dp(16) : Theme.components.dp(22)
                            ink: Theme.linear ? ThemeLinear.accent : Theme.color.fgPrimaryContainer
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !(win.m.dot && win.m.dot.length > 0)
                            text: win.m.icon
                            font { family: Theme.type.icons; pixelSize: Theme.linear ? Theme.components.dp(16) : Theme.type.iconS }
                            color: Theme.linear ? ThemeLinear.accent : Theme.color.fgPrimaryContainer
                        }
                    }
                    LinearLabel {
                        visible: Theme.linear
                        value: win.m.rawTitle ? win.m.title : Lang.t(win.m.title)
                        accent: true
                        strong: true
                    }
                    ThemedText {
                        visible: !Theme.linear
                        text: win.m.rawTitle ? win.m.title : Lang.t(win.m.title)
                        style: Theme.type.titleMedium
                        emphasized: true
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: Theme.linear
                        Layout.fillWidth: true
                        Layout.maximumWidth: Theme.components.dp(140)
                        height: ThemeLinear.hairline
                        color: ThemeLinear.rule
                    }
                    LinearIconButton {
                        visible: Theme.linear
                        icon: "close"
                        implicitWidth: Theme.components.dp(28)
                        implicitHeight: Theme.components.dp(28)
                        onClicked: ShellState.closeSurfaces()
                    }
                    MaterialIconButton {
                        visible: !Theme.linear
                        icon: "close"
                        onClicked: ShellState.closeSurfaces()
                    }
                }

                // Linear: тонка лінійка під заголовком
                Rectangle {
                    visible: Theme.linear
                    Layout.fillWidth: true
                    height: ThemeLinear.hairline
                    color: ThemeLinear.line
                }

                // вміст
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "launcher"
                        visible: active
                        sourceComponent: LauncherSurface {}
                        onLoaded: {
                            if (item && item.appLaunched)
                                item.appLaunched.connect(function () { ShellState.closeSurfaces() })
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "wallpaper"
                        visible: active
                        sourceComponent: WallpaperSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "clipboard"
                        visible: active
                        sourceComponent: ClipboardSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "mixer"
                        visible: active
                        sourceComponent: MixerSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "audio"
                        visible: active
                        sourceComponent: AudioStudioSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "display"
                        visible: active
                        sourceComponent: DisplaySurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "wifi"
                        visible: active
                        sourceComponent: WifiSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "bluetooth"
                        visible: active
                        sourceComponent: BluetoothSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "media"
                        visible: active
                        sourceComponent: MediaSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "power"
                        visible: active
                        sourceComponent: PowerSurface {}
                        onLoaded: {
                            if (item && item.requestClose)
                                item.requestClose.connect(function () { ShellState.closeSurfaces() })
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "updates"
                        visible: active
                        sourceComponent: UpdateSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "diagnostics"
                        visible: active
                        sourceComponent: DiagnosticsSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "binds"
                        visible: active
                        sourceComponent: BindsSurface {}
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "dashboard"
                        visible: active
                        sourceComponent: DashboardSurface {
                            anchors.fill: parent
                            occupies: true
                            listenShell: false
                            hostMonitor: win.monitorName
                            revealDirection: win.bar
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: win.shownSurface === "resources"
                        visible: active
                        sourceComponent: ResourcesSurface {}
                        onLoaded: {
                            if (item && item.requestClose)
                                item.requestClose.connect(function () { ShellState.closeSurfaces() })
                        }
                    }

                    // Plugin surfaces are loaded from their own folders. They
                    // may import the shell modules with `import qs.theme`,
                    // `qs.shell`, `qs.modules.common`, … (see plugins/README.md).
                    Loader {
                        id: pluginLoader
                        anchors.fill: parent
                        active: win.shownSurface.indexOf("plugin:") === 0
                        visible: active
                        source: active ? PluginService.surfaceQml(win.shownSurface.substring(7)) : ""
                        onLoaded: {
                            if (item && item.requestClose)
                                item.requestClose.connect(function () { ShellState.closeSurfaces() })
                        }
                    }
                }
            }
        }
    }
}
