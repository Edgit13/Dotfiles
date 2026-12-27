//@ pragma UseQApplication
pragma ComponentBehavior: Bound

import "root:/shell"
import "root:/theme"
import "root:/services"
import "root:/states"
import "root:/osd"
import "root:/notifications"
import "root:/dock"
import "root:/settings"
import "root:/windows"
import "root:/gameoverlay"
import "root:/screentool"
import "root:/lockscreen"
import "root:/widgets/desktop"
import "root:/portal"
import "root:/surfaces"
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    Component.onCompleted: {
        LayoutService.ensure()
        GameModeState.ensure()
        RecordService.ensure()
        MonitorService.ensure()        // легкий процес-монітор (procwatch.py)
        TimerService.ensure()          // перечитати таймери utimer і заново запустити очікування після входу
        SessionService.ensure()        // застосувати таймери простою до swayidle
        NightLightService.ensure()     // застосувати нічний режим з налаштувань
        UpdateService.ensure()         // фонова перевірка оновлень (не блокує pacman)
        PluginService.ensure()         // знайти ~/.config/edots/plugins + вбудовані плагіни
    }

    id: root

    // ── Edots Picker: standalone file/folder/screen picker ──
    function openPicker(mode) {
        const m = String(mode || "menu")
        portalPickerHub.close()
        if (portalFilePicker.active) portalFilePicker.cancel()
        if (portalScreenPicker.active) portalScreenPicker.cancel()
        if (m === "menu") { portalPickerHub.open(); return }
        if (m === "screen") { portalScreenPicker.openStandalone(); return }
        portalFilePicker.openStandalone(m === "folder" ? "folder" : "file")
    }

    function closePicker() {
        portalPickerHub.close()
        if (portalFilePicker.active) portalFilePicker.cancel()
        if (portalScreenPicker.active) portalScreenPicker.cancel()
    }

    function finishPickerFile(data) {
        if (!data || Number(data.response) !== 0) return
        const uris = data.uris || []
        for (let i = 0; i < uris.length; i++) {
            let path = String(uris[i] || "")
            if (path.indexOf("file://") === 0) {
                try { path = decodeURIComponent(path.substring(7)) } catch (e) {}
            }
            if (path.length > 0) Quickshell.execDetached(["xdg-open", path])
        }
    }

    function finishPickerScreen(name) {
        const screen = String(name || "")
        if (screen.length === 0) return
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "--", screen])
        Quickshell.execDetached(["notify-send", "-a", "Edots", "-i", "video-display",
                                 Lang.t("ui.picker.screenCopied"), screen])
    }

    TaskManagerWindow { id: taskManagerWindow }
    SettingsWindow    { id: settingsWindow }
    ScreenTool        { id: screenTool }
    LockScreen        { id: lockScreen }
    LockDesktopEditor { id: lockDesktopEditor }
    PolkitDialog      { id: polkitDialog }
    ConvertRing       { id: convertRing }
    PortalFilePicker  {
        id: portalFilePicker
        onPicked: data => root.finishPickerFile(data)
    }
    PortalScreenPicker {
        id: portalScreenPicker
        onChosen: name => root.finishPickerScreen(name)
    }
    PortalPickerHub {
        id: portalPickerHub
        onChosen: mode => root.openPicker(mode)
    }

    Connections {
        target: ShellState

        function onOpenSettingsRequested()   { settingsWindow.open() }
        function onToggleSettingsRequested() { settingsWindow.toggle() }
        function onCloseSettingsRequested()  { settingsWindow.close() }

        function onOpenTasksRequested()   { taskManagerWindow.open() }
        function onToggleTasksRequested() { taskManagerWindow.toggle() }
        function onCloseTasksRequested()  { taskManagerWindow.close() }
    }

    // Settings → Plugins asks the service to open a panel; close Settings first
    // so the surface is not hidden behind the settings window.
    Connections {
        target: PluginService
        function onOpenSurfaceRequested(id) {
            ShellState.closeSettings()
            if (PluginService.hasSurface(id))
                ShellState.openSurface("plugin:" + id)
        }
    }

    IpcHandler {
        target: "pill"
        function showLauncher(): void   { ShellState.openSurface("launcher") }
        function toggleLauncher(): void { ShellState.toggleSurface("launcher") }
        function showWallpaper(): void   { ShellState.openSurface("wallpaper") }
        function toggleWallpaper(): void { ShellState.toggleSurface("wallpaper") }
        function showClipboard(): void   { ShellState.openSurface("clipboard") }
        function toggleClipboard(): void { ShellState.toggleSurface("clipboard") }
        function showMixer(): void   { ShellState.openSurface("mixer") }
        function toggleMixer(): void { ShellState.toggleSurface("mixer") }
        function showAudio(): void   { ShellState.openSurface("audio") }
        function toggleAudio(): void { ShellState.toggleSurface("audio") }
        function showDisplay(): void   { ShellState.openSurface("display") }
        function toggleDisplay(): void { ShellState.toggleSurface("display") }
        function showWifi(): void   { ShellState.openSurface("wifi") }
        function toggleWifi(): void { ShellState.toggleSurface("wifi") }
        function showBluetooth(): void   { ShellState.openSurface("bluetooth") }
        function toggleBluetooth(): void { ShellState.toggleSurface("bluetooth") }
        function showMedia(): void   { ShellState.openSurface("media") }
        function toggleMedia(): void { ShellState.toggleSurface("media") }
        function showPower(): void   { ShellState.openSurface("power") }
        function togglePower(): void { ShellState.toggleSurface("power") }
        function showUpdates(): void   { ShellState.openSurface("updates") }
        function toggleUpdates(): void { ShellState.toggleSurface("updates") }
        function showDiagnostics(): void   { ShellState.openSurface("diagnostics") }
        function toggleDiagnostics(): void { ShellState.toggleSurface("diagnostics") }
        function showBinds(): void   { ShellState.openSurface("binds") }
        function toggleBinds(): void { ShellState.toggleSurface("binds") }
        function showResources(): void   { ShellState.openSurface("resources") }
        function toggleResources(): void { ShellState.toggleSurface("resources") }
        function showSettings(): void   { ShellState.toggleSettings() }
        function toggleSettings(): void { ShellState.toggleSettings() }
        function close(): void { ShellState.closeSurfaces() }
    }

    IpcHandler {
        target: "audio"
        function open(): void   { ShellState.openSurface("audio") }
        function toggle(): void { ShellState.toggleSurface("audio") }
        function close(): void  { if (ShellState.activeSurface === "audio") ShellState.closeSurfaces() }
    }

    IpcHandler {
        target: "display"
        function open(): void   { ShellState.openSurface("display") }
        function toggle(): void { ShellState.toggleSurface("display") }
        function close(): void  { if (ShellState.activeSurface === "display") ShellState.closeSurfaces() }
        function revert(): void { DisplayService.revertNow() }
        function keep(): void   { DisplayService.keepChanges() }
        function apply(): void  { DisplayService.applyAll() }
        function refresh(): void { DisplayService.refresh() }
    }

    // per-app audio: open the mixer on its Apps tab
    IpcHandler {
        target: "appaudio"
        function open(): void {
            if (ShellState.activeSurface === "mixer")
                ShellState.openMixerTabRequested(3)
            else {
                ShellState.mixerTab = 3
                ShellState.openSurface("mixer")
            }
        }
        function refresh(): void { AudioService.refresh() }
    }

    // плагіни: qs ipc call plugins open world-clock | setEnabled world-clock true
    IpcHandler {
        target: "plugins"
        function open(id: string): void {
            if (PluginService.hasSurface(id)) ShellState.openSurface("plugin:" + id)
        }
        function toggle(id: string): void {
            if (PluginService.hasSurface(id)) ShellState.toggleSurface("plugin:" + id)
        }
        function close(): void {
            if (ShellState.activeSurface.indexOf("plugin:") === 0) ShellState.closeSurfaces()
        }
        function reload(): void { PluginService.refresh() }
        function setEnabled(id: string, enabled: bool): void { PluginService.setEnabled(id, enabled) }
        function openFolder(): void { PluginService.openFolder() }
    }

    IpcHandler {
        target: "launcher"
        function open(): void { ShellState.openSurface("launcher") }
    }

    IpcHandler {
        target: "bluetooth"
        function open(): void   { ShellState.openSurface("bluetooth") }
        function toggle(): void { ShellState.toggleSurface("bluetooth") }
        function close(): void  { if (ShellState.activeSurface === "bluetooth") ShellState.closeSurfaces() }
        function togglePower(): void { BluetoothService.togglePower() }
        function scan(): void   { BluetoothService.startScan() }
    }

    IpcHandler {
        target: "dashboard"
        function open(): void   { ShellState.openDashboard() }
        function toggle(): void { ShellState.toggleDashboard() }
        function close(): void  { ShellState.closeDashboard() }
    }

    IpcHandler {
        target: "tasks"
        function open(): void   { taskManagerWindow.open() }
        function toggle(): void { taskManagerWindow.toggle() }
        function close(): void  { taskManagerWindow.close() }
    }

    IpcHandler {
        target: "settingsapp"
        function open(): void   { settingsWindow.open() }
        function toggle(): void { settingsWindow.toggle() }
        function close(): void  { settingsWindow.close() }
        function openPage(name: string): void { settingsWindow.openPage(name) }
        function apps(): void   { settingsWindow.openPage("page.apps") }
    }

    IpcHandler {
        target: "nightlight"
        function toggle(): void   { NightLightService.toggle() }
        function on(): void       { NightLightService.setEnabled(true) }
        function off(): void      { NightLightService.setEnabled(false) }
        function setTemp(v: int): void { NightLightService.setTemp(v) }
        function apply(): void    { NightLightService.apply() }
    }

    IpcHandler {
        target: "updates"
        function refresh(): void   { UpdateService.refresh() }
        function updateAll(): void { UpdateService.updateAll() }
    }

    IpcHandler {
        target: "diagnostics"
        function refresh(): void { DiagnosticsService.refresh() }
    }

    IpcHandler {
        target: "screentool"
        function open(): void   { screenTool.start() }
        function close(): void  { screenTool.dismiss() }
        function ocr(): void    { screenTool.startWith("ocr") }
        function lens(): void   { screenTool.startWith("lens") }
        // Circle to Search: обведи область → Google Lens  (bind: qs ipc call screentool circle)
        function circle(): void { screenTool.startCircle() }
        // під час запису toggle зупиняє його (той самий SUPER+U / Print)
        function toggle(): void { if (RecordService.recording) RecordService.stop(); else screenTool.toggle() }
        function stop(): void   { RecordService.stop() }
    }

    Variants {
        model: Quickshell.screens
        SurfaceOverlay {}
    }
    // Super+/ — повноекранний пошук гарячих клавіш у стилі огляду віджетів
    Variants {
        model: Quickshell.screens
        BindsOverlayWindow {}
    }

    // власний демон сповіщень: спливаючі вікна + центр (swaync більше не потрібен)
    Variants {
        model: Quickshell.screens
        NotificationPopups {}
    }
    Variants {
        model: Quickshell.screens
        NotificationCenter {}
    }
    IpcHandler {
        target: "notifications"
        function toggle(): void { NotificationService.toggleCenter() }
        function open(): void   { NotificationService.openCenter() }
        function close(): void  { NotificationService.closeCenter() }
        function clear(): void  { NotificationService.clearAll() }
        function clearRead(): void { NotificationService.clearRead() }
        function read(): void   { NotificationService.markAllRead() }
        function dnd(): void    { NotificationService.setDnd(!NotificationService.dnd) }
        function muteApp(key: string): void   { NotificationService.muteApp(key) }
        function unmuteApp(key: string): void { NotificationService.unmuteApp(key) }
        function blockApp(key: string): void {
            if (NotificationService.setRule("blocked", key, true)) NotificationService.clearApp(key)
        }
        function unblockApp(key: string): void { NotificationService.setRule("blocked", key, false) }
        function priorityApp(key: string): void { NotificationService.setRule("priority", key, true) }
        function unpriorityApp(key: string): void { NotificationService.setRule("priority", key, false) }
    }

    // M3 OSD (гучність / яскравість)
    Variants {
        model: Quickshell.screens
        OsdWindow {}
    }

    // клавіші: qs -c <cfg> ipc call osd volumeUp  (не обов'язково — OSD і так реагує на зміни)
    IpcHandler {
        target: "osd"
        function volumeUp(): void         { OsdService.volumeStep(0.05) }
        function volumeDown(): void       { OsdService.volumeStep(-0.05) }
        function volumeMute(): void       { OsdService.volumeMute() }
        function brightnessUp(): void     { OsdService.brightnessStep(5) }
        function brightnessDown(): void   { OsdService.brightnessStep(-5) }
    }

    // стан полікіт-агента: qs ipc call polkit status
    IpcHandler {
        target: "polkit"
        function status(): string {
            if (!PolkitService.registered) return "inactive"
            return PolkitService.active ? "asking" : "ready"
        }
        function cancel(): void { PolkitService.cancel() }
    }

    // xdg-desktop-portal: нативний FileChooser (edots-portal викликає open/close)
    IpcHandler {
        target: "filepicker"
        function ping(): string { return "ready" }
        function open(id: string): void { portalFilePicker.openRequest(id) }
        function close(id: string): void { portalFilePicker.dismissRequest(id) }
        function status(): string { return portalFilePicker.active ? "open" : "idle" }
    }

    // xdg-desktop-portal-wlr chooser: qs -c bar ipc call portal screen <fifo>
    IpcHandler {
        target: "portal"
        function screen(fifo: string, helper: string): void { portalScreenPicker.open(fifo, helper, "", "") }
        function cancelScreen(): void { portalScreenPicker.cancel() }
        function status(): string {
            if (portalScreenPicker.active) return "screen"
            return portalFilePicker.active ? "file" : "idle"
        }
    }

    // Edots Picker app: `edots picker [file|folder|screen]`
    IpcHandler {
        target: "picker"
        function open(mode: string): string { root.openPicker(mode); return "ok" }
        function file(): void { root.openPicker("file") }
        function folder(): void { root.openPicker("folder") }
        function screen(): void { root.openPicker("screen") }
        function close(): void { root.closePicker() }
        function status(): string {
            if (portalPickerHub.active) return "menu"
            if (portalScreenPicker.active) return "screen"
            if (portalFilePicker.active) return "files"
            return "idle"
        }
    }

    // кільце конвертації: qs ipc call convert open <payload.json>
    IpcHandler {
        target: "convert"
        function open(path: string): void { ConvertService.openFrom(path) }
        function close(): void { ConvertService.close() }
        function select(kind: string): void {
            if (["image", "video", "audio"].indexOf(kind) >= 0) ConvertService.level = kind
        }
        function pick(fmt: string): void { ConvertService.pick(fmt) }
        function status(): string {
            return ConvertService.open ? "open" : (ConvertService.busy ? "busy" : "idle")
        }
    }

    // анімація перемикання теми (повноекранний click-through шар)
    Variants {
        model: Quickshell.screens
        ThemeTransitionOverlay {}
    }

    // qs ipc call theme toggleDesign | setDesign nothing | toggleMode | setMode dark | setTransition dots
    IpcHandler {
        target: "theme"
        function setDesign(name: string): void {
            if (["material", "nothing", "punktum", "punktum-extended", "linear"].indexOf(name) < 0) return
            Theme.set("design", name)
        }
        function toggleDesign(): void {
            const order = ["material", "nothing", "punktum", "punktum-extended", "linear"]
            const i = order.indexOf(ThemeSettings.wantedDesign)
            Theme.set("design", order[(i + 1) % order.length])
        }
        function setMode(mode: string): void { Theme.set("mode", mode) }
        // «сила» Punktum для слабких ПК: full | balanced | light
        function setLockStyle(name: string): void {
            if (["field", "band"].indexOf(name) < 0) return
            Settings.set("theme", "punktumLock", name)
        }
        function setProgressive(on: bool): void { Settings.set("theme", "punktumProgressive", on) }
        function setPower(name: string): void {
            if (["full", "balanced", "light"].indexOf(name) < 0) return
            Settings.set("theme", "punktumPower", name)
        }
        function togglePower(): void {
            const order = ["full", "balanced", "light"]
            Settings.set("theme", "punktumPower", order[(order.indexOf(ThemeSettings.punktumPower) + 1) % order.length])
        }
        function toggleMode(): void { Theme.set("mode", ThemeSettings.wantedMode === "light" ? "dark" : "light") }
        function setTransition(style: string): void { Theme.set("transition", style) }
    }

    // qs ipc call session apply|lock|suspend|logout|reboot|poweroff
    IpcHandler {
        target: "session"
        function apply(): void { SessionService.apply() }
        function lock(): void { Quickshell.execDetached(["python3", SessionService.helper, "lock"]) }
        function suspend(): void { Quickshell.execDetached(["python3", SessionService.helper, "suspend"]) }
        function logout(): void { Quickshell.execDetached(["python3", SessionService.helper, "logout"]) }
        function reboot(): void { Quickshell.execDetached(["python3", SessionService.helper, "reboot"]) }
        function poweroff(): void { Quickshell.execDetached(["python3", SessionService.helper, "poweroff"]) }
    }

    IpcHandler {
        target: "monitor"
        function relief(minutes: int): void { MonitorService.startRelief(minutes > 0 ? minutes : 0) }
        function reliefStop(): void { ReliefState.stop() }
        function scan(): void { MonitorService.startScan() }
        function thawAll(): void { MonitorService.thawAll() }
    }

    // віджети робочого столу (Settings → Віджети); qs ipc call widgets toggle
    Variants {
        model: Quickshell.screens
        DesktopWidgetsWindow {}
    }
    Variants {
        model: Quickshell.screens
        WidgetPickerWindow {}
    }
    IpcHandler {
        target: "widgets"
        function toggle(): void { Settings.set("widgets", "enabled", !WidgetsConfig.enabled) }
        function show(): void   { Settings.set("widgets", "enabled", true) }
        function hide(): void   { Settings.set("widgets", "enabled", false) }
        function edit(): void   { if (WidgetsConfig.editing) WidgetsConfig.setEditing(false); else WidgetsConfig.startEdit() }
        function picker(): void { WidgetsConfig.togglePicker() }
        function pickerOpen(): void { WidgetsConfig.openPicker() }
        function pickerClose(): void { WidgetsConfig.closePicker() }
        function preset(name: string): void { WidgetsConfig.applyPreset(name) }
        function reset(): void  { WidgetsConfig.resetPlacement() }
        // реєстр власних віджетів (див. widgets/README.md)
        function reload(): void { WidgetRegistry.reload() }
        function list(): string { return WidgetRegistry.ids.map(function (id) { return (WidgetsConfig.enabledOf(id) ? "[x] " : "[ ] ") + id }).join("\n") }
        function enable(id: string): void  { if (WidgetRegistry.byId(id)) WidgetsConfig.setEnabled(id, true) }
        function disable(id: string): void { if (WidgetRegistry.byId(id)) WidgetsConfig.setEnabled(id, false) }
        function create(id: string, name: string, template: string): void { WidgetRegistry.create(id, name, template) }
    }

    // ігровий оверлей (FPS/CPU/GPU) — на шарі Overlay, видно навіть над повноекранними іграми
    Variants {
        model: Quickshell.screens
        GameOverlay {}
    }

    Bar {}
    DockLoader {}
}
