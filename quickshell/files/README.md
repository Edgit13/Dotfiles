# Edots Files

> [!WARNING]
> **Архівовано.** Edots Files більше не розвивається і залишений у репозиторії лише як
> довідка. Він може відставати від теми й бару, а `edots files` та запис
> `edots-files.desktop` лишаються тільки для тих, хто його вже використовує. Як файловий
> менеджер за замовчуванням краще вибрати будь-який інший у *Settings → Applications*.

Файловий менеджер Edots — окремий застосунок на Quickshell, а не частина бару.
Він має власне вікно й власний процес, але бере ті самі тему, шрифти та
Material/Linear-компоненти, тому виглядає як продовження бару, а не чужий
GTK/KDE-застосунок.

```
quickshell/
├── bar/files.qml              # точка входу процесу (root:/ = quickshell/bar)
└── files/
    ├── FilesApp.qml           # FloatingWindow + IPC + гарячі клавіші
    ├── FilesController.qml    # єдине місце, що говорить із бекендом
    ├── FilesToolbar.qml       # навігація, шлях, фільтр, сортування, вигляд
    ├── PlacesSidebar.qml      # Home / Desktop / … / Root
    ├── FilesStatus.qml        # вибраний елемент, кількість, сортування
    ├── FileRow.qml            # делегат списку
    ├── FileTile.qml           # делегат сітки + прев'ю
    ├── PathField.qml          # редагований рядок шляху (Ctrl+L)
    ├── SearchField.qml        # фільтр поточного каталогу (Ctrl+F)
    ├── FileUtil.js            # іконки, розміри, дати, назви
    └── scripts/filesd.py      # довгоживучий JSON-lines бекенд
```

## Запуск

```sh
edots files              # домашній каталог
edots files ~/Pictures   # конкретна тека
edots files file:///tmp  # URI з desktop entry теж приймається
```

`sync.sh` (і `edots apps apply`) встановлює
`~/.local/share/applications/edots-files.desktop` з `Exec=edots files %U` та
`MimeType=inode/directory`, тому Edots Files з'являється у Settings →
Applications і може стати типовим для тек. `Super+E` викликає
`edots open ~`, тобто відкриває вибраний файловий менеджер (Edots Files —
типовий кандидат), а `edots files` завжди відкриває саме Edots Files.

Повторний виклик не створює друге вікно:
процес тримає `$XDG_RUNTIME_DIR/edots-files.pid`, а шлях передається через
`qs ipc --pid <pid> call files open <path>`. Закриття вікна завершує процес,
тож файловий менеджер не живе у фоні вічно.

Вікно плаваюче завдяки правилу в `mango/rules.conf`:

```ini
window_rule=is_floating:1,width:0.72,height:0.82,app_id:org.quickshell,title:Edots Files.*
```

## Керування

| Дія | Клавіша |
| --- | --- |
| Назад / вперед | `Alt+Left` / `Alt+Right` |
| Вгору | `Backspace` |
| Редагувати шлях | `Ctrl+L` |
| Фільтр | `Ctrl+F` |
| Показати приховані | `Ctrl+H` |
| Список / сітка | `Ctrl+1` |
| Оновити | `F5` |
| Відкрити вибране | `Enter` |
| Закрити вікно | `Ctrl+W` / `Ctrl+Q` |

Подвійний клік по теці заходить у неї, по файлу — відкриває його через
`edots open`, тобто через вибраний у Settings → Applications застосунок.

## Бекенд

`scripts/filesd.py` — звичайний Python-скрипт без сторонніх залежностей.
QML запускає його як довгоживучий дочірній процес і спілкується рядками JSON
через stdin/stdout. GUI-потік ніколи не викликає `os.scandir`.

Команди: `list`, `cancel`, `watch`, `thumb`, `ping`, `shutdown`.
Відповіді: `start`, `batch`, `done`, `cancelled`, `changed`, `thumb`, `pong`.

- Великі каталоги читаються порціями (`batch`), попередній запит скасовується
  через `cancel`, тому швидке перемикання тек не накопичує чергу.
- `watch` використовує inotify (якщо доступний) і резервне опитування mtime,
  щоб список сам оновлювався після змін у теці.
- Прев'ю генеруються асинхронно в черзі й кешуються у
  `~/.cache/edots/thumbs/`; використовуються `ffmpeg`, `pdftoppm`, `magick`
  або `convert`, залежно від типу файлу.
- Симлінки не розкриваються рекурсивно; зламані посилання позначаються.

Протокол і сортування перевіряються `tools/test_filesd.py`:

```sh
python3 tools/test_filesd.py
```
