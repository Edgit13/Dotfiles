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
| 🎨 **П'ять дизайнів** | Material 3 Expressive, Nothing (монохром, dot-matrix, один червоний акцент), Punktum (крапки й пігулки, монохром), Punktum extended (крапки, підфарбовані зі шпалер) і Linear (тонкі лінії, моно-підписи). Світла й темна теми; перемикання наживо в *Settings → Appearance* або `edots theme toggleDesign`. |
| 🧩 **Три стилі бару** | Суцільна смужка, компактний пілл або три плаваючі капсули («острівці») — на будь-якому краї екрана й окремо для кожного монітора. **Розмір бару** масштабує товщину, модулі, іконки та відступи незалежно від глобального масштабу інтерфейсу. |
| 🪄 **Морф** | Панелі (лаунчер, шпалери, буфер обміну, мікшер, Wi-Fi, медіа, живлення…) ростуть прямо з бару: зі смужки — з натиснутого модуля, з пілла — із себе, кожна капсула — окремо. |
| 🫧 **Жива капсула** | Нове сповіщення, таймер до 30 хвилин або трек, що грає, виїжджають у пілл маленьким чипом і самі зникають. |
| 📊 **Дашборд** | Огляд, медіа, продуктивність, робочі простори, планувальник. Погода з Open-Meteo без API-ключа. |
| 🔔 **Власний демон сповіщень** | Спливні сповіщення, центр сповіщень, DND, пошук, закріплення, відкладання, правила для застосунків. `swaync` не потрібен. |
| 🔒 **Лок-скрін** | `ext-session-lock-v1` + PAM, необов'язковий Face ID. Окремі сцени для Material, Nothing, Linear і Punktum. |
| ⚙️ **Settings** | Окреме вікно в режимах **overlay**, **window** або **fullscreen**, з пошуком по всіх опціях і ↺-скиданням біля кожного контролу, пресети. Порядок сторінок і приховування зайвих — у *Settings → General → Page settings*. |
| 🧱 **Плагіни** | Папка з `plugin.json` додає панель і/або модуль бару. Вбудовані World Clock і Mini Games. |
| 🎄 **Новорічний трим** | Див. нижче. |

## Новорічний трим

З **1 грудня до 7 січня** розділювач у годиннику перетворюється на сніжинку ❄.

- Сніжинка бере акцентний колір активного дизайну й ніколи не змінює розкладку.
- Вимикається в *Settings → Appearance → New Year trim* (`theme.holiday` у `theme.json`). Поза сезоном вона не показується.

Код: `states/HolidayState.qml` (сезон і акцент), `modules/clock/ClockModule.qml` (сніжинка).

## Структура

```
quickshell/bar/
├── shell.qml  ShellNext.qml              # точки входу
├── theme/            # токени: колір, типографіка, рух, форми — Material, Nothing, Linear, Punktum
├── punktum/          # примітиви Punktum: поле крапок, завантажувач, метр, фон, паралакс…
├── linear/           # примітиви Linear: рамка, лінійка, сітка, кнопка, слайдер, метр…
├── shell/            # BarWindow, MorphSurface, SurfaceOverlay, ShellState
├── modules/          # модулі бару (годинник, гучність, мережа, медіа, …) + common/
├── surfaces/         # лаунчер, шпалери, буфер, мікшер, аудіостудія, Wi-Fi, живлення…
├── dashboard/        # вкладки й віджети дашборду
├── notifications/    # спливайки та центр сповіщень
├── media/  osd/      # медіа-компоненти, OSD гучності й яскравості
├── dock/             # док (див. ../dock/README.md)
├── screentool/       # скриншот, OCR, Lens, запис екрана
├── lockscreen/       # LockM3, LockNothing, LockLinear, LockPunktum, PAM-хелпер
├── services/         # Mango, аудіо, мережа, медіа, погода, плагіни, сповіщення…
├── settings/         # вікно Settings: сторінки, контроли, схема, переклади
├── states/           # ігровий режим, режим пілла, новорічний сезон…
├── plugins/          # вбудовані приклади плагінів
├── widgets/          # десктоп-віджети + вбудована бібліотека (widgets/library/)
├── windows/          # Convert ring, Polkit, диспетчер завдань
├── portal/           # xdg-desktop-portal: FileChooser + ScreenCast picker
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
edots theme toggleDesign        # Material → Nothing → Punktum → Punktum extended → Linear
```

