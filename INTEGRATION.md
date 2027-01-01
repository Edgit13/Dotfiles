# Захоплення екрана (screentool)

Захоплення живе в барі Quickshell — окремого процесу QuickSnip більше немає.

## Де що лежить

    quickshell/bar/screentool/ScreenTool.qml   ← оверлей виділення, скріншот, запис, OCR-дії
    quickshell/bar/screentool/Ocr.qml          ← OCR-команди (tesseract + magick, текст і TSV)
    quickshell/bar/screentool/OcrSelect.qml    ← вибір слів, діапазони, форматування тексту
    quickshell/bar/screentool/WordOverlay.qml  ← інтерактивні слова OCR, панель дій, Lens
    quickshell/bar/screentool/Lens.qml         ← Google Lens через локальну HTML-сторінку
    quickshell/bar/services/RecordService.qml  ← запис екрана (wf-recorder)
    quickshell/bar/settings/Schema.qml         ← Settings → Capture & recording

## Використання

    edots screenshot            # оверлей: виділити → Enter
    edots screenshot stop       # зупинити запис
    edots ocr                   # виділити регіон → одразу OCR → вибрати / дія
    edots lens                  # виділити регіон → Google Lens у браузері

`edots ocr` одразу після виділення регіону запускає OCR (окремої кнопки OCR
немає). Текст розпізнається у слова поверх скріншота: клік вибирає слово,
`Shift+клік` — діапазон, `Ctrl+клік` — кілька слів, маркери тягнуть краї
діапазону. Подвійний клік по слову запускає розумну дію: URL відкривається,
код — в AI, 1–2 слова — у словнику, довгий текст — в AI, решта — в пошуковику.
На панелі в стилі Edots: **Search**, **Copy**, **Translate**, **All**,
**Lens** (шукає зображення виділеної області).

Гарячі клавіші в оверлеї: `L` — Lens, `D` — пряме копіювання, `S` — один
рядок, `R` — сирий текст (режими OCR), `Shift+R` — запис, `Enter` —
зберегти/скопіювати, `Esc` — скасувати. У виборі слів: `Ctrl+C` / `Enter` —
копіювати вибране, `Ctrl+A` — вибрати все, `Esc` — закрити. У звичайному
скріншот-оверлеї `O` також запускає OCR для виділення (кнопки для цього
більше немає).

Бінди: `SUPER+U` / `Print` → `edots screenshot`, `SUPER+SHIFT+U` →
`mango/scripts/lens.sh` (викликає `edots lens`).

## Налаштування

`~/.config/quickshell/config/capture.json` (Settings → Capture & recording):

- `ocrLang` — auto (типово; сам визначає мову серед усіх встановлених словників Tesseract) / eng / ukr / rus
- `ocrSingleLine`, `ocrRaw`, `ocrNotify` — форматування та сповіщення
- `ocrSearchEngine` — `google` / `duckduckgo` / `brave` / `bing`
- `ocrSearchOpen`, `ocrTranslateOpen`, `ocrAiOpen`, `ocrSmartOpen` — `newtab` або `sidebar` (sidebar потребує wlrctl + wtype)
- `ocrTranslateLang` — цільова мова Google Перекладача (типово `en`)
- `ocrAiProvider` — `chatgpt` / `claude` / `grok`
- `ocrAiThreshold` — мінімум слів для відкриття в AI (типово 15)
- `lensOpen` — `newtab` (типово) або `sidebar` (потребує wlrctl + wtype)
- `screenshotDir` — тека скріншотів

## Залежності

`grim`, `slurp`, `imagemagick` (`magick`), `wl-clipboard`, `tesseract`
(+ мовні дані), `wf-recorder`, `libnotify`, `xdg-utils`.
Для режиму `sidebar` також `wlrctl` і `wtype`; для дій Search/AI/Translate
потрібен браузер із налаштованою прив'язкою бічної панелі.

Кольори оверлея беруться з `~/.config/quickshell/config/colors.json` через тему бару,
тож зміна шпалер автоматично перефарбовує і screentool.
