import "root:/services"
import "root:/settings"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// bar/screentool/ScreenTool.qml — M3 область виділення + скріншот.
// Активується через IPC: ipc call screentool toggle|open|close.
// При кожному відкритті: скидає стан, робить свіжий grim -o <screen>.
Item {
    id: root

    property bool active: false
    property string intent: ""          // "" | "ocr" | "lens" — run on region release

    property bool circleShot: false     // запущено через IPC circle → після пошуку повертаємо режим Region

    function start()   { intent = ""; active = true }
    function startWith(kind) {
        if (kind === "ocr") mode = "region"
        intent = kind
        active = true
    }
    // Circle to Search: обведи будь-що на екрані → одразу Google Lens
    function startCircle() { circleShot = true; mode = "circle"; intent = "lens"; active = true }
    function dismiss() {
        active = false; busy = false; intent = ""
        if (circleShot) { circleShot = false; mode = "region" }
    }
    function toggle()  { active ? dismiss() : start() }

    property string mode: "region"      // region | screen | circle
    property bool toClipboard: true
    property bool toFile: true
    property int delaySec: 0
    property bool busy: false
    readonly property string recAudio: RecordService.optAudio      // system | mic | none (Settings → Запис екрана)

    readonly property string saveDir: String(Settings.get("capture", "screenshotDir")
        || (Quickshell.env("HOME") + "/Pictures/Screenshots")).replace("~", Quickshell.env("HOME"))

    // Capture settings (Settings → Capture & recording)
    readonly property string ocrLang:       String(Settings.get("capture", "ocrLang") || "auto")
    readonly property bool   ocrSingleLine: Settings.get("capture", "ocrSingleLine") === true
    readonly property bool   ocrRaw:        Settings.get("capture", "ocrRaw") === true
    readonly property bool   ocrNotify:     Settings.get("capture", "ocrNotify") !== false
    readonly property bool   circleAuto:    Settings.get("capture", "circleAutoSearch") !== false
    readonly property string lensOpen:      String(Settings.get("capture", "lensOpen") || "newtab")
    readonly property string lensBrowser:   String(Settings.get("general", "browser") || "firefox").split("/").pop()

    // QuickSnip-style OCR smart actions (Settings → Capture & recording)
    readonly property string ocrSearchEngine:  String(Settings.get("capture", "ocrSearchEngine") || "google")
    readonly property string ocrSearchOpen:    String(Settings.get("capture", "ocrSearchOpen") || "newtab")
    readonly property string ocrTranslateLang: String(Settings.get("capture", "ocrTranslateLang") || "en")
    readonly property string ocrTranslateOpen: String(Settings.get("capture", "ocrTranslateOpen") || "newtab")
    readonly property string ocrAiProvider:    String(Settings.get("capture", "ocrAiProvider") || "chatgpt")
    readonly property string ocrAiOpen:        String(Settings.get("capture", "ocrAiOpen") || "newtab")
    readonly property string ocrSmartOpen:     String(Settings.get("capture", "ocrSmartOpen") || "newtab")
    readonly property int    ocrAiThreshold:   Number(Settings.get("capture", "ocrAiThreshold") || 15)

    Ocr  { id: ocr }
    Lens { id: lens; bgColor: M3.surfaceContainerHigh; fgColor: M3.fgSurface }

    Process {
        id: proc
        onExited: { root.busy = false; root.active = false }
    }

    // OCR / Lens run after the overlay closes; they must not touch the capture state.
    Process { id: actionProc }

    function runOcr(image, x, y, w, h, single, raw, lang, notify) {
        if (w < 2 || h < 2) return
        dismiss()
        const sl = single === undefined ? ocrSingleLine : single
        const rm = raw === undefined ? ocrRaw : raw
        const lg = lang === undefined ? ocrLang : lang
        const nt = notify === undefined ? ocrNotify : notify
        actionProc.command = ["sh", "-c",
            ocr.getCommand(image, Math.round(x), Math.round(y), Math.round(w), Math.round(h),
                           sl, rm, lg, nt)]
        actionProc.running = true
    }

    function runLens(image, x, y, w, h) {
        if (w < 2 || h < 2) return
        dismiss()
        const ts = Date.now()
        const jpg = "/tmp/edots-lens-" + ts + ".jpg"
        const html = "/tmp/edots-lens-" + ts + ".html"
        actionProc.command = ["sh", "-c",
            lens.getCommand(image, jpg, html, Math.round(x), Math.round(y), Math.round(w), Math.round(h),
                            lensOpen, lensBrowser)]
        actionProc.running = true
    }

    function ocrTsvCommand(image, x, y, w, h, lang) {
        return ocr.getTsvCommand(image, x, y, w, h, lang)
    }

    function shellQuote(text) {
        return String(text || "").replace(/'/g, "'\\''")
    }

    function sanitizeOcrText(text) {
        return String(text || "").replace(/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F-\x9F]/g, "")
    }

    function cleanOcrUrl(text) {
        let url = String(text || "").trim().replace(/\s+/g, "")
        url = url.replace(/[|]/g, "l")
        url = url.replace(/[{}\[\]<>]/g, "")
        url = url.replace(/,,/g, ",")
        url = url.replace(/\.\./g, ".")
        if (!url.match(/^https?:\/\//i)) {
            if (url.startsWith("www.")) url = "https://" + url
            else if (url.match(/^[a-zA-Z0-9-]+\.[a-zA-Z]{2,}/)) url = "https://" + url
        }
        return url
    }

    function analyzeOcrText(text) {
        if (!text) return "search"
        const trimmed = String(text).trim()
        if (!trimmed) return "search"
        const noSpaces = trimmed.replace(/\s+/g, "")
        const strictUrl = /^(https?:\/\/.*|www\..*|([a-zA-Z0-9-]+\.)+(com|org|net|io|co|us|uk|dev|app|me|info|edu|gov|tv|ai|gg|to|ru|de|cn|jp|br|eu|in)(\/.*)?|(\d{1,3}\.){3}\d{1,3}(:\d+)?(\/.*)?)$/i
        if (strictUrl.test(noSpaces)) return "url"
        const codeRegex = /\{|\}|;|function|const|var|let|if|while|import|return/g
        const codeMatches = trimmed.match(codeRegex)
        if (codeMatches && codeMatches.length > 3) return "code"
        const words = trimmed.split(/\s+/).filter(function(w) { return w.length > 0 })
        if (words.length <= 2) {
            if (/[.\/\\?&=]/.test(trimmed)) return "search"
            return "dictionary"
        }
        if (words.length >= ocrAiThreshold) return "ai"
        return "search"
    }

    function buildSearchUrl(text) {
        const query = encodeURIComponent(text)
        const engines = {
            "google": "https://www.google.com/search?q=%s&cs=1",
            "duckduckgo": "https://duckduckgo.com/?q=%s",
            "ddg": "https://duckduckgo.com/?q=%s",
            "bing": "https://www.bing.com/search?q=%s",
            "brave": "https://search.brave.com/search?q=%s"
        }
        const key = String(ocrSearchEngine || "google").trim().toLowerCase()
        let format = engines[key] || engines.google
        return format.replace("%s", query)
    }

    function buildAiUrl(text) {
        const query = encodeURIComponent(text)
        const providers = {
            "chatgpt": "https://chatgpt.com/?q=%s",
            "claude": "https://claude.ai/new?q=%s",
            "grok": "https://grok.com/?q=%s"
        }
        const key = String(ocrAiProvider || "chatgpt").trim().toLowerCase()
        let format = providers[key] || providers.chatgpt
        return format.replace("%s", query)
    }

    function copyOcrText(text) {
        const clean = sanitizeOcrText(text)
        if (clean.length === 0) return
        const escaped = shellQuote(clean)
        let cmd = "printf '%s' '" + escaped + "' | wl-copy"
        if (ocrNotify) {
            const oneLine = clean.replace(/\n/g, " ").replace(/\s+/g, " ").trim()
            const truncated = oneLine.length > 100 ? oneLine.substring(0, 97) + "..." : oneLine
            cmd += " && notify-send -a OCR 'Copied' '" + shellQuote(truncated) + "' -t 3000"
        }
        dismiss()
        actionProc.command = ["sh", "-c", cmd]
        actionProc.running = true
    }

    function openOcrUrl(url, openIn) {
        const cleanUrl = sanitizeOcrText(String(url || "").trim())
        if (cleanUrl.length === 0) return
        if (openIn === "sidebar") {
            const escaped = shellQuote(cleanUrl)
            const browser = shellQuote(lensBrowser || "firefox")
            const cmd = "OLD_CLIP=$(wl-paste --no-newline --type text/plain 2>/dev/null || true); " +
                "printf '%s' '" + escaped + "' | wl-copy && " +
                "sleep 0.1 && wlrctl window focus " + browser + " && " +
                "sleep 0.2 && wtype -M alt -k s -m alt && " +
                "sleep 0.3 && if [ \"$(wl-paste)\" = \"OPEN_SIDEBAR_PLEASE\" ]; then " +
                "wtype -M alt -k g -m alt && " +
                "sleep 0.1 && printf '%s' '" + escaped + "' | wl-copy; fi; " +
                "sleep 1; printf '%s' \"$OLD_CLIP\" | wl-copy"
            dismiss()
            actionProc.command = ["sh", "-c", cmd]
            actionProc.running = true
        } else {
            dismiss()
            Quickshell.execDetached(["xdg-open", cleanUrl])
        }
    }

    function runOcrSmartAction(text) {
        const sanitized = sanitizeOcrText(text).trim()
        if (sanitized.length === 0) return
        const action = analyzeOcrText(sanitized)
        if (action === "url")
            openOcrUrl(cleanOcrUrl(sanitized), ocrSmartOpen)
        else if (action === "code")
            openOcrUrl(buildAiUrl("Explain this code and show errors if any:\n\n" + sanitized), ocrAiOpen)
        else if (action === "dictionary")
            openOcrUrl(buildSearchUrl("define " + sanitized), ocrSearchOpen)
        else if (action === "ai")
            openOcrUrl(buildAiUrl(sanitized), ocrAiOpen)
        else
            openOcrUrl(buildSearchUrl(sanitized), ocrSearchOpen)
    }

    function translateOcrText(text) {
        const clean = sanitizeOcrText(text)
        if (clean.length === 0) return
        const lang = encodeURIComponent(String(ocrTranslateLang || "en").trim() || "en")
        const query = encodeURIComponent(clean)
        openOcrUrl("https://translate.google.com/?sl=auto&tl=" + lang + "&text=" + query + "&op=translate",
                   ocrTranslateOpen)
    }

    function _q()   { return String.fromCharCode(34) }   // "  (без \ в QML-джерелі)
    function _nl()  { return String.fromCharCode(10) }   // \n

    function capture(geometry) {
        busy = true
        const q  = _q()
        const nl = _nl()
        let s = ""
        if (delaySec > 0)
            s += "notify-send -a Screenshot -t 1500 " + q + "Capturing in " + delaySec + "s" + q + nl
        s += "sleep " + (0.35 + delaySec) + nl
        s += "d=" + q + "$1" + q + "; g=" + q + "$2" + q + "; clip=" + q + "$3" + q + "; save=" + q + "$4" + q + nl
        s += "if [ " + q + "$save" + q + " = 1 ]; then mkdir -p " + q + "$d" + q + "; f=" + q + "$d/Screenshot_$(date +%Y-%m-%d_%H-%M-%S).png" + q + "; else f=" + q + "$(mktemp --suffix=.png)" + q + "; fi" + nl
        s += "grim -g " + q + "$g" + q + " " + q + "$f" + q + " || { notify-send -u critical -a Screenshot " + q + "Screenshot failed" + q + "; exit 1; }" + nl
        s += "[ " + q + "$clip" + q + " = 1 ] && wl-copy --type image/png < " + q + "$f" + q + nl
        s += "if [ " + q + "$save" + q + " = 1 ]; then msg=" + q + "$f" + q + "; else msg=" + q + "Copied to clipboard" + q + "; fi" + nl
        s += "notify-send -a Screenshot -i " + q + "$f" + q + " " + q + "Screenshot captured" + q + " " + q + "$msg" + q + nl
        proc.command = ["sh", "-c", s, "sh", saveDir, geometry,
                        toClipboard ? "1" : "0", toFile ? "1" : "0"]
        proc.running = true
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            visible: root.active && !root.busy && win.ready
            WlrLayershell.namespace: "edots-screenshot"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.active
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            property real x1: 0
            property real y1: 0
            property real x2: 0
            property real y2: 0
            property bool hasSel: false
            property bool dragging: false
            property bool ready: false
            property var lasso: []                 // точки обводки (Circle to Search)
            property real hueShift: 0
            property string ocrPhase: ""            // "" | loading | words
            property bool ocrDirect: false
            property bool ocrSingleMode: false
            property bool ocrRawMode: false
            property int ocrToken: 0
            readonly property string activeOcrMode: ocrDirect ? "direct" : ocrSingleMode ? "single" : ocrRawMode ? "raw" : ""
            readonly property bool ocrActive: ocrPhase !== ""
            readonly property string shotPath: "/tmp/edots-screenshot-" + (screen ? screen.name : "x") + ".png"
            readonly property real sx: Math.min(x1, x2)
            readonly property real sy: Math.min(y1, y2)
            readonly property real sw: Math.abs(x2 - x1)
            readonly property real sh: Math.abs(y2 - y1)
            readonly property bool showSel: (root.mode === "region" || root.mode === "circle") && hasSel
            // grim -o writes the physical pixels; the overlay works in logical ones.
            readonly property real shotScale: (shotImage.sourceSize.width > 0 && canvas.width > 0)
                ? shotImage.sourceSize.width / canvas.width
                : 1

            OcrSelect {
                id: selectMode
                stripNewlines: root.ocrSingleLine || win.ocrSingleMode
                rawMode: root.ocrRaw || win.ocrRawMode
            }

            function selectionRect() {
                if (root.mode === "screen")
                    return { x: 0, y: 0,
                             w: shotImage.sourceSize.width > 0 ? shotImage.sourceSize.width : screen.width,
                             h: shotImage.sourceSize.height > 0 ? shotImage.sourceSize.height : screen.height }
                if (!hasSel) return null
                const k = shotScale
                return { x: sx * k, y: sy * k, w: sw * k, h: sh * k }
            }

            function resetOcrState() {
                ocrToken++
                ocrPhase = ""
                ocrDirect = false
                ocrSingleMode = false
                ocrRawMode = false
                selectMode.reset()
                selectMode.regionX = 0
                selectMode.regionY = 0
                selectMode.regionW = 0
                selectMode.regionH = 0
                selectMode.monitorScale = 1
                if (ocrTsvProc.running) ocrTsvProc.running = false
            }

            function setOcrMode(mode) {
                if (mode === "direct") ocrDirect = !ocrDirect
                else if (mode === "single") ocrSingleMode = !ocrSingleMode
                else if (mode === "raw") ocrRawMode = !ocrRawMode
                if (mode === "direct" && ocrDirect) { ocrSingleMode = false; ocrRawMode = false }
                if (mode === "single" && ocrSingleMode) { ocrDirect = false; ocrRawMode = false }
                if (mode === "raw" && ocrRawMode) { ocrDirect = false; ocrSingleMode = false }
            }

            function startOcrRect(r) {
                if (!r || r.w < 2 || r.h < 2) return
                const ps = shotScale > 0 ? shotScale : 1
                selectMode.reset()
                selectMode.regionX = r.x / ps
                selectMode.regionY = r.y / ps
                selectMode.regionW = r.w / ps
                selectMode.regionH = r.h / ps
                selectMode.loading = true
                ocrPhase = "loading"
                const area = r.w * r.h
                const isSmall = area < 40000
                const isTiny = r.h < 30
                let factor = 1.0
                if (isTiny) factor = 4.0
                else if (isSmall) factor = 2.0
                selectMode.monitorScale = ps * factor
                ocrToken++
                ocrTsvProc._token = ocrToken
                ocrTsvProc._collected = ""
                ocrTsvProc.command = ["sh", "-c",
                    root.ocrTsvCommand(shotPath, Math.round(r.x), Math.round(r.y),
                                       Math.round(r.w), Math.round(r.h), root.ocrLang)]
                ocrTsvProc.running = true
            }

            function doOcr() {
                if (ocrPhase !== "") return
                const r = selectionRect()
                if (!r) return
                const x = Math.round(r.x)
                const y = Math.round(r.y)
                const w = Math.round(r.w)
                const h = Math.round(r.h)
                if (w < 2 || h < 2) return
                // Persistent settings (ocrSingleLine / ocrRaw) only change how
                // selected words are formatted; the QuickSnip-style keys
                // S/R/D switch to direct one-shot OCR for this overlay session.
                if (ocrDirect || ocrSingleMode || ocrRawMode) {
                    root.runOcr(shotPath, x, y, w, h,
                                root.ocrSingleLine || ocrSingleMode,
                                root.ocrRaw || ocrRawMode,
                                root.ocrLang, root.ocrNotify)
                } else {
                    startOcrRect({ x: x, y: y, w: w, h: h })
                }
            }

            function copySelectedOcr() {
                const text = selectMode.getSelectedText()
                if (text.length > 0) root.copyOcrText(text)
            }

            function smartSelectedOcr() {
                const text = selectMode.getSelectedText()
                if (text.length > 0) root.runOcrSmartAction(text)
            }

            function translateSelectedOcr() {
                const text = selectMode.getSelectedText()
                if (text.length > 0) root.translateOcrText(text)
            }

            function lensSelectedOcr() {
                const ps = shotScale > 0 ? shotScale : 1
                const x = Math.round(selectMode.regionX * ps)
                const y = Math.round(selectMode.regionY * ps)
                const w = Math.round(selectMode.regionW * ps)
                const h = Math.round(selectMode.regionH * ps)
                root.runLens(shotPath, x, y, w, h)
            }

            function doLens() {
                const r = selectionRect()
                if (r) root.runLens(shotPath, r.x, r.y, r.w, r.h)
            }

            function doCapture() {
                if (!(root.toFile || root.toClipboard)) return
                if (root.mode === "screen") {
                    root.capture(screen.x + "," + screen.y + " " + screen.width + "x" + screen.height)
                } else if (hasSel) {
                    root.capture(Math.round(screen.x + sx) + "," + Math.round(screen.y + sy) + " " +
                                 Math.round(sw) + "x" + Math.round(sh))
                }
            }

            // запис: закриваємо оверлей і віддаємо область скрипту screenrec.sh (він сам чекає, поки оверлей зникне)
            function doRecord() {
                let geom = "", out = ""
                if (root.mode === "screen") out = screen.name
                else if (hasSel) geom = Math.round(screen.x + sx) + "," + Math.round(screen.y + sy) + " " +
                                        Math.round(sw) + "x" + Math.round(sh)
                else return
                const d = root.delaySec
                root.dismiss()
                RecordService.start(geom, out, d)
            }

            function resetAndGrab() {
                win.ready = false
                win.hasSel = false
                win.x1 = win.x2 = win.y1 = win.y2 = 0
                win.dragging = false
                win.lasso = []
                win.resetOcrState()
                grabProc.running = true
            }

            Process {
                id: grabProc
                command: ["grim", "-o", win.screen.name, win.shotPath]
                onExited: win.ready = true
            }

            Process {
                id: ocrTsvProc
                property string _collected: ""
                property int _token: 0
                running: false

                stdout: StdioCollector {
                    onStreamFinished: ocrTsvProc._collected = text || ""
                }
                stderr: StdioCollector {
                    onStreamFinished: {
                        if (text && text.trim().length > 0)
                            console.log("[edots-ocr] " + text.trim())
                    }
                }
                onExited: (code) => {
                    if (_token !== win.ocrToken) {
                        _collected = ""
                        return
                    }
                    if (code === 0 && _collected.length > 0)
                        selectMode.words = selectMode.parseTSV(_collected)
                    else
                        selectMode.words = []
                    selectMode.loading = false
                    win.ocrPhase = "words"
                    _collected = ""
                }
            }

            Connections {
                target: root
                function onActiveChanged() {
                    if (root.active) win.resetAndGrab()
                    else {
                        win.resetOcrState()
                        win.ready = false
                        win.hasSel = false
                    }
                }
            }

            FocusScope {
                id: canvas
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.dismiss()
                Keys.onReturnPressed: {
                    if (win.ocrPhase === "words") win.copySelectedOcr()
                    else if (win.ocrPhase === "") win.doCapture()
                }
                Keys.onEnterPressed: {
                    if (win.ocrPhase === "words") win.copySelectedOcr()
                    else if (win.ocrPhase === "") win.doCapture()
                }
                Keys.onPressed: e => {
                    if (e.isAutoRepeat) return
                    if (win.ocrPhase !== "") return
                    if (e.key === Qt.Key_R) {
                        if (e.modifiers & Qt.ShiftModifier) win.doRecord()
                        else win.setOcrMode("raw")
                        e.accepted = true
                    } else if (e.key === Qt.Key_D) {
                        win.setOcrMode("direct"); e.accepted = true
                    } else if (e.key === Qt.Key_S) {
                        win.setOcrMode("single"); e.accepted = true
                    } else if (e.key === Qt.Key_O) {
                        win.doOcr(); e.accepted = true
                    } else if (e.key === Qt.Key_L) {
                        if (win.ocrPhase === "words") win.lensSelectedOcr(); else win.doLens()
                        e.accepted = true
                    } else if (e.key === Qt.Key_C) {
                        root.mode = "circle"; win.hasSel = false; win.lasso = []; e.accepted = true
                    }
                }

                onVisibleChanged: if (visible) canvas.forceActiveFocus()

                Image {
                    id: shotImage
                    anchors.fill: parent
                    source: win.ready ? "file://" + win.shotPath : ""
                    cache: false
                    asynchronous: false
                    fillMode: Image.Stretch
                }

                readonly property color scrimColor: root.mode === "screen" ? M3.scrimLight : M3.scrim
                Rectangle { color: canvas.scrimColor; x: 0; y: 0; width: canvas.width
                            height: win.showSel ? win.sy : canvas.height }
                Rectangle { color: canvas.scrimColor; visible: win.showSel
                            x: 0; y: win.sy; width: win.sx; height: win.sh }
                Rectangle { color: canvas.scrimColor; visible: win.showSel
                            x: win.sx + win.sw; y: win.sy
                            width: canvas.width - (win.sx + win.sw); height: win.sh }
                Rectangle { color: canvas.scrimColor; visible: win.showSel
                            x: 0; y: win.sy + win.sh
                            width: canvas.width; height: canvas.height - (win.sy + win.sh) }

                Rectangle {
                    visible: root.mode === "screen" && !win.ocrActive
                    anchors.fill: parent
                    anchors.margins: 6
                    radius: M3.nothing ? 22 : 28
                    color: "transparent"
                    border.color: M3.nothing ? M3.fgSurface : M3.primary
                    border.width: M3.nothing ? 1 : 3
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    enabled: root.mode === "region" && !win.ocrActive
                    cursorShape: Qt.CrossCursor
                    property string op: ""
                    property real lx: 0
                    property real ly: 0

                    function inside(mx, my) {
                        return win.hasSel && mx >= win.sx && mx <= win.sx + win.sw
                            && my >= win.sy && my <= win.sy + win.sh
                    }

                    onPressed: mouse => {
                        if (inside(mouse.x, mouse.y)) {
                            op = "move"; lx = mouse.x; ly = mouse.y
                        } else {
                            op = "create"
                            win.x1 = win.x2 = mouse.x
                            win.y1 = win.y2 = mouse.y
                            win.hasSel = false
                            win.dragging = true
                        }
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return
                        if (op === "create") {
                            win.x2 = Math.max(0, Math.min(canvas.width, mouse.x))
                            win.y2 = Math.max(0, Math.min(canvas.height, mouse.y))
                            win.hasSel = Math.abs(win.x2 - win.x1) > 3 || Math.abs(win.y2 - win.y1) > 3
                        } else if (op === "move") {
                            const dx = Math.max(-win.sx, Math.min(canvas.width - (win.sx + win.sw), mouse.x - lx))
                            const dy = Math.max(-win.sy, Math.min(canvas.height - (win.sy + win.sh), mouse.y - ly))
                            win.x1 += dx; win.x2 += dx; win.y1 += dy; win.y2 += dy
                            lx = mouse.x; ly = mouse.y
                        }
                    }
                    onReleased: {
                        if (op === "create") {
                            const a = Math.min(win.x1, win.x2), b = Math.min(win.y1, win.y2)
                            const c = Math.max(win.x1, win.x2), d = Math.max(win.y1, win.y2)
                            win.x1 = a; win.y1 = b; win.x2 = c; win.y2 = d
                            if (c - a < 8 || d - b < 8) win.hasSel = false
                            win.dragging = false
                        }
                        op = ""
                        if (root.intent === "ocr") win.doOcr()
                        else if (root.intent === "lens") win.doLens()
                    }
                    onDoubleClicked: mouse => { if (inside(mouse.x, mouse.y)) win.doCapture() }
                }

                // ---- Circle to Search: вільна обводка (lasso) ----
                MouseArea {
                    id: lassoArea
                    anchors.fill: parent
                    enabled: root.mode === "circle" && !win.ocrActive
                    visible: enabled
                    cursorShape: Qt.CrossCursor
                    onPressed: mouse => {
                        win.hasSel = false
                        win.dragging = true
                        win.lasso = [{ x: mouse.x, y: mouse.y }]
                        lassoCanvas.requestPaint()
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return
                        const l = win.lasso[win.lasso.length - 1]
                        if (Math.abs(mouse.x - l.x) + Math.abs(mouse.y - l.y) < 4) return
                        win.lasso.push({ x: mouse.x, y: mouse.y })
                        lassoCanvas.requestPaint()
                    }
                    onReleased: {
                        win.dragging = false
                        const p = win.lasso
                        if (p.length < 6) { win.lasso = []; lassoCanvas.requestPaint(); return }
                        let a = 1e9, b = 1e9, c = -1e9, d = -1e9
                        for (let i = 0; i < p.length; i++) {
                            a = Math.min(a, p[i].x); b = Math.min(b, p[i].y)
                            c = Math.max(c, p[i].x); d = Math.max(d, p[i].y)
                        }
                        if (c - a < 24 || d - b < 24) { win.lasso = []; lassoCanvas.requestPaint(); return }
                        const pad = 14   // трохи контексту навколо обводки, як у Pixel
                        win.x1 = Math.max(0, a - pad);                 win.y1 = Math.max(0, b - pad)
                        win.x2 = Math.min(canvas.width, c + pad);      win.y2 = Math.min(canvas.height, d + pad)
                        win.hasSel = true
                        if (root.intent === "ocr") win.doOcr()
                        else if (root.intent === "lens" || root.circleAuto) win.doLens()
                    }
                }
                Timer {   // переливається кольорами Google, поки малюєш
                    interval: 33; repeat: true
                    running: root.mode === "circle" && win.dragging
                    onTriggered: { win.hueShift = (win.hueShift + 0.018) % 1; lassoCanvas.requestPaint() }
                }
                Canvas {
                    id: lassoCanvas
                    anchors.fill: parent
                    visible: root.mode === "circle" && !win.ocrActive
                    // палітра Google: синій → червоний → жовтий → зелений
                    readonly property var pal: [[66, 133, 244], [234, 67, 53], [251, 188, 5], [52, 168, 83]]
                    function col(t, a) {
                        const n = pal.length, q = t * n, i = Math.floor(q) % n, f = q - Math.floor(q)
                        const c1 = pal[i], c2 = pal[(i + 1) % n]
                        return "rgba(" + Math.round(c1[0] + (c2[0] - c1[0]) * f) + "," +
                                         Math.round(c1[1] + (c2[1] - c1[1]) * f) + "," +
                                         Math.round(c1[2] + (c2[2] - c1[2]) * f) + "," + a + ")"
                    }
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        const p = win.lasso
                        if (p.length < 2) return
                        ctx.lineCap = "round"; ctx.lineJoin = "round"
                        for (let pass = 0; pass < 2; pass++) {          // 0 — м'яке сяйво, 1 — ядро
                            ctx.lineWidth = pass === 0 ? 18 : 5
                            for (let i = 1; i < p.length; i++) {
                                ctx.strokeStyle = col(((i / p.length) + win.hueShift) % 1, pass === 0 ? 0.26 : 1.0)
                                ctx.beginPath()
                                ctx.moveTo(p[i - 1].x, p[i - 1].y)
                                ctx.lineTo(p[i].x, p[i].y)
                                ctx.stroke()
                            }
                        }
                    }
                }

                Rectangle {
                    visible: win.showSel && root.mode === "region" && !win.ocrActive
                    x: win.sx; y: win.sy; width: win.sw; height: win.sh
                    color: "transparent"
                    border.color: M3.nothing ? M3.fgSurface : M3.primary
                    border.width: M3.nothing ? 1 : 2
                    radius: M3.nothing ? 2 : 4
                }

                Rectangle {
                    visible: win.showSel && root.mode === "region" && win.sw > 24 && !win.ocrActive
                    height: 28
                    width: sizeText.implicitWidth + 24
                    radius: height / 2
                    color: M3.nothing ? M3.surfaceContainerHigh : M3.secondaryContainer
                    border.width: M3.nothing ? 1 : 0
                    border.color: M3.outlineVariant
                    x: win.sx
                    y: win.sy > 40 ? win.sy - 36 : win.sy + 8
                    Text {
                        id: sizeText
                        anchors.centerIn: parent
                        text: Math.round(win.sw) + " × " + Math.round(win.sh)
                        color: M3.fgSecondaryContainer
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }
                }

                Repeater {
                    model: 4
                    Rectangle {
                        id: h
                        required property int index
                        readonly property bool isRight: index % 2 === 1
                        readonly property bool isBottom: index > 1
                        visible: win.showSel && root.mode === "region" && !win.dragging && !win.ocrActive
                        width: 16; height: 16; radius: 8
                        color: M3.nothing ? M3.red : M3.primary
                        border.color: M3.nothing ? M3.fgSurface : M3.fgPrimary
                        border.width: M3.nothing ? 1 : 2
                        x: win.sx + (isRight ? win.sw : 0) - 8
                        y: win.sy + (isBottom ? win.sh : 0) - 8

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            preventStealing: true
                            cursorShape: h.isRight === h.isBottom ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                            onPositionChanged: mouse => {
                                if (!pressed) return
                                const p = mapToItem(canvas, mouse.x, mouse.y)
                                if (h.isRight) win.x2 = Math.max(win.x1 + 16, Math.min(canvas.width, p.x))
                                else           win.x1 = Math.max(0, Math.min(win.x2 - 16, p.x))
                                if (h.isBottom) win.y2 = Math.max(win.y1 + 16, Math.min(canvas.height, p.y))
                                else            win.y1 = Math.max(0, Math.min(win.y2 - 16, p.y))
                            }
                        }
                    }
                }

                Rectangle {
                    visible: (root.mode === "screen" || !win.hasSel || root.mode === "circle") && !win.ocrActive
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 48
                    height: 44
                    width: hintText.implicitWidth + 32
                    radius: M3.nothing ? 22 : 12
                    color: M3.nothing ? M3.surfaceContainerHigh : M3.inverseSurface
                    border.width: M3.nothing ? 1 : 0
                    border.color: M3.outlineVariant
                    Text {
                        id: hintText
                        anchors.centerIn: parent
                        color: M3.nothing ? M3.fgSurface : M3.inverseOnSurface
                        font.pixelSize: M3.nothing ? 11 : 14
                        font.family: M3.nothing ? M3.monoFont : Qt.application.font.family
                        font.letterSpacing: M3.nothing ? 1.5 : 0
                        text: root.intent === "ocr"
                              ? "Select region to recognise text  ·  D/S/R OCR mode  ·  Esc cancel"
                              : root.mode === "circle"
                              ? "Circle to Search  ·  draw around anything  ·  C circle  ·  O OCR  ·  Esc cancel"
                              : root.mode === "screen"
                              ? "Entire screen  ·  Enter capture  ·  O OCR  ·  L lens  ·  Shift+R record  ·  Esc cancel"
                              : "Drag to select  ·  Enter capture  ·  O OCR  ·  L lens  ·  D/S/R OCR mode  ·  Shift+R record  ·  Esc cancel"
                    }
                }

                HoverHandler {
                    id: canvasHover
                    target: null
                }

                Column {
                    visible: win.activeOcrMode !== "" && win.ocrPhase === ""
                    z: 60
                    spacing: 4
                    x: Math.min(canvas.width - width - 8, canvasHover.point.position.x + 15)
                    y: Math.min(canvas.height - height - 8, canvasHover.point.position.y + 15)

                    Repeater {
                        model: [
                            { show: win.ocrDirect, key: "direct" },
                            { show: win.ocrSingleMode, key: "single" },
                            { show: win.ocrRawMode, key: "raw" }
                        ]

                        Rectangle {
                            required property var modelData
                            visible: modelData.show
                            width: modeLabel.implicitWidth + 16
                            height: 24
                            radius: M3.nothing ? 12 : 8
                            color: M3.nothing ? M3.surfaceContainerHigh : M3.secondaryContainer
                            border.width: M3.nothing ? 1 : 0
                            border.color: M3.outlineVariant

                            Text {
                                id: modeLabel
                                anchors.centerIn: parent
                                text: Lang.t("ui.ocr.mode." + modelData.key)
                                color: M3.nothing ? M3.fgSurface : M3.fgSecondaryContainer
                                font.pixelSize: M3.nothing ? 11 : 12
                                font.family: M3.nothing ? M3.monoFont : Qt.application.font.family
                                font.letterSpacing: M3.nothing ? 1.5 : 0
                            }
                        }
                    }
                }

                Rectangle {
                    id: bar
                    visible: !win.ocrActive && root.intent !== "ocr"
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 40
                    width: barRow.implicitWidth + 16
                    height: barRow.implicitHeight + 16
                    radius: height / 2
                    color: M3.surfaceContainerHigh
                    border.color: M3.outlineVariant
                    border.width: 1

                    scale: 0.85
                    opacity: 0
                    Component.onCompleted: { scale = 1; opacity = 1 }
                    Behavior on scale { NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.8 } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    MouseArea { anchors.fill: parent }

                    RowLayout {
                        id: barRow
                        anchors.centerIn: parent
                        spacing: 4

                        MButton {
                            label: "Region"; icon: "crop_free"
                            toggled: root.mode === "region"
                            onClicked: root.mode = "region"
                        }
                        MButton {
                            label: "Screen"; icon: "fullscreen"
                            toggled: root.mode === "screen"
                            onClicked: root.mode = "screen"
                        }
                        MButton {
                            label: "Circle"; icon: "gesture"
                            toggled: root.mode === "circle"
                            onClicked: { root.mode = "circle"; win.hasSel = false; win.lasso = [] }
                        }

                        Rectangle { width: 1; height: 24; color: M3.outlineVariant; Layout.leftMargin: 4; Layout.rightMargin: 4 }

                        MButton {
                            label: "Clipboard"; icon: "content_copy"
                            toggled: root.toClipboard
                            onClicked: root.toClipboard = !root.toClipboard
                        }
                        MButton {
                            label: "Save"; icon: "save"
                            toggled: root.toFile
                            onClicked: root.toFile = !root.toFile
                        }
                        MButton {
                            label: "Lens"; icon: "image_search"
                            enabled: root.mode === "screen" || win.hasSel
                            onClicked: win.doLens()
                        }
                        MButton {
                            label: root.delaySec === 0 ? "Timer" : root.delaySec + "s"
                            icon: "timer"
                            toggled: root.delaySec > 0
                            onClicked: root.delaySec = ({0: 3, 3: 5, 5: 10, 10: 0})[root.delaySec]
                        }
                        MButton {
                            label: Lang.t("ui.rec.audio." + root.recAudio)
                            icon: root.recAudio === "none" ? "volume_off" : (root.recAudio === "mic" ? "mic" : "volume_up")
                            toggled: root.recAudio !== "none"
                            onClicked: Settings.set("record", "audio", ({ system: "mic", mic: "none", none: "system" })[root.recAudio])
                        }

                        Rectangle { width: 1; height: 24; color: M3.outlineVariant; Layout.leftMargin: 4; Layout.rightMargin: 4 }

                        MButton {
                            icon: "close"; fallback: "✕"
                            onClicked: root.dismiss()
                        }
                        MButton {
                            variant: "primary"
                            label: "Capture"; icon: "photo_camera"
                            enabled: (root.toFile || root.toClipboard) && (root.mode === "screen" || win.hasSel)
                            onClicked: win.doCapture()
                        }
                        MButton {
                            variant: "danger"
                            label: Lang.t("ui.rec.record"); icon: "fiber_manual_record"
                            enabled: root.mode === "screen" || win.hasSel
                            onClicked: win.doRecord()
                        }
                    }
                }

                WordOverlay {
                    id: wordOverlay
                    visible: win.ocrActive
                    words: selectMode.words
                    selectedIndices: selectMode.selectedIndices
                    startIndex: selectMode.startIndex
                    endIndex: selectMode.endIndex
                    isMultiSelect: selectMode.isMultiSelect
                    regionX: selectMode.regionX
                    regionY: selectMode.regionY
                    regionW: selectMode.regionW
                    regionH: selectMode.regionH
                    monitorScale: selectMode.monitorScale
                    loading: selectMode.loading

                    onWordTapped: (index) => selectMode.selectWord(index)
                    onWordToggled: (index) => selectMode.toggleWord(index)
                    onWordRangeExtended: (index) => selectMode.extendToWord(index)
                    onCtrlReleased: selectMode.convertToRange()
                    onHandleStartDragged: (index) => selectMode.setStartIndex(index)
                    onHandleEndDragged: (index) => selectMode.setEndIndex(index)
                    onSelectAllRequested: selectMode.selectAll()
                    onWordDoubleTapped: (index) => {
                        if (selectMode.selectedIndices.indexOf(index) === -1)
                            selectMode.selectWord(index)
                        win.smartSelectedOcr()
                    }
                    onCopyRequested: win.copySelectedOcr()
                    onSmartRequested: win.smartSelectedOcr()
                    onTranslateRequested: win.translateSelectedOcr()
                    onLensRequested: win.lensSelectedOcr()
                    onCancelRequested: root.dismiss()
                    onModeToggleRequested: (mode) => win.setOcrMode(mode)
                }
            }
        }
    }
}