Сирий IPC: `qs -p ~/.config/quickshell/bar/shell.qml ipc call <target> <function>` — цілі `pill`, `dashboard`, `tasks`, `settingsapp`, `screentool`, `notifications`, `osd`, `theme`, `plugins`, `dock`, `ilock`, `filepicker`, `picker`, `portal` та інші.

## xdg-desktop-portal

`xdg-desktop-portal` віддає діалоги застосунків системним бекендам. Edots додає власний:

- **FileChooser** — нативний вибір файлів у стилі бару (`portal/PortalFilePicker.qml`):
  місця й диски, breadcrumbs, історія папок з <kbd>Alt</kbd>+<kbd>←</kbd>/<kbd>→</kbd> і <kbd>Alt</kbd>+<kbd>↑</kbd>, пошук, фільтри порталу, приховані файли,
  сортування, множинний вибір, режими збереження / кількох файлів / папки,
  підтвердження перезапису. Бекенд — `portal/edots-portal` (Python + Gio,
  D-Bus `org.freedesktop.impl.portal.desktop.edots`).
- **ScreenCast** — `xdg-desktop-portal-wlr` із `chooser_type=simple`;
  `portal/edots-portal-chooser` показує `PortalScreenPicker.qml` з живим
  прев'ю кожного монітора. Enter — поточний екран, клік — вибраний,
  Esc — скасувати; без Quickshell — відкат на `slurp`.

Портал також доступний як окрема програма **Edots Picker**: `edots picker`
або однойменний пункт у меню застосунків. Вона пропонує відкрити файл,
відкрити папку або вибрати екран; вибір екрана копіює назву монітора в буфер
і показує сповіщення. Використовуються ті самі діалоги, що й для порталу.

Файли: `xdg-desktop-portal/{portals.conf,edots.portal,edots-portal.service}`,
`xdg-desktop-portal-wlr/config`; `sync.sh` лінкує їх у `~/.config` і
`~/.local/share`, а `install.sh` ставить `xdg-desktop-portal-wlr`,
`python-gobject` і перезапускає портал. Після ручної зміни:

```sh
busctl --user call org.freedesktop.DBus /org/freedesktop/DBus \
  org.freedesktop.DBus ReloadConfig
systemctl --user restart xdg-desktop-portal.service
GTK_USE_PORTAL=1 zenity --file-selection
```

`sync.sh install` already reloads the session bus and restarts the portal.

Якщо ScreenCast пише `failed to connect to display` або `Unavailable cursor mode`,
у systemd-сесії застряг старий Wayland-сокет:

```sh
dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP
systemctl --user restart xdg-desktop-portal.service
```

`mango/autostart.conf` робить це автоматично під час логіну.

FileChooser працює одразу; ScreenCast потребує пакета
`xdg-desktop-portal-wlr` (`sudo pacman -S xdg-desktop-portal-wlr`).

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

Віджети лежать просто на шпалерах. `qs -c bar ipc call widgets edit` (або перемикач **Режим редагування** в налаштуваннях) вмикає розкладку: тягніть віджет лівою кнопкою, тягніть за кутовий маркер, щоб змінити розмір (50–250 %), правий клік відкриває меню — **Перемістити / Замкнути / Скинути розмір / Скинути позицію / Сховати / Налаштування віджетів**. Замкнений віджет не рухається й не масштабується, але меню працює; позиції, розміри й замки зберігаються одразу.

Окрім годинника, погоди, медіа та ресурсів, доступні **Календар** (місяць із підсвіченим сьогоднішнім днем і крапками справ/таймерів), **Справи** (активні задачі з `TodoService`; клік по рядку позначає виконаною) і **Таймери** (найближчий таймер `utimer`). Нові віджети типово вимкнені — увімкніть їх у режимі редагування або в *Settings → Widgets*.

**Бібліотека віджетів** у `widgets/library/` (dot-clock, year-dots, battery, system-dots, note, toggles, volume, ticker, countdown, moon, dot-field) використовує публічний реєстр віджетів: покладіть папку з `widget.json` і QML у `~/.config/edots/widgets/<id>/` та увімкніть у *Settings → Widgets → Widget library*. Деталі — [widgets/README.md](widgets/README.md).

<br>

<div align="center"><sub>Зроблено <a href="https://github.com/Edgit13">Nook</a> · MIT</sub></div>
