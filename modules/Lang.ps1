# ============================================================
#  Lang.ps1 — язык интерфейса (ru / en)
#  Tr 'ключ' [аргументы] — строка на текущем языке, с подстановкой {0}, {1}...
#  Get-LocText $значение — для полей конфига: строка или { "ru": ..., "en": ... }
# ============================================================

if (-not $Global:WDP_Lang) { $Global:WDP_Lang = 'ru' }

# 'auto' → по языку Windows (русский — ru, любой другой — en)
function Resolve-Language {
    param([string]$Spec)
    $s = ([string]$Spec).Trim().ToLower()
    if ($s -in @('ru', 'en')) { return $s }
    try { if ((Get-UICulture).TwoLetterISOLanguageName -eq 'ru') { return 'ru' } } catch {}
    return 'en'
}

# Короткий выбор строки по языку прямо в коде: NL 'русский' 'english'
function NL { param([string]$Ru, [string]$En) if ($Global:WDP_Lang -eq 'en') { return $En } return $Ru }

function Get-LocText {
    param($Value)
    if ($null -eq $Value) { return '' }
    if ($Value -is [string]) { return $Value }
    $p = $Value.PSObject.Properties
    foreach ($k in @($Global:WDP_Lang, 'en', 'ru')) { if ($p[$k] -and $p[$k].Value) { return [string]$p[$k].Value } }
    return ''
}

