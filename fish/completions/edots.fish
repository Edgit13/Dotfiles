# Fish completions for the Edots CLI.
complete -c edots -f

# Subcommands
complete -c edots -f -n __fish_use_subcommand -a launcher      -d 'Open the launcher'
complete -c edots -f -n __fish_use_subcommand -a picker        -d 'Open Edots Picker (file / folder / screen)'
complete -c edots -f -n __fish_use_subcommand -a wall          -d 'Open the wallpaper picker'
complete -c edots -f -n __fish_use_subcommand -a clipboard     -d 'Open clipboard history'
complete -c edots -f -n __fish_use_subcommand -a wifi          -d 'Open Wi-Fi'
complete -c edots -f -n __fish_use_subcommand -a mixer         -d 'Open the audio mixer'
complete -c edots -f -n __fish_use_subcommand -a audio         -d 'Open Audio Studio (EQ / mic)'
complete -c edots -f -n __fish_use_subcommand -a display       -d 'Open the display centre'
complete -c edots -f -n __fish_use_subcommand -a media         -d 'Open the media player'
complete -c edots -f -n __fish_use_subcommand -a power         -d 'Open the power menu'
complete -c edots -f -n __fish_use_subcommand -a binds         -d 'Open the keybind cheat-sheet'
complete -c edots -f -n __fish_use_subcommand -a settings      -d 'Open Settings'
complete -c edots -f -n __fish_use_subcommand -a dashboard     -d 'Open the dashboard'
complete -c edots -f -n __fish_use_subcommand -a tasks         -d 'Open the task manager'
complete -c edots -f -n __fish_use_subcommand -a apps          -d 'Default applications'
complete -c edots -f -n __fish_use_subcommand -a open          -d 'Open a path or URL with its default app'
complete -c edots -f -n __fish_use_subcommand -a files         -d 'Open a folder in Edots Files'
complete -c edots -f -n __fish_use_subcommand -a term          -d 'Open the configured terminal'
complete -c edots -f -n __fish_use_subcommand -a browse        -d 'Open the configured browser'
complete -c edots -f -n __fish_use_subcommand -a screenshot    -d 'Screenshot / recording tools'
complete -c edots -f -n __fish_use_subcommand -a ocr           -d 'OCR a screen region'
complete -c edots -f -n __fish_use_subcommand -a lens          -d 'Search a screen region with Google Lens'
complete -c edots -f -n __fish_use_subcommand -a convert       -d 'Convert files'
complete -c edots -f -n __fish_use_subcommand -a notifications -d 'Notification centre'
complete -c edots -f -n __fish_use_subcommand -a app-audio     -d 'Per-app audio routes and volumes'
complete -c edots -f -n __fish_use_subcommand -a plugin        -d 'Manage shell plugins'
complete -c edots -f -n __fish_use_subcommand -a theme         -d 'Theme status and switching'
complete -c edots -f -n __fish_use_subcommand -a osd           -d 'Trigger a volume or brightness OSD'
complete -c edots -f -n __fish_use_subcommand -a close         -d 'Close every open surface'
complete -c edots -f -n __fish_use_subcommand -a reload        -d 'Restart the bar shell'
complete -c edots -f -n __fish_use_subcommand -a session       -d 'Idle timers and session actions'
complete -c edots -f -n __fish_use_subcommand -a faceid        -d 'Face ID setup and enrollment'
complete -c edots -f -n __fish_use_subcommand -a nightlight    -d 'Night light controls'
complete -c edots -f -n __fish_use_subcommand -a updates       -d 'Update centre'
complete -c edots -f -n __fish_use_subcommand -a diagnostics   -d 'Diagnostics surface'
complete -c edots -f -n __fish_use_subcommand -a lock          -d 'Lock the screen'
complete -c edots -f -n __fish_use_subcommand -a suspend       -d 'Lock, then suspend'
complete -c edots -f -n __fish_use_subcommand -a backup        -d 'Archive the live configuration'
complete -c edots -f -n __fish_use_subcommand -a doctor        -d 'Check packages, fonts, links and services'
complete -c edots -f -n __fish_use_subcommand -a hardware      -d 'Show the hardware profile'
complete -c edots -f -n __fish_use_subcommand -a config        -d 'Generated configuration state'
complete -c edots -f -n __fish_use_subcommand -a pkg           -d 'Products: list, install, update, verify'
complete -c edots -f -n __fish_use_subcommand -a ipc           -d 'Raw Quickshell IPC passthrough'
complete -c edots -f -n __fish_use_subcommand -a help          -d 'Show help'
complete -c edots -f -n __fish_use_subcommand -a version       -d 'Show version'

