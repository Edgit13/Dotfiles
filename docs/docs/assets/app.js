/* Edots site — sidebar, settings, language, motion and the palette lab.
   Progressive enhancement: the page is complete without JavaScript. */

(() => {
    "use strict";

    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const fine = window.matchMedia("(hover: hover) and (pointer: fine)").matches;

    /* ── scroll progress + sticky bar ────────────────────────── */
    const bar = document.createElement("div");
    bar.className = "scroll-progress";
    document.body.prepend(bar);

    let ticking = false;
    const onScroll = () => {
        if (ticking) return;
        ticking = true;
        requestAnimationFrame(() => {
            const max = document.documentElement.scrollHeight - window.innerHeight;
            const p = max > 0 ? Math.min(window.scrollY / max, 1) : 0;
            bar.style.transform = `scaleX(${p})`;
            document.querySelector(".topbar")?.classList.toggle("scrolled", window.scrollY > 8);
            ticking = false;
        });
    };
    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll();

    /* ── mobile navigation ───────────────────────────────────── */
    const nav = document.querySelector(".nav");
    const navToggle = document.querySelector(".nav-toggle");
    if (nav && navToggle) {
        navToggle.addEventListener("click", () => {
            const open = nav.classList.toggle("open");
            navToggle.setAttribute("aria-expanded", String(open));
            navToggle.textContent = open ? "×" : "≡";
        });
        nav.addEventListener("click", (event) => {
            if (event.target.closest("a")) {
                nav.classList.remove("open");
                navToggle.setAttribute("aria-expanded", "false");
                navToggle.textContent = "≡";
            }
        });
    }

    /* ── site sidebar, settings and language ──────────────────── */
    const PREF_KEY = "edots-prefs";
    const root = document.documentElement;
    const siteRoot = (() => {
        const tag = [...document.scripts].find((s) => /(?:^|\/)assets\/app\.js(?:\?|$)/.test(s.src));
        return tag ? new URL("../", tag.src) : new URL("./", location.href);
    })();
    const siteURL = (path) => new URL(path, siteRoot).href;

    const STRINGS = {
        en: {
            "side.explore": "Explore",
            "side.docs": "Docs",
            "side.elsewhere": "Elsewhere",
            "side.products": "Products",
            "side.apps": "Apps",
            "side.design": "Design",
            "side.palette": "Palette",
            "side.install": "Install",
            "side.themes": "Themes",
            "side.keybinds": "Keybinds",
            "side.plugins": "Plugins",
            "side.settings": "Settings",
            "side.github": "GitHub",
            "side.installer": "Installer source",
            "side.files": "Files source",
            "side.player": "Player source",
            "side.picker": "Picker source",
            "settings.title": "Site settings",
            "settings.sub": "Saved in this browser — no account, no cookies.",
            "settings.theme": "Theme",
            "settings.theme.hint": "Punktum follows your system light or dark setting. Paper is warmer in daylight.",
            "settings.size": "Text size",
            "settings.size.hint": "Scales the whole page, not just the copy.",
            "settings.language": "Language",
            "settings.language.hint": "Menus and the home page; the long docs stay in English.",
            "settings.holiday": "New Year trim",
            "settings.holiday.hint": "Gentle snow, a thin garland and a warmer wordmark, December 1 – January 7.",
            "settings.reset": "Reset",
            "settings.done": "Done",
            "settings.theme.punktum": "Punktum",
            "settings.theme.linear": "Linear",
            "settings.theme.paper": "Paper",
            "settings.size.s": "Small",
            "settings.size.m": "Default",
            "settings.size.l": "Large",
            "settings.lang.en": "English",
            "settings.lang.uk": "Українська",
            "hero.eyebrow": "<span class=\"dot\"></span> Nook · MangoWM + Quickshell",
            "hero.title": "A desktop that looks like a <span class=\"grad\">system</span>.",
            "hero.lede": "One Quickshell process, three design languages and a palette distilled from your wallpaper. <strong>Edots</strong> replaces the usual waybar + mako + fuzzel + swaylock stack with a single, coherent shell.",
            "hero.install": "Install Edots <span class=\"arrow\">→</span>",
            "hero.products": "Browse products",
            "hero.source": "Source ↗",
            "stat.designs": "design languages",
            "stat.products": "products",
            "stat.apps": "native apps",
            "stat.licence": "code licence",
            "products.kicker": "Products",
            "products.title": "Four products,<br>one ecosystem.",
            "products.sub": "Edots is not one folder. The desktop, the wallpapers, the small tools and the plugin SDK install, update and verify independently — with <code>edots pkg</code>.",
            "apps.kicker": "Apps",
            "apps.title": "Native companions,<br>same palette.",
            "apps.sub": "Three standalone Rust + egui apps and the shell's own picker — all reading the same <code>theme.json</code> and colour files, so the desktop and its tools stay one system.",
            "apps.open": "Open the apps <span class=\"arrow\">→</span>",
            "design.kicker": "Design",
            "design.title": "Three languages,<br>one set of widgets.",
            "design.sub": "Switch in Settings or with <code>edots theme toggleDesign</code>. The widgets, keybinds and colour pipeline stay identical; shapes, type and accents change.",
            "palette.kicker": "Palette",
            "palette.title": "A colour scheme,<br>not a colour.",
            "palette.sub": "The native engine samples the wallpaper, builds a full semantic scheme and labels every hue with an association. Pick a mood — the swatches are real engine output.",
            "palette.more": "How it works <span class=\"arrow\">→</span>",
            "surfaces.kicker": "Surfaces",
            "surfaces.title": "One shell,<br>no stitching.",
            "surfaces.sub": "Everything is one Quickshell process. Surfaces grow out of the bar in morph mode or open as floating cards in window mode.",
            "inside.title": "What is inside",
            "inside.sub": "The parts you would otherwise assemble from five different projects.",
            "install.kicker": "Install",
            "install.title": "From clone to a<br>working session.",
            "install.sub": "The installer checks the machine first, links the configs, builds the product state and prints a health report. Nothing is installed silently; <code>--dry-run</code> is always available.",
            "install.guide": "Full install guide <span class=\"arrow\">→</span>",
            "install.keybinds": "Keybinds",
            "start.title": "Start here",
            "page.overview": "Overview",
            "season.winter": "❄ Winter edition",
            "season.christmas": "✦ Merry Christmas"
        },
        uk: {
            "side.explore": "Огляд",
            "side.docs": "Документація",
            "side.elsewhere": "Інше",
            "side.products": "Продукти",
            "side.apps": "Застосунки",
            "side.design": "Дизайн",
            "side.palette": "Палітра",
            "side.install": "Встановлення",
            "side.themes": "Теми",
            "side.keybinds": "Клавіші",
            "side.plugins": "Плагіни",
            "side.settings": "Налаштування",
            "side.github": "GitHub",
            "side.installer": "Джерело інсталятора",
            "side.files": "Джерело Files",
            "side.player": "Джерело плеєра",
            "side.picker": "Джерело Picker",
            "settings.title": "Налаштування сайту",
            "settings.sub": "Зберігається у цьому браузері — без акаунта й cookie.",
            "settings.theme": "Тема",
            "settings.theme.hint": "Punktum стежить за світлою чи темною темою системи. Paper тепліша вдень.",
            "settings.size": "Розмір тексту",
            "settings.size.hint": "Масштабує всю сторінку, а не лише текст.",
            "settings.language": "Мова",
            "settings.language.hint": "Меню та головна; довгі доки лишаються англійською.",
            "settings.holiday": "Новорічне оздоблення",
            "settings.holiday.hint": "Легкий сніг, тонка гірлянда й тепліший логотип, 1 грудня – 7 січня.",
            "settings.reset": "Скинути",
            "settings.done": "Готово",
            "settings.theme.punktum": "Punktum",
            "settings.theme.linear": "Linear",
            "settings.theme.paper": "Paper",
            "settings.size.s": "Малий",
            "settings.size.m": "Звичайний",
            "settings.size.l": "Великий",
            "settings.lang.en": "English",
            "settings.lang.uk": "Українська",
            "hero.eyebrow": "<span class=\"dot\"></span> Nook · MangoWM + Quickshell",
            "hero.title": "Десктоп,<br>що виглядає<br>як <span class=\"grad\">система</span>.",
            "hero.lede": "Один процес Quickshell, три мови дизайну і палітра, народжена зі шпалер. <strong>Edots</strong> замінює звичний стек waybar + mako + fuzzel + swaylock однією цілісною оболонкою.",
            "hero.install": "Встановити Edots <span class=\"arrow\">→</span>",
            "hero.products": "Оглянути продукти",
            "hero.source": "Джерело ↗",
            "stat.designs": "мови дизайну",
            "stat.products": "продукти",
            "stat.apps": "застосунки",
            "stat.licence": "ліцензія коду",
            "products.kicker": "Продукти",
            "products.title": "Чотири продукти,<br>одна екосистема.",
            "products.sub": "Edots — це не одна тека. Десктоп, шпалери, дрібні інструменти й SDK плагінів встановлюються, оновлюються та перевіряються незалежно — через <code>edots pkg</code>.",
            "apps.kicker": "Застосунки",
            "apps.title": "Нативні супутники,<br>та сама палітра.",
            "apps.sub": "Три самостійні застосунки на Rust + egui і власний вибір файлів та екранів оболонки — усі читають той самий <code>theme.json</code> і файли кольорів, тож десктоп та його інструменти лишаються однією системою.",
            "apps.open": "Відкрити застосунки <span class=\"arrow\">→</span>",
            "design.kicker": "Дизайн",
            "design.title": "Три мови,<br>один набір віджетів.",
            "design.sub": "Перемикайте в Налаштуваннях або командою <code>edots theme toggleDesign</code>. Віджети, клавіші й конвеєр кольорів не змінюються; змінюються форми, шрифт і акценти.",
            "palette.kicker": "Палітра",
            "palette.title": "Колірна схема,<br>а не колір.",
            "palette.sub": "Нативний рушій семплує шпалери, будує повну семантичну схему й підписує кожен відтінок асоціацією. Оберіть настрій — зразки є реальним результатом рушія.",
            "palette.more": "Як це працює <span class=\"arrow\">→</span>",
            "surfaces.kicker": "Поверхні",
            "surfaces.title": "Одна оболонка,<br>без зшивання.",
            "surfaces.sub": "Усе — один процес Quickshell. Поверхні виростають із бару в morph-режимі або відкриваються плаваючими картками у віконному режимі.",
            "inside.title": "Що всередині",
            "inside.sub": "Частини, які інакше довелося б збирати з п'яти різних проєктів.",
            "install.kicker": "Встановлення",
            "install.title": "Від клону до<br>робочої сесії.",
            "install.sub": "Інсталятор спершу перевіряє машину, лінкує конфіги, збирає стан продуктів і друкує звіт здоров'я. Нічого не ставиться мовчки; <code>--dry-run</code> доступний завжди.",
            "install.guide": "Повний гайд <span class=\"arrow\">→</span>",
            "install.keybinds": "Клавіші",
            "start.title": "Почніть тут",
            "page.overview": "Огляд",
            "season.winter": "❄ Зимове видання",
            "season.christmas": "✦ Веселого Різдва"
        }
    };

    /* Short labels shared by the top bar and footer on every page. The English
       text in the HTML is the key, so no markup changes are needed. */
    const CHROME_UK = {
        "Products": "Продукти",
        "Apps": "Застосунки",
        "Design": "Дизайн",
        "Palette": "Палітра",
        "Install": "Встановлення",
        "Themes": "Теми",
        "Keybinds": "Клавіші",
        "Plugins": "Плагіни",
        "Docs": "Документація",
        "Elsewhere": "Інше",
        "Open →": "Відкрити →",
        "Open the apps": "Відкрити застосунки",
        "How it works": "Як це працює",
        "Full install guide": "Повний гайд",
        "drag · scroll": "тягни · прокручуй",
        "Installer source": "Джерело інсталятора",
        "Files source": "Джерело Files",
        "Player source": "Джерело плеєра",
        "Picker source": "Джерело Picker",
        "Wallpapers": "Шпалери",
        "Packages · MIT": "Пакунки · MIT",
        "File manager · MIT": "Файловий менеджер · MIT",
        "Music player · MIT": "Музичний плеєр · MIT",
        "Picker · MIT": "Вибір · MIT",
        "A Wayland desktop by Nook. One Quickshell process, three design languages, and a palette that starts with your wallpaper.":
            "Wayland-десктоп від Nook. Один процес Quickshell, три мови дизайну й палітра, що починається зі шпалер.",
        "© 2026 Nook · MIT code · CC BY 4.0 wallpapers": "© 2026 Nook · код MIT · шпалери CC BY 4.0",
        "Built with MangoWM + Quickshell": "Зроблено на MangoWM + Quickshell",
        "Previous product": "Попередній продукт",
        "Next product": "Наступний продукт",
        "Copy code": "Копіювати код"
    };

    const chromeNodes = [];
    const collectChrome = () => {
        const selector = ".nav a, .foot-col h4, .foot-col a, .foot-brand p, " +
            ".foot-bottom span, .stat span, .app-tag, .go, .rail-hint:not([data-rail-count])";
        for (const el of document.querySelectorAll(selector)) {
            if (el.hasAttribute("data-i18n") || el.children.length) continue;
            if (!el.dataset.i18nEn) el.dataset.i18nEn = el.textContent.replace(/\s+/g, " ").trim();
            chromeNodes.push(el);
        }
    };
    collectChrome();

    const applyLanguage = (lang) => {
        const table = STRINGS[lang] || STRINGS.en;
        const fallback = STRINGS.en;
        root.lang = lang;

        for (const el of document.querySelectorAll("[data-i18n]")) {
            const key = el.dataset.i18n;
            const value = table[key] ?? fallback[key];
            if (value === undefined) continue;
            if ("i18nHtml" in el.dataset) el.innerHTML = value;
            else el.textContent = value;
        }
        for (const el of chromeNodes) {
            const source = el.dataset.i18nEn;
            el.textContent = lang === "uk" ? (CHROME_UK[source] || source) : source;
        }

        const close = lang === "uk" ? "Закрити" : "Close";
        for (const el of document.querySelectorAll(".settings-close, .side-close")) {
            el.setAttribute("aria-label", close);
        }
        sideToggle?.setAttribute("aria-label", lang === "uk" ? "Меню" : "Menu");
    };

    const savePrefs = (patch = {}) => {
        const state = {
            theme: root.dataset.theme || "punktum",
            size: root.dataset.size || "m",
            lang: root.lang === "uk" ? "uk" : "en",
            ...patch
        };
        try { localStorage.setItem(PREF_KEY, JSON.stringify(state)); } catch { /* ignore */ }
        window.EDOTS_PREFS = state;
    };

    const setThemeColor = () => {
        const meta = document.querySelector('meta[name="theme-color"]');
        if (!meta) return;
        const theme = root.dataset.theme;
        const light = theme === "punktum" && window.matchMedia("(prefers-color-scheme: light)").matches;
        meta.content = theme === "paper" ? "#f3e8cd" : theme === "punktum" ? (light ? "#e3e3e6" : "#0d0d0f") : "#07080a";
    };

    /* ── settings drawer ──────────────────────────────────────── */
    const drawer = document.createElement("dialog");
    drawer.className = "settings-panel";
    drawer.id = "site-settings";
    drawer.setAttribute("aria-labelledby", "settings-title");
    drawer.innerHTML = `
        <div class="settings-head">
            <div>
                <span class="kicker" id="settings-title" data-i18n="settings.title">Site settings</span>
                <p class="settings-sub" data-i18n="settings.sub">Saved in this browser — no account, no cookies.</p>
            </div>
            <button class="settings-close" type="button" aria-label="Close">×</button>
        </div>
        <div class="settings-body">
            <section class="pref-block">
                <h3 data-i18n="settings.theme">Theme</h3>
                <p class="pref-hint" data-i18n="settings.theme.hint">Punktum follows your system light or dark setting. Paper is warmer in daylight.</p>
                <div class="pref-row pref-row-three" role="group">
                    <button class="pref-opt" type="button" data-pref="theme" data-value="punktum">
                        <span class="pref-swatch sw-punktum" aria-hidden="true"></span>
                        <span data-i18n="settings.theme.punktum">Punktum</span>
                    </button>
                    <button class="pref-opt" type="button" data-pref="theme" data-value="linear">
                        <span class="pref-swatch sw-linear" aria-hidden="true"></span>
                        <span data-i18n="settings.theme.linear">Linear</span>
                    </button>
                    <button class="pref-opt" type="button" data-pref="theme" data-value="paper">
                        <span class="pref-swatch sw-paper" aria-hidden="true"></span>
                        <span data-i18n="settings.theme.paper">Paper</span>
                    </button>
                </div>
            </section>
            <section class="pref-block">
                <h3 data-i18n="settings.size">Text size</h3>
                <p class="pref-hint" data-i18n="settings.size.hint">Scales the whole page, not just the copy.</p>
                <div class="pref-row pref-row-three" role="group">
                    <button class="pref-opt pref-size" type="button" data-pref="size" data-value="s">
                        <b>Aa</b><span data-i18n="settings.size.s">Small</span>
                    </button>
                    <button class="pref-opt pref-size" type="button" data-pref="size" data-value="m">
                        <b>Aa</b><span data-i18n="settings.size.m">Default</span>
                    </button>
                    <button class="pref-opt pref-size" type="button" data-pref="size" data-value="l">
                        <b>Aa</b><span data-i18n="settings.size.l">Large</span>
                    </button>
                </div>
            </section>
            <section class="pref-block">
                <h3 data-i18n="settings.language">Language</h3>
                <p class="pref-hint" data-i18n="settings.language.hint">Menus and the home page; the long docs stay in English.</p>
                <div class="pref-row" role="group">
                    <button class="pref-opt" type="button" data-pref="lang" data-value="en">
                        <span data-i18n="settings.lang.en">English</span>
                    </button>
                    <button class="pref-opt" type="button" data-pref="lang" data-value="uk">
                        <span data-i18n="settings.lang.uk">Українська</span>
                    </button>
                </div>
            </section>
            <section class="pref-block pref-holiday" data-holiday-slot></section>
        </div>
        <div class="settings-foot">
            <button class="btn btn-ghost settings-reset" type="button" data-settings-reset data-i18n="settings.reset">Reset</button>
            <button class="btn btn-primary settings-done" type="button" data-settings-done data-i18n="settings.done">Done</button>
        </div>
    `;
    document.body.append(drawer);

    const syncControls = () => {
        const state = {
            theme: root.dataset.theme || "punktum",
            size: root.dataset.size || "m",
            lang: root.lang === "uk" ? "uk" : "en"
        };
        for (const button of drawer.querySelectorAll("[data-pref]")) {
            const on = state[button.dataset.pref] === button.dataset.value;
            button.classList.toggle("on", on);
            button.setAttribute("aria-pressed", String(on));
        }
    };

    const setPref = (name, value) => {
        if (name === "lang") {
            applyLanguage(value);
        } else {
            root.dataset[name] = value;
        }
        setThemeColor();
        savePrefs();
        syncControls();
    };

    drawer.addEventListener("click", (event) => {
        const option = event.target.closest("[data-pref]");
        if (option) {
            setPref(option.dataset.pref, option.dataset.value);
            return;
        }
        if (event.target.closest("[data-settings-reset]")) {
            root.dataset.theme = "punktum";
            root.dataset.size = "m";
            applyLanguage("en");
            setThemeColor();
            savePrefs();
            syncControls();
            return;
        }
        if (event.target.closest("[data-settings-done]") || event.target.closest(".settings-close")) {
            drawer.close();
            return;
        }
        if (event.target === drawer) drawer.close();
    });
    drawer.addEventListener("close", () => document.querySelector(".side-settings")?.focus());

    /* ── sidebar ──────────────────────────────────────────────── */
    const NAV_GROUPS = [
        {
            label: "Explore",
            links: [
                ["products", "Products", "index.html#products"],
                ["apps", "Apps", "index.html#apps"],
                ["design", "Design", "index.html#design"],
                ["palette", "Palette", "index.html#palette"]
            ]
        },
        {
            label: "Docs",
            links: [
                ["install", "Install", "install.html"],
                ["themes", "Themes", "themes.html"],
                ["keybinds", "Keybinds", "keybinds.html"],
                ["plugins", "Plugins", "plugins.html"]
            ]
        },
        {
            label: "Elsewhere",
            links: [
                ["github", "GitHub", "https://github.com/Edgit13/Dotfiles", true],
                ["installer", "Installer source", "https://github.com/Edgit13/edots-installer", true],
                ["files", "Files source", "https://github.com/Edgit13/edots-fm", true],
                ["player", "Player source", "https://github.com/Edgit13/edots-player", true],
                ["picker", "Picker source", "https://github.com/Edgit13/Dotfiles/tree/master/quickshell/bar/portal", true]
            ]
        }
    ];

    const herePath = (() => {
        const path = location.pathname.replace(/\/index\.html$/, "/");
        return path || "/";
    })();

    const sidebar = document.createElement("aside");
    sidebar.className = "sidebar";
    sidebar.id = "site-sidebar";
    sidebar.setAttribute("aria-label", "Site");
    sidebar.innerHTML = `
        <div class="side-brand">
            <a class="brand" href="${siteURL("index.html")}">
                <img src="${siteURL("assets/img/logo.svg")}" alt="">
                <span>Edots<span class="brand-dot">.</span></span>
            </a>
            <button class="side-close" type="button" aria-label="Close">×</button>
        </div>
        <nav class="side-nav"></nav>
        <div class="side-foot">
            <button class="side-settings" type="button" aria-haspopup="dialog">
                <span class="gear" aria-hidden="true">⚙</span>
                <span data-i18n="side.settings">Settings</span>
            </button>
            <span class="side-note">MIT · <a href="https://github.com/Edgit13/Dotfiles">GitHub ↗</a></span>
            <span class="side-note side-season" hidden></span>
        </div>
    `;
    const sideNav = sidebar.querySelector(".side-nav");
    for (const group of NAV_GROUPS) {
        const block = document.createElement("div");
        block.className = "side-group";
        const label = document.createElement("span");
        label.className = "side-label";
        label.dataset.i18n = `side.${group.label.toLowerCase()}`;
        label.textContent = group.label;
        block.append(label);
        for (const [key, text, path, external] of group.links) {
            const link = document.createElement("a");
            link.href = external ? path : siteURL(path);
            link.dataset.i18n = `side.${key}`;
            link.textContent = text;
            if (external) {
                link.target = "_blank";
                link.rel = "noopener";
            } else {
                const target = new URL(link.href);
                if (!target.hash && target.pathname.replace(/\/index\.html$/, "/") === herePath) {
                    link.setAttribute("aria-current", "page");
                }
            }
            block.append(link);
        }
        sideNav.append(block);
    }
    document.body.append(sidebar);

    const scrim = document.createElement("div");
    scrim.className = "side-scrim";
    scrim.setAttribute("aria-hidden", "true");
    document.body.append(scrim);

    const topWrap = document.querySelector(".topbar .wrap");
    let sideToggle = null;
    if (topWrap && !topWrap.querySelector(".side-toggle")) {
        sideToggle = document.createElement("button");
        sideToggle.className = "side-toggle";
        sideToggle.type = "button";
        sideToggle.setAttribute("aria-controls", "site-sidebar");
        sideToggle.setAttribute("aria-expanded", "false");
        sideToggle.setAttribute("aria-label", "Menu");
        sideToggle.innerHTML = "<span></span><span></span>";
        topWrap.append(sideToggle);

        const pageLabel = document.createElement("span");
        pageLabel.className = "topbar-page";
        const home = /(?:^|\/)index\.html$/.test(location.pathname) || /\/$/.test(location.pathname);
        pageLabel.textContent = home ? "Overview" : (document.title.split("—")[0] || "").trim();
        if (home) pageLabel.dataset.i18n = "page.overview";
        topWrap.insertBefore(pageLabel, sideToggle);
    }

    const narrow = window.matchMedia("(max-width: 1079px)");
    const syncSidebarAvailability = () => {
        sidebar.inert = narrow.matches && !document.body.classList.contains("side-open");
    };
    narrow.addEventListener("change", syncSidebarAvailability);
    syncSidebarAvailability();

    const setSidebar = (open) => {
        document.body.classList.toggle("side-open", open);
        sideToggle?.setAttribute("aria-expanded", String(open));
        syncSidebarAvailability();
        if (open) sidebar.querySelector("a")?.focus({ preventScroll: true });
    };

    sideToggle?.addEventListener("click", () => {
        setSidebar(!document.body.classList.contains("side-open"));
    });
    sidebar.querySelector(".side-close")?.addEventListener("click", () => {
        setSidebar(false);
        sideToggle?.focus({ preventScroll: true });
    });
    scrim.addEventListener("click", () => setSidebar(false));
    sidebar.querySelector(".side-settings")?.addEventListener("click", () => {
        setSidebar(false);
        if (!drawer.open) drawer.showModal();
        syncControls();
    });
    document.addEventListener("keydown", (event) => {
        if (event.key === "Escape" && document.body.classList.contains("side-open")) {
            setSidebar(false);
            sideToggle?.focus({ preventScroll: true });
        }
    });

    /* Testing and deep links: ?settings opens the drawer, ?menu opens the
       sidebar on a narrow screen. Neither writes a preference. */
    const viewParams = new URLSearchParams(location.search);
    if (viewParams.has("settings") && !drawer.open) {
        drawer.showModal();
        syncControls();
    }
    if (viewParams.has("menu")) setSidebar(true);

    applyLanguage(root.lang === "uk" ? "uk" : "en");
    setThemeColor();
    syncControls();
    root.classList.add("has-js");

    /* ── reveal on scroll ────────────────────────────────────── */
    if (!reduce && "IntersectionObserver" in window) {
        const observer = new IntersectionObserver((entries) => {
            for (const entry of entries) {
                if (!entry.isIntersecting) continue;
                entry.target.classList.add("in");
                observer.unobserve(entry.target);
            }
        }, { rootMargin: "0px 0px -8% 0px", threshold: 0.05 });

        const selector = [
            ".section-head",
            "figure",
            "table",
            ".compare",
            ".note",
            ".lab",
            ".license-box",
            ".prose > *",
            ".grid > .card",
            ".feature-list"
        ].join(",");

        for (const section of document.querySelectorAll("section")) {
            section.querySelectorAll(selector).forEach((el, i) => {
                el.classList.add("reveal");
                el.style.setProperty("--d", `${Math.min(i, 8) * 55}ms`);
                observer.observe(el);
            });
        }
    }

    /* ── copy buttons on code blocks ─────────────────────────── */
    for (const pre of document.querySelectorAll("pre")) {
        const btn = document.createElement("button");
        btn.type = "button";
        btn.className = "copy";
        btn.textContent = "copy";
        btn.setAttribute("aria-label", "Copy code");
        btn.addEventListener("click", async () => {
            const code = pre.querySelector("code");
            const text = (code ?? pre).innerText.trim();
            try {
                await navigator.clipboard.writeText(text);
                btn.classList.add("ok");
                btn.textContent = "copied";
            } catch {
                btn.textContent = "select it";
            }
            window.setTimeout(() => {
                btn.classList.remove("ok");
                btn.textContent = "copy";
            }, 1600);
        });
        pre.appendChild(btn);
    }

    /* ── ticker pauses off screen ────────────────────────────── */
    const ticker = document.querySelector(".ticker-track");
    if (ticker && "IntersectionObserver" in window) {
        new IntersectionObserver(([entry]) => {
            ticker.style.animationPlayState = entry.isIntersecting ? "running" : "paused";
        }).observe(ticker);
    }

    /* ── product rail ────────────────────────────────────────── */
    for (const shell of document.querySelectorAll("[data-rail]")) {
        const rail = shell.querySelector(".rail");
        const track = rail?.querySelector(".rail-track");
        const prev = shell.querySelector("[data-rail-prev]");
        const next = shell.querySelector("[data-rail-next]");
        const progress = shell.querySelector("[data-rail-progress] i");
        const counter = shell.querySelector("[data-rail-count]");
        if (!rail || !track) continue;

        const cards = [...track.children];
        const step = () => {
            const gap = parseFloat(getComputedStyle(track).gap) || 0;
            return (cards[0]?.getBoundingClientRect().width || 320) + gap;
        };
        const maxScroll = () => Math.max(rail.scrollWidth - rail.clientWidth, 0);
        const page = () => (maxScroll() > 0 ? rail.scrollLeft / maxScroll() : 0);

        const sync = () => {
            const p = page();
            const visible = rail.clientWidth / Math.max(rail.scrollWidth, 1);
            if (progress) {
                progress.style.width = `${Math.max(visible * 100, 8)}%`;
                progress.style.transform = `translateX(${p * (100 / Math.max(visible, 0.08) - 100)}%)`;
            }
            if (counter) {
                const index = Math.min(cards.length, Math.round(rail.scrollLeft / step()) + 1);
                counter.textContent = `${String(index).padStart(2, "0")} / ${String(cards.length).padStart(2, "0")}`;
            }
            if (prev) prev.disabled = rail.scrollLeft <= 2;
            if (next) next.disabled = rail.scrollLeft >= maxScroll() - 2;
        };

        prev?.addEventListener("click", () => rail.scrollBy({ left: -step(), behavior: reduce ? "auto" : "smooth" }));
        next?.addEventListener("click", () => rail.scrollBy({ left: step(), behavior: reduce ? "auto" : "smooth" }));

        rail.addEventListener("scroll", sync, { passive: true });
        window.addEventListener("resize", sync, { passive: true });
        sync();

        /* Mouse drag; touch and trackpads keep native scrolling. */
        if (fine && !reduce) {
            let down = false, startX = 0, startLeft = 0, moved = 0;
            rail.addEventListener("pointerdown", (event) => {
                if (event.pointerType !== "mouse" || event.button !== 0) return;
                down = true;
                moved = 0;
                startX = event.clientX;
                startLeft = rail.scrollLeft;
                rail.classList.add("dragging");
            });
            rail.addEventListener("pointermove", (event) => {
                if (!down) return;
                const dx = event.clientX - startX;
                moved = Math.max(moved, Math.abs(dx));
                if (moved > 5) {
                    rail.scrollLeft = startLeft - dx;
                    event.preventDefault();
                }
            });
            const end = () => {
                if (!down) return;
                down = false;
                rail.classList.remove("dragging");
                sync();
            };
            rail.addEventListener("pointerup", end);
            rail.addEventListener("pointercancel", end);
            rail.addEventListener("pointerleave", end);
            rail.addEventListener("click", (event) => {
                if (moved > 5) {
                    event.preventDefault();
                    event.stopPropagation();
                    moved = 0;
                }
            }, true);
        }
    }

    /* ── palette lab ─────────────────────────────────────────── */
    const data = window.EDOTS_PALETTES;
    const lab = document.querySelector("[data-lab]");
    if (data && lab) {
        const wallList = lab.querySelector("[data-wall-list]");
        const variantList = lab.querySelector("[data-variant-list]");
        const title = lab.querySelector("[data-lab-title]");
        const mood = lab.querySelector("[data-lab-mood]");
        const seed = lab.querySelector("[data-lab-seed]");
        const swatches = lab.querySelector("[data-swatches]");
        const chips = lab.querySelector("[data-chips]");
        const assoc = lab.querySelector("[data-assoc]");

        let currentWall = data.walls[0];
        let currentVariant = data.default;
        let picked = false; /* Punktum recolours only after an explicit choice */

        const el = (tag, className, text) => {
            const node = document.createElement(tag);
            if (className) node.className = className;
            if (text !== undefined) node.textContent = text;
            return node;
        };

        for (const wall of data.walls) {
            const tile = el("button", "wall-tile");
            tile.type = "button";
            tile.dataset.wall = wall.id;
            tile.style.setProperty("--tile-accent", wall.palettes[data.default].roles.primary);
            tile.style.setProperty("--tile-bg",
                `linear-gradient(135deg, ${wall.seed}, ${wall.palettes[data.default].roles.primary})`);
            const thumb = el("span", "wall-thumb");
            thumb.setAttribute("aria-hidden", "true");
            const copy = el("span");
            copy.append(el("b", null, wall.name), el("span", null, wall.note));
            tile.append(thumb, copy);
            tile.addEventListener("click", () => {
                currentWall = wall;
                picked = true;
                render();
            });
            wallList.append(tile);
        }

        for (const variant of data.variants) {
            const btn = el("button", "pill variant-btn", variant);
            btn.type = "button";
            btn.dataset.variant = variant;
            btn.addEventListener("click", () => {
                currentVariant = variant;
                picked = true;
                render();
            });
            variantList.append(btn);
        }

        function render() {
            const palette = currentWall.palettes[currentVariant];
            const roles = palette.roles;

            for (const tile of wallList.children) {
                const active = tile.dataset.wall === currentWall.id;
                tile.classList.toggle("active", active);
                tile.setAttribute("aria-pressed", String(active));
            }
            for (const btn of variantList.children) {
                const active = btn.dataset.variant === currentVariant;
                btn.classList.toggle("active", active);
                btn.setAttribute("aria-pressed", String(active));
            }

            title.textContent = currentWall.name;
            mood.textContent = palette.mood;
            seed.textContent = `${currentWall.seed} · ${currentVariant}`;
            lab.style.setProperty("--lab-accent", roles.primary);
            lab.style.setProperty("--lab-surface", roles.surface);
            if (picked) {
                /* Punktum reads these three: dark accent, light accent, second accent. */
                root.style.setProperty("--pk-a", roles.primary);
                root.style.setProperty("--pk-a-light", `color-mix(in srgb, ${currentWall.seed} 68%, #000)`);
                root.style.setProperty("--pk-a2", roles.tertiary);
            }

            swatches.replaceChildren();
            for (const swatch of palette.swatches) {
                const node = el("div", "swatch");
                node.style.setProperty("--swatch", swatch.hex);
                node.style.setProperty("--swatch-ink", palette.roles[`on${swatch.role[0].toUpperCase()}${swatch.role.slice(1)}`]
                    || (swatch.role === "warning" || swatch.role === "success" || swatch.role === "info" ? "#101010" : "#0b0b0d"));
                node.append(
                    el("b", null, swatch.role),
                    el("span", null, swatch.hex),
                    el("small", null, palette.associations.find((a) => a.role === swatch.role)?.name || "—")
                );
                swatches.append(node);
            }

            chips.replaceChildren();
            for (const hex of palette.chips) {
                const chip = el("span", "chip");
                chip.style.setProperty("--chip", hex);
                chip.title = hex;
                chips.append(chip);
            }

            assoc.replaceChildren();
            for (const item of palette.associations) {
                const span = el("span");
                span.append(el("b", null, `${item.role} · ${item.name} `), document.createTextNode(item.keywords.join(" / ")));
                assoc.append(span);
            }
        }

        render();
    }

    /* ── screenshot lightbox ─────────────────────────────────── */
    const zoomables = document.querySelectorAll("[data-zoom]");
    if (zoomables.length && typeof HTMLDialogElement === "function") {
        const dialog = document.createElement("dialog");
        dialog.className = "lightbox";
        const image = document.createElement("img");
        const close = document.createElement("button");
        close.type = "button";
        close.textContent = "×";
        close.setAttribute("aria-label", "Close");
        dialog.append(image, close);
        document.body.append(dialog);

        close.addEventListener("click", () => dialog.close());
        dialog.addEventListener("click", (event) => {
            if (event.target === dialog) dialog.close();
        });

        for (const figure of zoomables) {
            figure.addEventListener("click", () => {
                const img = figure.querySelector("img");
                if (!img) return;
                image.src = img.currentSrc || img.src;
                image.alt = img.alt;
                dialog.showModal();
            });
        }
    }

    /* ── New Year trim ───────────────────────────────────────── */
    (() => {
        const KEY = "edots-holiday";
        const season = () => {
            const now = new Date();
            const month = now.getMonth();
            const day = now.getDate();
            return (month === 11 && day >= 1) || (month === 0 && day <= 7);
        };

        const isChristmas = () => {
            const now = new Date();
            const month = now.getMonth();
            const day = now.getDate();
            return (month === 11 && (day === 24 || day === 25))
                || (month === 0 && (day === 6 || day === 7));
        };

        let saved = null;
        try { saved = localStorage.getItem(KEY); } catch { /* storage may be blocked */ }
        let on = saved === "on" || (saved !== "off" && season());

        /* ?holiday=on|christmas|off overrides the season for screenshots and
           previews. It is a one-load override and is never persisted. */
        const forced = new URLSearchParams(location.search).get("holiday");
        if (forced === "off") on = false;
        if (forced === "on" || forced === "christmas") on = true;
        const christmas = on && (forced === "christmas" || isChristmas());
        const seasonLabel = document.querySelector(".side-season");

        const slot = document.querySelector("[data-holiday-slot]");
        if (!slot) return;

        const row = document.createElement("label");
        row.className = "pref-switch";
        row.innerHTML = `
            <span class="pref-switch-copy">
                <b data-i18n="settings.holiday">New Year trim</b>
                <small data-i18n="settings.holiday.hint">Gentle snow, a thin garland and a warmer wordmark, December 1 – January 7.</small>
            </span>
            <input type="checkbox" role="switch">
        `;
        slot.append(row);
        const input = row.querySelector("input");
        applyLanguage(root.lang === "uk" ? "uk" : "en");

        // The canvas is created once and reused; snow itself only runs while on.
        const canvas = document.createElement("canvas");
        canvas.className = "holiday-snow";
        canvas.setAttribute("aria-hidden", "true");
        document.body.append(canvas);
        const ctx = canvas.getContext("2d");

        let flakes = [];
        let frame = 0;
        let last = 0;
        let width = 0;
        let height = 0;

        const populate = () => {
            const count = Math.max(14, Math.min(62, Math.round(width / (christmas ? 30 : 40))));
            flakes = Array.from({ length: count }, () => ({
                x: Math.random() * width,
                y: Math.random() * height,
                r: 0.7 + Math.random() * 1.55,
                vy: 0.12 + Math.random() * 0.34,
                vx: -0.1 + Math.random() * 0.2,
                a: 0.2 + Math.random() * 0.36,
                p: Math.random() * Math.PI * 2
            }));
        };

        const resize = () => {
            const dpr = Math.min(window.devicePixelRatio || 1, 2);
            width = window.innerWidth;
            height = window.innerHeight;
            canvas.width = Math.round(width * dpr);
            canvas.height = Math.round(height * dpr);
            ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
            populate();
        };

        const step = (time) => {
            if (!on) return;
            const dt = Math.min(50, time - last || 16);
            last = time;
            ctx.clearRect(0, 0, width, height);
            for (const f of flakes) {
                f.p += dt / 900;
                f.y += f.vy * dt / 16;
                f.x += (f.vx + Math.sin(f.p) * 0.22) * dt / 16;
                if (f.y - f.r > height) { f.y = -f.r * 2; f.x = Math.random() * width; }
                if (f.x < -4) f.x = width + 4;
                if (f.x > width + 4) f.x = -4;
                ctx.globalAlpha = f.a * (0.75 + Math.sin(f.p * 2) * 0.25);
                const paper = root.dataset.theme === "paper"
                    || (root.dataset.theme === "punktum" && window.matchMedia("(prefers-color-scheme: light)").matches);
                const paint = paper ? "#9b7a45"
                    : (christmas && f.r > 1.45 ? "#f0d3a0" : "#f4f1ea");
                if (f.r > 1.55) {
                    /* A few flakes are tiny six-spoke stars, the rest stay dust. */
                    ctx.save();
                    ctx.translate(f.x, f.y);
                    ctx.rotate(f.p * 0.12);
                    ctx.strokeStyle = paint;
                    ctx.lineWidth = 0.55;
                    for (let i = 0; i < 3; i += 1) {
                        const a = (i * Math.PI) / 3;
                        const dx = Math.cos(a) * f.r * 1.7;
                        const dy = Math.sin(a) * f.r * 1.7;
                        ctx.beginPath();
                        ctx.moveTo(-dx, -dy);
                        ctx.lineTo(dx, dy);
                        ctx.stroke();
                    }
                    ctx.restore();
                } else {
                    ctx.beginPath();
                    ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
                    ctx.fillStyle = paint;
                    ctx.fill();
                }
            }
            ctx.globalAlpha = 1;
            frame = requestAnimationFrame(step);
        };

        const start = () => {
            if (reduce || frame) return;
            resize();
            last = 0;
            frame = requestAnimationFrame(step);
        };
        const stop = () => {
            cancelAnimationFrame(frame);
            frame = 0;
            ctx.clearRect(0, 0, width, height);
        };

        const apply = () => {
            document.body.classList.toggle("holiday", on);
            document.body.dataset.holiday = on ? (christmas ? "christmas" : "season") : "";
            input.checked = on;
            if (seasonLabel) {
                seasonLabel.hidden = !on;
                if (on) seasonLabel.dataset.i18n = christmas ? "season.christmas" : "season.winter";
            }
            applyLanguage(root.lang === "uk" ? "uk" : "en");
            if (on) start(); else stop();
        };

        input.addEventListener("change", () => {
            on = input.checked;
            try { localStorage.setItem(KEY, on ? "on" : "off"); } catch { /* ignore */ }
            apply();
        });

        document.addEventListener("visibilitychange", () => {
            if (document.hidden) stop();
            else if (on) start();
        });
        window.addEventListener("resize", () => { if (on) resize(); }, { passive: true });

        apply();
    })();
    /* ── Punktum: touch ripple + dot intro ───────────────────── */
    document.addEventListener("pointerdown", (event) => {
        if (root.dataset.theme !== "punktum" || reduce) return;
        const target = event.target.closest(".btn, .pref-opt, .variant-btn");
        if (!target) return;
        const rect = target.getBoundingClientRect();
        const size = Math.max(rect.width, rect.height) * 2.2;
        const ripple = document.createElement("span");
        ripple.className = "pk-ripple";
        ripple.style.cssText = `width:${size}px;height:${size}px;left:${event.clientX - rect.left - size / 2}px;top:${event.clientY - rect.top - size / 2}px`;
        target.append(ripple);
        setTimeout(() => ripple.remove(), 650);
    });

    /* Punktum loader. It only exists while the page is genuinely still loading:
       if everything (document, fonts, images) is ready within 350 ms the reader
       never sees it. Otherwise dots animate (field -> wave -> bounce, looping)
       and the counter follows the real share of finished resources. */
    const punktumLoader = () => {
        if (reduce || root.dataset.theme !== "punktum") return;

        const watch = [
            document.readyState === "complete"
                ? Promise.resolve()
                : new Promise((resolve) => window.addEventListener("load", resolve, { once: true })),
            document.fonts ? document.fonts.ready.then(() => {}) : Promise.resolve(),
            ...Array.from(document.images)
                .filter((img) => img.loading !== "lazy")
                .map((img) => (img.complete
                    ? Promise.resolve()
                    : new Promise((resolve) => {
                        img.addEventListener("load", resolve, { once: true });
                        img.addEventListener("error", resolve, { once: true });
                    })))
        ];
        let done = 0;
        let finished = false;
        let loader = null;
        watch.forEach((job) => job.then(() => { done += 1; }));
        Promise.all(watch).then(() => {
            finished = true;
            if (loader) loader.finish();
        });
        setTimeout(() => { if (!finished) loader = start(); }, 350);

        function start() {
            const overlay = document.createElement("div");
            overlay.className = "pk-boot";
            overlay.setAttribute("role", "status");
            overlay.setAttribute("aria-label", "Loading");
            const wave = Array.from({ length: 25 }, (_, n) => `<i style="--k:${(n % 5) + Math.floor(n / 5)}"></i>`).join("");
            overlay.innerHTML = `
                <div class="pk-bx">
                    <div class="pk-st on"><canvas></canvas></div>
                    <div class="pk-st"><div class="pk-wave">${wave}</div></div>
                    <div class="pk-st"><div class="pk-bounce"><i style="--k:0"></i><i style="--k:1"></i><i style="--k:2"></i></div></div>
                </div>
                <div class="pk-num">000</div>
                <div class="pk-steps"><i class="on"></i><i></i><i></i></div>`;
            document.body.append(overlay);

            const stages = overlay.querySelectorAll(".pk-st");
            const steps = overlay.querySelectorAll(".pk-steps i");
            const num = overlay.querySelector(".pk-num");
            const canvas = overlay.querySelector("canvas");
            const ctx = canvas.getContext("2d");
            const styles = getComputedStyle(root);
            const ink = styles.getPropertyValue("--ink").trim() || "#ececef";
            const soft = styles.getPropertyValue("--faint").trim() || "#6c6c74";
            const W = 320, H = 220, cell = 11, dpr = Math.min(window.devicePixelRatio || 1, 2);
            canvas.width = W * dpr;
            canvas.height = H * dpr;
            ctx.scale(dpr, dpr);

            const layer = (color, alpha, angle, fx, fy) => {
                const a = angle * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
                const n = Math.ceil(Math.hypot(W, H) / cell);
                ctx.fillStyle = color;
                ctx.globalAlpha = alpha;
                for (let i = -n; i < n; i++) {
                    for (let j = -n; j < n; j++) {
                        const x = W / 2 + (i * c - j * s) * cell;
                        const y = H / 2 + (i * s + j * c) * cell;
                        if (x < -cell || y < -cell || x > W + cell || y > H + cell) continue;
                        const d = Math.hypot((x - fx * W) / W, (y - fy * H) / H * (H / W) * 1.25);
                        let v = Math.max(0, 1 - d * 1.5);
                        v = v * v * (3 - 2 * v);
                        const r = cell * 0.72 * Math.sqrt(v);
                        if (r > 0.4) { ctx.beginPath(); ctx.arc(x, y, r, 0, 6.2832); ctx.fill(); }
                    }
                }
            };

            const t0 = performance.now();
            let shown = 0;
            let closing = false;
            let closed = false;
            let raf = 0;

            const close = () => {
                if (closed) return;
                closed = true;
                cancelAnimationFrame(raf);
                overlay.classList.add("done");
                setTimeout(() => overlay.remove(), 600);
            };
            const frame = (now) => {
                const t = now - t0;
                if (t > 12000) closing = true; /* never trap the reader behind a stuck request */
                const target = closing ? 100 : Math.min(99, (done / watch.length) * 100);
                shown += (target - shown) * 0.12;
                num.textContent = String(Math.round(shown)).padStart(3, "0");

                const stage = Math.floor(t / 1100) % 3;
                stages.forEach((node, i) => node.classList.toggle("on", i === stage));
                steps.forEach((node, i) => node.classList.toggle("on", i === stage));
                if (stage === 0) {
                    const fx = 0.5 + 0.34 * Math.cos(t / 1300);
                    const fy = 0.5 + 0.3 * Math.sin(t / 1700);
                    ctx.clearRect(0, 0, W, H);
                    layer(ink, 1, 15, fx, fy);
                    layer(soft, 0.9, 75, 1 - fx, 1 - fy);
                    ctx.globalAlpha = 1;
                }
                if (closing && shown > 99.4 && t > 700) { close(); return; }
                raf = requestAnimationFrame(frame);
            };
            raf = requestAnimationFrame(frame);
            return { finish() { closing = true; } };
        }
    };
    punktumLoader();
})();
