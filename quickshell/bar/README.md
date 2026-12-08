<div align="center">

<img src="../../brand/newyear/nook-rice/nook-rice-newyear-banner.png" alt="Nook — MangoWM + Quickshell" width="100%">

<br>

<img src="../../brand/newyear/nook-rice/nook-rice-newyear-icon.png" alt="Edots" width="88">

# Edots · shell

**Quickshell-оболонка для MangoWM** — бар, що морфить у панелі, дашборд, лок-скрін і палітра з шпалер.

[English](README.en.md) · [Головний README](../../README.md) · [Лок-скрін](lockscreen/README.md) · [Плагіни](plugins/README.md) · [Конфіги](../config/README.md)

</div>

<br>

## Що тут є

| | |
|---|---|
| 🎨 **Три дизайни** | Material 3 Expressive, Nothing (монохром, dot-matrix, один червоний акцент) і Linear (тонкі лінії, моно-підписи). Світла й темна теми; перемикання наживо в *Settings → Appearance* або `edots theme toggleDesign`. |
| 🧩 **Три стилі бару** | Суцільна смужка, компактний пілл або три плаваючі капсули («острівці») — на будь-якому краї екрана й окремо для кожного монітора. |
| 🪄 **Морф** | Панелі (лаунчер, шпалери, буфер обміну, мікшер, Wi-Fi, медіа, живлення…) ростуть прямо з бару: зі смужки — з натиснутого модуля, з пілла — із себе, кожна капсула — окремо. |
| 🫧 **Жива капсула** | Нове сповіщення, таймер до 30 хвилин або трек, що грає, виїжджають у пілл маленьким чипом і самі зникають. |
| 📊 **Дашборд** | Огляд, медіа, продуктивність, робочі простори, планувальник. Погода з Open-Meteo без API-ключа. |
| 🔔 **Власний демон сповіщень** | Спливні сповіщення, центр сповіщень, DND, пошук, закріплення, відкладання, правила для застосунків. `swaync` не потрібен. |
| 🔒 **Лок-скрін** | `ext-session-lock-v1` + PAM, необов'язковий Face ID. Окремі сцени для Material, Nothing і Linear. |
| ⚙️ **Settings** | Окреме вікно з пошуком по всіх опціях і ↺-скиданням біля кожного контролу, пресети. |
| 🧱 **Плагіни** | Папка з `plugin.json` додає панель і/або модуль бару. |
| 🎄 **Новорічний трим** | Див. нижче. |

## Новорічний трим

З **1 грудня до 7 січня** на внутрішньому (орієнтованому до екрана) краї бару з'являється маленька гірлянда, а розділювач у годиннику перетворюється на сніжинку ❄.

- Нічого не зсуває: трим не бере участі в розкладці й не ловить натискань, тому однаково працює в смужці, піллі й острівцях.
- Підлаштовується під дизайн: у **Material** — м'які лампочки в палітрі з `brand/newyear` (червона, золота, кремова, лавандова, фіолетова) із повільним мерехтінням; у **Nothing** — плоскі крапки лише червоного й чорно-білого з різким блиманням, як glyph-діод; у **Linear** — квадратні тики на тонкій лінії без світіння й руху.
- Мерехтіння вимикається разом з *Animations*, *Reduce motion* і ігровим режимом.
- Вимикається в *Settings → Appearance → New Year trim* (`theme.holiday` у `theme.json`). Поза сезоном нічого не показується.

Код: `states/HolidayState.qml` (сезон, дизайн, палітра), `shell/HolidayTrim.qml` (гірлянда), `modules/clock/ClockModule.qml` (сніжинка).

## Структура

```
quickshell/bar/
├── shell.qml  ShellNext.qml  files.qml    # точки входу
├── theme/            # токени: колір, типографіка, рух, форми — Material, Nothing, Linear
├── linear/           # примітиви Linear: рамка, лінійка, сітка, кнопка, слайдер, метр…
├── shell/            # BarWindow, MorphSurface, SurfaceOverlay, ShellState, HolidayTrim
├── modules/          # модулі бару (годинник, гучність, мережа, медіа, …) + common/
├── surfaces/         # лаунчер, шпалери, буфер, мікшер, аудіостудія, Wi-Fi, живлення…
├── dashboard/        # вкладки й віджети дашборду
├── notifications/    # спливайки та центр сповіщень
├── media/  osd/      # медіа-компоненти, OSD гучності й яскравості
├── dock/             # док (див. ../dock/README.md)
├── screentool/       # скриншот, OCR, Lens, запис екрана
├── lockscreen/       # LockM3, LockNothing, LockLinear, PAM-хелпер
├── services/         # Mango, аудіо, мережа, медіа, погода, плагіни, сповіщення…
├── settings/         # вікно Settings: сторінки, контроли, схема, переклади
├── states/           # ігровий режим, режим пілла, новорічний сезон…
├── plugins/          # вбудовані приклади плагінів
├── widgets/          # десктоп-віджети
├── windows/          # Convert ring, Polkit, диспетчер завдань
├── scripts/          # допоміжні Python/shell-скрипти
└── wallcolors.py     # шпалери → палітра для всієї системи
```

Стан і налаштування лежать у `~/.config/quickshell/config/` — див. [../config/README.md](../config/README.md).

## Запуск

```sh
edots reload                                  # перезапустити бар
qs -p ~/.config/quickshell/bar/shell.qml      # або вручну
edots doctor                                  # перевірка пакетів, шрифтів, лінків, сервісів
```

Встановлення всієї системи — у [головному README](../../README.md) (розділ Installation).

## IPC

```sh
edots launcher | wall | clipboard | wifi | mixer | media | power | binds
edots settings
edots dashboard
edots theme toggleDesign        # Material → Nothing → Linear
```

Сирий IPC: `qs -p ~/.config/quickshell/bar/shell.qml ipc call <target> <function>` — цілі `pill`, `dashboard`, `tasks`, `settingsapp`, `screentool`, `notifications`, `osd`, `theme`, `plugins`, `dock`, `ilock` та інші.

## Бінди

`Super+Space` лаунчер · `Super+C` шпалери · `Super+V` буфер · `Super+W` Wi-Fi · `Super+X` мікшер · `Super+O` живлення · `Super+A` Settings · `Super+D` дашборд · `Super+/` шпаргалка · `Super+Esc` закрити все. Повна таблиця — у [головному README](../../README.md) (розділ Keybinds).

## Circle to Search

Режим **Circle** в `screentool` (поруч із Region / Screen; клавіша `C` в оверлеї): обводите будь-що на екрані — Google Lens відкривається, щойно відпустите кнопку миші.

```sh
qs -p ~/.config/quickshell/bar/shell.qml ipc call screentool circle
```

Потрібні `grim`, `magick`, `wl-clipboard`. Вимкнути пошук одразу після обводки можна в *Settings → Capture → Circle to Search*.

## Варіації десктоп-віджетів

*Settings → Widgets*: `clockStyle` (digital · analog · stacked · bold · dotted), `weatherStyle` (card · glance · compact), `mediaStyle` (controls · art), `resourcesStyle` (rings · bars) і пресет **Pixel**.

<br>

<div align="center"><sub>Зроблено <a href="https://github.com/Edgit13">Nook</a> · MIT</sub></div>