# Path-taking subcommands
complete -c edots -F -n '__fish_seen_subcommand_from open files term convert backup'

# picker
complete -c edots -f -n '__fish_seen_subcommand_from picker' -a 'file folder screen' -d 'Picker mode'

# apps
complete -c edots -f -n '__fish_seen_subcommand_from apps' -a 'ui scan list set unset apply detect resolve' -d 'Action'
complete -c edots -f -n '__fish_seen_subcommand_from apps; and __fish_seen_subcommand_from list set unset resolve' -a 'browser terminal fileManager editor imageViewer videoPlayer pdfViewer archive mail' -d 'App role'
complete -c edots -f -n '__fish_seen_subcommand_from apps; and __fish_seen_subcommand_from scan' -l refresh -d 'Rescan .desktop entries'
complete -c edots -f -n '__fish_seen_subcommand_from apps; and __fish_seen_subcommand_from list' -l all -d 'Include every entry'
complete -c edots -f -n '__fish_seen_subcommand_from apps; and __fish_seen_subcommand_from list set unset resolve' -l role -r -a 'browser terminal fileManager editor imageViewer videoPlayer pdfViewer archive mail' -d 'App role'

# display
complete -c edots -f -n '__fish_seen_subcommand_from display' -a 'list keep revert' -d 'Display action'

# screenshot
complete -c edots -f -n '__fish_seen_subcommand_from screenshot' -a stop -d 'Stop recording'

# convert
complete -c edots -f -n '__fish_seen_subcommand_from convert' -a 'ring formats png jpg jpeg webp avif gif ico mp4 webm mkv mp3 wav flac ogg m4a' -d 'Target format'

# notifications
complete -c edots -f -n '__fish_seen_subcommand_from notifications' -a 'open toggle close clear read clear-read dnd mute unmute block unblock priority unpriority rules' -d 'Notification action'

# app-audio
complete -c edots -f -n '__fish_seen_subcommand_from app-audio' -a 'status ui sinks route forget apply refresh' -d 'Per-app audio action'

# plugin
complete -c edots -f -n '__fish_seen_subcommand_from plugin' -a 'enable disable toggle open reload folder path' -d 'Plugin action'

# theme
complete -c edots -f -n '__fish_seen_subcommand_from theme; and not __fish_seen_subcommand_from status sync apply toggleDesign setMode setTransition' -a 'status sync apply toggleDesign setMode setTransition' -d 'Theme action'
complete -c edots -f -n '__fish_seen_subcommand_from theme; and __fish_seen_subcommand_from setMode setTransition' -a 'dark light toggleMode fade dots scan off' -d 'Value'

# osd
complete -c edots -f -n '__fish_seen_subcommand_from osd' -a 'volumeUp volumeDown volumeMute brightnessUp brightnessDown' -d 'OSD action'

# session
complete -c edots -f -n '__fish_seen_subcommand_from session' -a 'status apply lock suspend logout reboot poweroff pause resume' -d 'Session action'

# faceid
complete -c edots -f -n '__fish_seen_subcommand_from faceid' -a 'setup enroll test remove' -d 'Face ID action'

# nightlight
complete -c edots -f -n '__fish_seen_subcommand_from nightlight' -a 'on off toggle temp status' -d 'Night light action'

# updates / diagnostics
complete -c edots -f -n '__fish_seen_subcommand_from updates' -a 'open refresh update' -d 'Update action'
complete -c edots -f -n '__fish_seen_subcommand_from diagnostics' -a 'open refresh' -d 'Diagnostics action'

# backup
complete -c edots -f -n '__fish_seen_subcommand_from backup' -l full   -d 'Also include terminals, fish, rofi and fastfetch'
complete -c edots -f -n '__fish_seen_subcommand_from backup' -l faceid -d 'Include Face ID embeddings'
complete -c edots -f -n '__fish_seen_subcommand_from backup' -s h -l help -d 'Show help'

# doctor / hardware / config / pkg
complete -c edots -f -n '__fish_seen_subcommand_from doctor' -l json -d 'JSON output'
complete -c edots -f -n '__fish_seen_subcommand_from hardware' -l json -d 'JSON output'
complete -c edots -f -n '__fish_seen_subcommand_from config' -a 'status generate explain print' -d 'Config action'
complete -c edots -f -n '__fish_seen_subcommand_from pkg' -a 'list install update verify search remove info' -d 'Product action'
