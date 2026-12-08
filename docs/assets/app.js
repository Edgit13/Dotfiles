/* Edots site — motion, carousel and the palette lab.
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

        let saved = null;
        try { saved = localStorage.getItem(KEY); } catch { /* storage may be blocked */ }
        let on = saved === "on" || (saved !== "off" && season());

        const nav = document.querySelector(".nav");
        if (!nav) return;

        const button = document.createElement("button");
        button.type = "button";
        button.className = "holiday-toggle";
        button.textContent = "❄";
        button.title = "New Year trim";
        button.setAttribute("aria-label", "New Year trim");
        const github = nav.querySelector(".nav-github");
        nav.insertBefore(button, github || null);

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
            const count = Math.max(18, Math.min(70, Math.round(width / 28)));
            flakes = Array.from({ length: count }, () => ({
                x: Math.random() * width,
                y: Math.random() * height,
                r: 0.7 + Math.random() * 1.7,
                vy: 0.18 + Math.random() * 0.42,
                vx: -0.12 + Math.random() * 0.24,
                a: 0.25 + Math.random() * 0.45,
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
                ctx.beginPath();
                ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
                ctx.fillStyle = "#f4f1ea";
                ctx.fill();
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
            button.setAttribute("aria-pressed", String(on));
            if (on) start(); else stop();
        };

        button.addEventListener("click", () => {
            on = !on;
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
})();
