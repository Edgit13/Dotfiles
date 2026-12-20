/* Edots site — apply display preferences before the first paint.
 *
 * Loaded synchronously in <head>, before the stylesheet, so a reader who chose
 * the paper theme never sees a flash of the dark one. Values come from
 * localStorage and may be overridden with ?theme=paper&size=l&lang=uk, which
 * is handy for screenshots and tests.
 */
(() => {
    "use strict";

    const KEY = "edots-prefs";
    const DEFAULTS = { theme: "punktum", size: "m", lang: "en" };

    let saved = {};
    try {
        const raw = localStorage.getItem(KEY);
        saved = raw ? JSON.parse(raw) : {};
        if (!saved || typeof saved !== "object") saved = {};
    } catch { /* storage can be blocked */ }

    let params;
    try { params = new URLSearchParams(location.search); } catch { params = new URLSearchParams(); }

    const pick = (name, allowed) => {
        const fromQuery = params.get(name);
        if (allowed.includes(fromQuery)) return fromQuery;
        if (allowed.includes(saved[name])) return saved[name];
        return DEFAULTS[name];
    };

    const theme = pick("theme", ["punktum", "linear", "paper"]);
    const size = pick("size", ["s", "m", "l"]);
    const lang = pick("lang", ["en", "uk"]);

    const root = document.documentElement;
    root.dataset.theme = theme;
    root.dataset.size = size;
    root.lang = lang;
    /* Punktum follows the system: dark by default, light when the OS asks. */
    root.style.colorScheme = theme === "paper" ? "light" : theme === "punktum" ? "light dark" : "dark";

    /* Punktum intro (field -> wave -> bounce): once per browser session, never
       with reduced motion. This class paints a cover before the first frame so
       there is no flash; app.js swaps it for the real overlay. */
    if (theme === "punktum" && !params.has("noboot")
        && !window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
        let seen = false;
        try { seen = sessionStorage.getItem("pk-boot") === "1"; sessionStorage.setItem("pk-boot", "1"); } catch { seen = true; }
        if (!seen) root.classList.add("pk-boot-pending");
    }

    /* app.js reads this once; it also owns writing the preference back. */
    window.EDOTS_PREFS = { ...DEFAULTS, ...saved, theme, size, lang };
})();