$Global:WDP_Strings = @{
    # ---------- главное меню ----------
    'mod.apps'          = @('Установка программ', 'Install apps')
    'mod.privacy'       = @('Приватность и телеметрия', 'Privacy and telemetry')
    'mod.debloat'       = @('Удаление встроенных приложений', 'Remove built-in apps')
    'mod.explorer'      = @('Проводник, панель задач, внешний вид', 'Explorer, taskbar, appearance')
    'mod.theme'         = @('Оформление: курсоры и тема EJECT', 'Looks: cursors and EJECT theme')
    'mod.system'        = @('Система: питание и параметры', 'System: power and settings')
    'menu.title'        = @('  WindowsDoProgram — настройка Windows после переустановки', '  WindowsDoProgram — Windows post-install setup')
    'menu.subtitle'     = @('  Отметьте нужные разделы, при желании загляните внутрь, затем «Запустить».', '  Tick the sections you need, look inside if you like, then press Start.')
    'menu.off'          = @('не выполнять', 'skip')
    'menu.count'        = @('{0} из {1}', '{0} of {1}')
    'menu.lang'         = @(' Язык / Language:  ', ' Language / Язык:  ')
    'menu.lang.name'    = @('Русский', 'English')
    'menu.dry'          = @(' Тестовый прогон — ничего не менять, только показать', ' Dry run — change nothing, only show what would happen')
    'menu.run'          = @('    >> Запустить отмеченное ({0} разд.)', '    >> Start selected ({0} sections)')
    'menu.run.dry'      = @('    >> Запустить тестовый прогон ({0} разд.)', '    >> Start dry run ({0} sections)')
    'menu.save'         = @('       Сохранить выбор', '       Save selection')
    'menu.save.at'      = @('сохранён {0}', 'saved {0}')
    'menu.save.none'    = @('не сохранён', 'not saved')
    'menu.upgrade'      = @('       Обновить все программы (winget)', '       Update all apps (winget)')
    'menu.backup'       = @('       Резервная копия и восстановление', '       Backup and restore')
    'menu.net'          = @('       Диагностика сети — пинг и скачки', '       Network diagnostics — ping and spikes')
    'menu.exit'         = @('       Выход', '       Exit')
    'menu.keys'         = @('  ↑↓ выбор   Пробел вкл/выкл   Enter открыть / выполнить   Esc выход', '  ↑↓ move   Space on/off   Enter open / run   Esc exit')
    'hint.apps'         = @('Enter — выбрать диск для программ, затем отметить, какие программы ставить. Пробел — включить или выключить раздел.', 'Enter — choose a drive for apps, then tick which apps to install. Space — turn the section on or off.')
    'hint.module'       = @('Enter — открыть раздел и отметить, что именно сделать. Пробел — включить или выключить раздел.', 'Enter — open the section and tick what to do. Space — turn the section on or off.')
    'hint.lang'         = @('Пробел, Enter или ←→ — сменить язык меню. Язык по умолчанию задаётся в config.json, параметр "language".', 'Space, Enter or ←→ — switch the menu language. The default comes from "language" in config.json.')
    'hint.dry'          = @('Тестовый прогон: скрипт пройдёт все шаги, но ничего не изменит в системе — только покажет, что сделал бы. Удобно, чтобы проверить выбор.', 'Dry run: the script walks through every step but changes nothing — it only shows what it would do. Handy for checking your selection.')
    'hint.run'          = @('Выполнить включённые разделы с отмеченными пунктами. Перед изменениями создаётся точка восстановления, отчёт пишется в папку logs.', 'Run the enabled sections with the ticked items. A restore point is created first; the report goes to the logs folder.')
    'hint.save'         = @('Enter — запомнить отмеченное во всех разделах (и папку для программ): при следующем запуске меню откроется с этим выбором. Delete — забыть сохранённое.', 'Enter — remember what is ticked in every section (and the apps folder): next time the menu opens with this selection. Delete — forget it.')
    'hint.upgrade'      = @('Показывает, для каких программ есть обновления, и по вашему согласию обновляет всё разом (winget upgrade --all).', 'Shows which apps have updates and, with your OK, updates them all at once (winget upgrade --all).')
    'hint.backup'       = @('Перед переустановкой — сохранить на другой диск драйверы, Wi-Fi, настройки программ и сохранения игр. После — вернуть всё на место.', 'Before reinstalling — save drivers, Wi-Fi, app settings and game saves to another drive. After — put everything back.')
    'hint.net'          = @('Найти, отчего скачет пинг: замер, причины, исправления по одному с вашего согласия и замер «до и после». Сначала ничего не меняет.', 'Find what makes ping jump: a test, the causes, fixes one by one with your OK, and a before/after test. Changes nothing at first.')
    'hint.exit'         = @('Закрыть программу.', 'Close the program.')
    'app.placeholder'   = @('<программа>', '<app>')
    'confirm.title'     = @('  Будет выполнено:', '  About to run:')
    'confirm.root'      = @('  Программы будут в: ', '  Apps will go to: ')
    'confirm.dry'       = @('  Тестовый прогон: в системе ничего не изменится.', '  Dry run: nothing in the system will change.')
    'confirm.keys'      = @('  Enter — начать     Esc — назад', '  Enter — start     Esc — back')
    'after.log'         = @('   Подробный отчёт: {0}', '   Full report: {0}')
    'after.key'         = @('   Нажмите любую клавишу, чтобы вернуться в меню...', '   Press any key to return to the menu...')

    # ---------- запуск ----------
    'run.start'         = @('Старт. Конфиг: {0}. Лог: {1}{2}', 'Start. Config: {0}. Log: {1}{2}')
    'run.restore'       = @('Точка восстановления', 'Restore point')
    'run.moderror'      = @("Модуль '{0}' завершился с ошибкой: {1}", "Module '{0}' failed: {1}")
    'run.done'          = @('Готово за {0} с. Часть настроек вступит в силу после перезагрузки.', 'Done in {0} s. Some settings take effect after a reboot.')
    'run.reboot'        = @('ТРЕБУЕТСЯ ПЕРЕЗАГРУЗКА: установлен UltraUXThemePatcher. Тема EJECT применится автоматически после входа.', 'REBOOT REQUIRED: UltraUXThemePatcher was installed. The EJECT theme applies automatically after sign-in.')
    'step.error'        = @("Ошибка в шаге '{0}': {1}", "Step '{0}' failed: {1}")
    'restore.ok'        = @("Точка восстановления '{0}' создана", "Restore point '{0}' created")
    'restore.fail'      = @('Не удалось создать точку восстановления: {0}', 'Could not create a restore point: {0}')

    # ---------- список с галочками ----------
    'list.count'        = @('  Отмечено: {0} из {1}', '  Selected: {0} of {1}')
    'list.up'           = @('  ↑ выше есть ещё', '  ↑ more above')
    'list.down'         = @('  ↓ ниже есть ещё', '  ↓ more below')
    'list.left'         = @('  ← слева есть ещё', '  ← more on the left')
    'list.right'        = @('колонки {0}–{1} из {2}, справа есть ещё →', 'columns {0}–{1} of {2}, more on the right →')
    'list.keys.cols'    = @('  ↑↓←→ выбор   Пробел вкл/выкл   A все   N ничего   I наоборот   Enter/Esc готово', '  ↑↓←→ move   Space on/off   A all   N none   I invert   Enter/Esc done')
    'hint.choice.cols'  = @('Варианты: {0}.  Пробел — сменить.', 'Options: {0}.  Space — change.')
    'list.other'        = @('Прочее', 'Other')
    'list.keys'         = @('  ↑↓ выбор   Пробел вкл/выкл   ←→ значение   A все   N ничего   I наоборот   Enter/Esc готово', '  ↑↓ move   Space on/off   ←→ value   A all   N none   I invert   Enter/Esc done')
    'val.nochange'      = @('не менять', 'no change')
    'val.notset'        = @('не задано', 'not set')
    'hint.fixed'        = @('Значение не задано в config.json — пункт пропускается.', 'No value in config.json — this item is skipped.')
    'hint.choice'       = @('Варианты: {0}.  ←/→ или Пробел — сменить.', 'Options: {0}.  ←/→ or Space — change.')
    'hint.value'        = @('Значение из config.json: {0}.  Пробел — применить его или не менять.', 'Value from config.json: {0}.  Space — apply it or leave as is.')
    'src.winget'        = @('winget: {0}', 'winget: {0}')
    'src.github'        = @('GitHub, последний релиз: {0}', 'GitHub, latest release: {0}')
    'src.download'      = @('скачать: {0}', 'download: {0}')
    'src.local'         = @('с диска: {0}', 'from disk: {0}')
    'src.manual'        = @('вручную: {0}', 'manual: {0}')

    # ---------- выбор папки установки ----------
    'pick.title'        = @('  Куда устанавливать программы?', '  Where should apps be installed?')
    'pick.sub'          = @('  Выберите диск — на нём будет папка Programs, а в ней каждая программа в своей папке.', '  Pick a drive — it gets a Programs folder with each app in its own subfolder.')
    'pick.disk'         = @('диск {0}{1}, свободно {2} из {3} ГБ', 'drive {0}{1}, {2} of {3} GB free')
    'pick.system'       = @(', системный', ', system')
    'pick.disknote'     = @('диск {0}', 'drive {0}')
    'pick.diskhint'     = @('Программы будут в {0}, каждая в своей папке: {0}\Firefox, {0}\Steam и т.д. Установщики, которые не умеют выбирать папку (Discord, CapCut), всё равно встанут на {1}.', 'Apps will go to {0}, each in its own folder: {0}\Firefox, {0}\Steam and so on. Installers that cannot choose a folder (Discord, CapCut) still install to {1}.')
    'pick.def.info'     = @('диск {0}, стандартная папка Windows', 'drive {0}, standard Windows folder')
    'pick.def.note'     = @('стандартная папка', 'standard folder')
    'pick.def.hint'     = @('Программы встанут на диск {0}, туда, куда ставят обычно, — {1}\<Программа>.', 'Apps install to drive {0}, where they normally go — {1}\<App>.')
    'pick.sugg.hint'    = @('Программы будут в {0}, каждая в своей папке.', 'Apps will go to {0}, each in its own folder.')
    'pick.custom'       = @('Свой путь...', 'Custom path...')
    'pick.custom.hint'  = @('Ввести любую папку, например E:\Soft. Каждая программа будет в своей подпапке внутри неё.', 'Type any folder, e.g. E:\Soft. Each app gets its own subfolder inside it.')
    'pick.keys'         = @('  ↑↓ выбор   Enter выбрать   Esc назад в меню', '  ↑↓ move   Enter choose   Esc back to menu')
    'pick.prompt'       = @('   Введите папку для программ (например E:\Soft). Пусто — вернуться к списку.', '   Enter a folder for apps (e.g. E:\Soft). Leave empty to go back.')
    'pick.prompt.label' = @('   Папка', '   Folder')
    'pick.typed'        = @('введено вручную', 'typed in')
    'pick.bad'          = @('Не подходит: «{0}». Нужен полный путь на существующем диске, например E:\Soft.', 'Not valid: "{0}". Use a full path on an existing drive, e.g. E:\Soft.')
    'pick.recommended'  = @('рекомендуется', 'recommended')
    'pick.current'      = @('выбрано сейчас', 'current choice')

    # ---------- папка установки ----------
    'root.auto'         = @('auto: диск {0} ({1} ГБ свободно)', 'auto: drive {0} ({1} GB free)')
    'root.auto.none'    = @('Папка установки "auto": несистемных дисков нет — пробую следующий вариант', 'Install folder "auto": no non-system drives — trying the next option')
    'root.nodrive'      = @('Папка установки {0} : диск {1} не найден — пробую следующий вариант', 'Install folder {0} : drive {1} not found — trying the next option')
    'root.none'         = @('Папка установки не выбрана — программы будут ставиться по умолчанию (обычно C:\Program Files)', 'No install folder chosen — apps install to their default location (usually C:\Program Files)')
    'root.set'          = @('Папка установки: {0} [{1}] — каждая программа в своей подпапке; установщики без выбора папки ставятся по умолчанию', 'Install folder: {0} [{1}] — each app in its own subfolder; installers without a folder choice use their default')
    'root.portable'     = @('winget: portable-пакеты будут ставиться в {0}', 'winget: portable packages will go to {0}')
    'root.wingetfail'   = @('Не удалось обновить настройки winget: {0}', 'Could not update winget settings: {0}')

    # ---------- установка ----------
    'apps.disabled'     = @('Модуль apps выключен в конфиге', 'The apps module is disabled in the config')
    'apps.none'         = @('Ничего не отмечено — устанавливать нечего', 'Nothing selected — nothing to install')
    'apps.total'        = @('Отмечено программ: {0} ({1})', 'Apps selected: {0} ({1})')
    'w.header'          = @('Через winget ({0}):', 'Via winget ({0}):')
    'w.missing'         = @('winget не найден. Установите «Установщик приложений» из Microsoft Store и повторите.', 'winget not found. Install "App Installer" from the Microsoft Store and try again.')
    'w.update'          = @('Обновление источников winget', 'Updating winget sources')
    'w.already'         = @('{0} уже установлен', '{0} is already installed')
    'w.uptodate'        = @('{0} уже установлен (актуальная версия)', '{0} is already installed (up to date)')
    'w.installing'      = @('Установка: {0} ({1})', 'Installing: {0} ({1})')
    'w.in'              = @('{0} установлен в {1}', '{0} installed to {1}')
    'w.indefault'       = @('{0} установлен (установщик не поддерживает выбор папки — стоит в месте по умолчанию)', '{0} installed (its installer cannot choose a folder — it is in the default location)')
    'w.ok'              = @('{0} установлен', '{0} installed')
    'w.cert'            = @('{0} — ошибка сертификата источника winget (0x8A15005E). Обновите «Установщик приложений» в Microsoft Store или выполните: winget source remove msstore', '{0} — winget source certificate error (0x8A15005E). Update "App Installer" from the Microsoft Store or run: winget source remove msstore')
    'w.fail'            = @('{0} — ошибка установки, код {1} (0x{2:X8})', '{0} — install failed, code {1} (0x{2:X8})')
    'w.summary'         = @('winget: установлено {0}, пропущено {1}, ошибок {2}', 'winget: installed {0}, skipped {1}, failed {2}')
    'd.header'          = @('Загрузки с GitHub и по ссылкам ({0}):', 'Downloads from GitHub and links ({0}):')
    'd.norepo'          = @('{0} — не указан repo (владелец/репозиторий)', '{0} — repo (owner/name) is missing')
    'd.nourl'           = @('{0} — не указан url', '{0} — url is missing')
    'd.relfail'         = @('{0} — не удалось получить последний релиз {1}: {2}', '{0} — could not get the latest release of {1}: {2}')
    'd.noasset'         = @('{0} — в релизе {1} нет файла по маске {2}. Есть: {3}', '{0} — release {1} has no file matching {2}. Available: {3}')
    'd.info'            = @('{0}: {1} → {2}', '{0}: {1} → {2}')
    'd.have'            = @('{0} — уже есть: {1}', '{0} — already present: {1}')
    'd.fail'            = @('{0} — ошибка загрузки: {1}', '{0} — download failed: {1}')
    'd.ok'              = @('Скачан: {0}', 'Downloaded: {0}')
    'd.extracted'       = @('{0} распакован: {1}', '{0} unpacked to {1}')
    'd.extractfail'     = @('{0} — не удалось распаковать, архив оставлен: {1}. Установите WinRAR или 7-Zip.', '{0} — could not unpack, the archive is kept: {1}. Install WinRAR or 7-Zip.')
    'u.via'             = @('Распаковано через {0}', 'Unpacked with {0}')
    'u.next'            = @('{0} не смог распаковать (код {1}), пробую следующий способ', '{0} could not unpack (code {1}), trying the next tool')
    'u.tar'             = @('tar (встроен в Windows)', 'tar (built into Windows)')
    'r.run'             = @('Запускаю установщик {0} — завершите установку в его окне', 'Starting the {0} installer — finish the setup in its window')
    'r.notfound'        = @('{0} — в {1} нет файла {2}', '{0} — no {2} file in {1}')
    'r.cleanup'         = @('Файлы установщика удалены: {0}', 'Installer files removed: {0}')
    'l.header'          = @('Установщики с диска ({0}):', 'Installers from disk ({0}):')
    'l.nopath'          = @('{0} — не указан path', '{0} — path is missing')
    'l.notfound'        = @('{0} — установщик не найден: {1}', '{0} — installer not found: {1}')
    'l.installing'      = @('Установка: {0}', 'Installing: {0}')
    'l.code'            = @('{0} — код выхода {1}', '{0} — exit code {1}')
    'm.header'          = @('Нужно сделать вручную ({0}):', 'Do these manually ({0}):')
    'm.open'            = @('Открываю {0} ссылок в браузере...', 'Opening {0} links in the browser...')
}

function Tr {
    param([string]$Key, [Parameter(ValueFromRemainingArguments = $true)][object[]]$Args2)
    $e = $Global:WDP_Strings[$Key]
    if (-not $e) { return $Key }
    $s = if ($Global:WDP_Lang -eq 'en') { $e[1] } else { $e[0] }
    # не «if ($Args2)»: массив из одного 0 PowerShell считает ложью, и {0} не подставлялся
    if ($null -ne $Args2 -and $Args2.Count -gt 0) { return ($s -f $Args2) }
    return $s
}
