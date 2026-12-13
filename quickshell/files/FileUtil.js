.pragma library

// Material Symbols codepoints.  Using codepoints instead of ligature names
// keeps the icons working even when a font build drops the liga feature.
var ICON = {
    folder: "\ue2c7",
    folderOpen: "\ue2c8",
    file: "\uf1c6",
    link: "\ue250",
    image: "\ue3f4",
    video: "\ue404",
    audio: "\ueb82",
    pdf: "\ue415",
    archive: "\uf1c6",
    folderZip: "\ueb2c",
    code: "\ue86f",
    text: "\ue873",
    sheet: "\ue265",
    slides: "\ue41b",
    font: "\ue167",
    executable: "\ue5c3",
    home: "\ue9b2",
    desktop: "\ue31e",
    documents: "\ue873",
    downloads: "\uf090",
    music: "\ue405",
    pictures: "\ue413",
    videos: "\ue04a",
    trash: "\ue872",
    root: "\ue31e",
    drive: "\uf80e",
    places: "\ue2c7",
    back: "\ue5c4",
    forward: "\ue5c8",
    up: "\ue5d8",
    refresh: "\ue5d5",
    search: "\ue8b6",
    grid: "\ue9b0",
    list: "\ue8ef",
    hidden: "\ue8f4",
    hiddenOff: "\ue8f5",
    sort: "\ue164",
    more: "\ue5d4",
    chevron: "\ue5cc",
    close: "\ue5cd",
    check: "\ue5ca",
    open: "\ue89e",
    info: "\ue88e",
    folderNew: "\ue2cc"
}

function iconForKind(kind, isDir, isLink) {
    if (isDir) return ICON.folder
    if (isLink) return ICON.link
    switch (kind) {
    case "image": return ICON.image
    case "video": return ICON.video
    case "audio": return ICON.audio
    case "pdf": return ICON.pdf
    case "archive": return ICON.folderZip
    case "code": return ICON.code
    case "text": return ICON.text
    case "sheet": return ICON.sheet
    case "slides": return ICON.slides
    case "font": return ICON.font
    case "executable": return ICON.executable
    default: return ICON.file
    }
}

function iconForPlace(key) {
    switch (key) {
    case "home": return ICON.home
    case "desktop": return ICON.desktop
    case "documents": return ICON.documents
    case "downloads": return ICON.downloads
    case "music": return ICON.music
    case "pictures": return ICON.pictures
    case "videos": return ICON.videos
    case "trash": return ICON.trash
    case "root": return ICON.root
    case "drive": return ICON.drive
    default: return ICON.places
    }
}

function kindLabel(entry) {
    if (!entry) return ""
    if (entry.broken) return "broken link"
    if (entry.isDir) return "folder"
    switch (entry.kind) {
    case "image": return "image"
    case "video": return "video"
    case "audio": return "audio"
    case "pdf": return "pdf"
    case "archive": return "archive"
    case "code": return "source"
    case "text": return "text"
    case "sheet": return "sheet"
    case "slides": return "slides"
    case "font": return "font"
    case "executable": return "program"
    case "link": return "link"
    default: return entry.ext ? entry.ext.toUpperCase() + " file" : "file"
    }
}

function formatSize(bytes) {
    var n = Number(bytes)
    if (!isFinite(n) || n < 0) return ""
    if (n === 0) return "0 B"
    var units = ["B", "KB", "MB", "GB", "TB", "PB"]
    var i = 0
    while (n >= 1024 && i < units.length - 1) {
        n /= 1024
        i++
    }
    var digits = i === 0 ? 0 : (n >= 100 ? 0 : (n >= 10 ? 1 : 2))
    return n.toFixed(digits) + " " + units[i]
}

function formatDate(ms) {
    var n = Number(ms)
    if (!isFinite(n) || n <= 0) return ""
    var d = new Date(n)
    var now = new Date()
    var two = function (v) { return (v < 10 ? "0" : "") + v }
    if (d.getFullYear() === now.getFullYear()
            && d.getMonth() === now.getMonth()
            && d.getDate() === now.getDate())
        return two(d.getHours()) + ":" + two(d.getMinutes())
    var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
                  "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    if (d.getFullYear() === now.getFullYear())
        return two(d.getDate()) + " " + months[d.getMonth()]
    return d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate())
}

function baseName(path) {
    var value = String(path || "").replace(/\/+$/, "")
    if (value === "") return "/"
    var cut = value.lastIndexOf("/")
    return cut >= 0 ? value.slice(cut + 1) : value
}

function parentOf(path) {
    var value = String(path || "").replace(/\/+$/, "")
    if (value === "" || value === "/") return "/"
    var cut = value.lastIndexOf("/")
    return cut <= 0 ? "/" : value.slice(0, cut)
}

function samePath(a, b) {
    var clean = function (p) { return String(p || "").replace(/\/+$/, "") }
    return clean(a) === clean(b)
}
