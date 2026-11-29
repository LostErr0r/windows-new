# ============================================================
#  Menu.ps1 — консольный интерфейс: главное меню и выбор пунктов
#  (список с галочками: что установить / что применить)
# ============================================================

# Человеческие названия для ключей config.json и имён пакетов
function Get-ItemLabels {
    return @{
        # @('русский', 'english') — подпись на языке меню; просто строка — одна на оба языка
        privacy = @{
            disableTelemetry           = @('Телеметрия и диагностика (DiagTrack, задачи сбора данных)', 'Telemetry and diagnostics (DiagTrack, data collection tasks)')
            disableAdvertisingId       = @('Рекламный идентификатор', 'Advertising ID')
            disableTailoredExperiences = @('«Персонализированные возможности» на основе диагностики', '"Tailored experiences" based on diagnostic data')
            disableActivityHistory     = @('Журнал действий / временная шкала', 'Activity history / timeline')
            disableFeedbackRequests    = @('Запросы «Оцените Windows»', '"Rate Windows" feedback requests')
            disableSuggestionsAndAds   = @('Советы, реклама, авто-установка «рекомендуемых» приложений', 'Tips, ads, auto-install of "suggested" apps')
            disableCortana             = 'Cortana'
            disableBingInSearch        = @('Поиск Bing в меню Пуск', 'Bing search in the Start menu')
            disableCopilot             = 'Windows Copilot'
            disableRecall              = @('Recall (ИИ-снимки экрана)', 'Recall (AI screenshots)')
            disableDeliveryOptimization = @('Не раздавать обновления другим компьютерам', 'Do not share updates with other PCs')
            disableEdgeBackground      = @('Edge не работает в фоне', 'Edge does not run in the background')
            disableLocation            = @('Геолокация — выключить полностью', 'Location — turn off completely')
        }
        debloat = @{
            apps           = @('Рекомендуется удалить', 'Recommended to remove')
            optionalApps   = @('По желанию', 'Optional')
            removeOneDrive = @('OneDrive — удалить без следа', 'OneDrive — remove completely')
            removeOneDriveSetup = @('OneDrive — и установщик из System32', 'OneDrive — also the System32 installer')
            removeEdge     = @('Microsoft Edge — удалить', 'Microsoft Edge — uninstall')
            'Microsoft.WindowsCamera'            = @('Камера', 'Camera')
            'Microsoft.WindowsSoundRecorder'     = @('Звукозапись', 'Sound Recorder')
            'MicrosoftCorporationII.QuickAssist' = @('Быстрая помощь', 'Quick Assist')
            'Microsoft.MicrosoftStickyNotes'     = @('Записки', 'Sticky Notes')
            'Microsoft.WindowsAlarms'            = @('Часы', 'Clock')
            'Microsoft.WebMediaExtensions'       = @('Расширения для интернет-мультимедиа', 'Web Media Extensions')
            'Microsoft.StartExperiencesApp'      = @('Приложение Start Experiences', 'Start Experiences App')
            '*Yandex.Music*'                     = @('Яндекс Музыка', 'Yandex Music')
            'Microsoft.549981C3F5F10'            = 'Cortana'
            'Microsoft.BingNews'                 = @('Новости (Bing)', 'News (Bing)')
            'Microsoft.BingWeather'              = @('Погода (Bing)', 'Weather (Bing)')
            'Microsoft.BingSearch'               = @('Поиск Bing', 'Bing Search')
            'Microsoft.Copilot'                  = @('Copilot (приложение)', 'Copilot (app)')
            'Microsoft.GamingApp'                = @('Xbox (приложение)', 'Xbox (app)')
            'Microsoft.Xbox.TCUI'                = 'Xbox TCUI'
            'Microsoft.XboxGameOverlay'          = 'Xbox Game Overlay'
            'Microsoft.XboxGamingOverlay'        = @('Игровая панель Xbox (Win+G)', 'Xbox Game Bar (Win+G)')
            'Microsoft.XboxIdentityProvider'     = @('Xbox Identity Provider (вход в игры Store)', 'Xbox Identity Provider (Store game sign-in)')
            'Microsoft.XboxSpeechToTextOverlay'  = 'Xbox Speech-to-Text'
            'Microsoft.GetHelp'                  = @('Получить справку', 'Get Help')
            'Microsoft.Getstarted'               = @('Советы', 'Tips')
            'Microsoft.MicrosoftOfficeHub'       = @('Microsoft 365 (Office Hub)', 'Microsoft 365 (Office Hub)')
            'Microsoft.MicrosoftSolitaireCollection' = @('Пасьянс (Solitaire)', 'Solitaire Collection')
            'Microsoft.People'                   = @('Люди', 'People')
            'Microsoft.PowerAutomateDesktop'     = 'Power Automate Desktop'
            'Microsoft.Todos'                    = 'Microsoft To Do'
            'Microsoft.WindowsFeedbackHub'       = @('Центр отзывов', 'Feedback Hub')
            'Microsoft.WindowsMaps'              = @('Карты', 'Maps')
            'Microsoft.MixedReality.Portal'      = 'Mixed Reality Portal'
            'Microsoft.SkypeApp'                 = 'Skype'
            'Microsoft.YourPhone'                = @('Связь с телефоном', 'Phone Link')
            'Microsoft.ZuneMusic'                = 'Media Player'
            'Microsoft.ZuneVideo'                = @('Кино и ТВ', 'Movies & TV')
            'Microsoft.OutlookForWindows'        = @('Outlook (новый)', 'Outlook (new)')
            'Microsoft.Windows.DevHome'          = 'Dev Home'
            'MicrosoftTeams'                     = @('Teams (старый)', 'Teams (classic)')
            'MSTeams'                            = @('Teams (новый)', 'Teams (new)')
            'Clipchamp.Clipchamp'                = 'Clipchamp'
            'microsoft.windowscommunicationsapps' = @('Почта и Календарь', 'Mail and Calendar')
        }
        explorer = @{
            showFileExtensions          = @('Показывать расширения файлов', 'Show file extensions')
            showHiddenFiles             = @('Показывать скрытые файлы', 'Show hidden files')
            openExplorerToThisPC        = @('Проводник открывается на «Этот компьютер»', 'Explorer opens to "This PC"')
            classicContextMenu          = @('Классическое контекстное меню (Win 10)', 'Classic context menu (Win 10)')
            hideRecentFilesInExplorer   = @('Скрыть недавние/частые файлы на главной', 'Hide recent/frequent files on Home')
            darkTheme                   = @('Тёмная тема Windows', 'Windows dark theme')
            compactView                 = @('Компактный вид Проводника', 'Compact Explorer view')
            hideStatusBar               = @('Скрыть строку состояния', 'Hide the status bar')
            hideHomeInNavPane           = @('Убрать «Главная» из левой панели', 'Remove "Home" from the nav pane')
            hideGalleryInNavPane        = @('Убрать «Галерея» из левой панели', 'Remove "Gallery" from the nav pane')
            hideNetworkInNavPane        = @('Убрать «Сеть» из левой панели', 'Remove "Network" from the nav pane')
            showRecycleBinInNavPane     = @('Показать «Корзина» в левой панели', 'Show "Recycle Bin" in the nav pane')
            hideDesktopThisPC           = @('Убрать «Этот компьютер» с рабочего стола', 'Remove "This PC" from the desktop')
            hideDesktopRecycleBin       = @('Убрать корзину с рабочего стола', 'Remove Recycle Bin from the desktop')
            taskbarAlignLeft            = @('Кнопки панели задач слева', 'Taskbar buttons on the left')
            taskbarSearch               = @('Поиск на панели задач', 'Taskbar search')
            hideTaskView                = @('Скрыть «Представление задач»', 'Hide Task View')
            hideWidgets                 = @('Скрыть виджеты', 'Hide Widgets')
            hideChat                    = @('Скрыть «Чат»', 'Hide Chat')
            hideCopilotButton           = @('Скрыть кнопку Copilot', 'Hide the Copilot button')
            showSecondsInClock          = @('Секунды в часах', 'Seconds in the clock')
            endTaskInTaskbar            = @('«Завершить задачу» в меню панели задач', '"End task" in the taskbar menu')
            disableStartRecommendations = @('Убрать «Рекомендуем» в Пуске', 'Remove "Recommended" from Start')
            showMorePinsInStart         = @('Больше закреплённых в Пуске', 'More pins in Start')
        }
        system = @{
            powerPlan                       = @('План питания', 'Power plan')
            monitorTimeoutMinutesAC         = @('Отключение экрана от сети, мин (0 = никогда)', 'Turn off display on AC, min (0 = never)')
            sleepTimeoutMinutesAC           = @('Сон от сети, мин (0 = никогда)', 'Sleep on AC, min (0 = never)')
            disableHibernation              = @('Отключить гибернацию', 'Turn off hibernation')
            disableFastStartup              = @('Отключить быстрый запуск', 'Turn off fast startup')
            enableLongPaths                 = @('Длинные пути (> 260 символов)', 'Long paths (> 260 characters)')
            enableClipboardHistory          = @('История буфера обмена (Win+V)', 'Clipboard history (Win+V)')
            disableStickyKeysShortcut       = @('Отключить залипание клавиш по 5×Shift', 'Turn off Sticky Keys on 5×Shift')
            dns                             = @('DNS с шифрованием (DoH)', 'Encrypted DNS (DoH)')
            verboseLogonStatus              = @('Подробные сообщения при входе/выходе', 'Verbose sign-in/sign-out messages')
            excludeDriversFromWindowsUpdate = @('Не ставить драйверы через Windows Update', 'No drivers from Windows Update')
            developerMode                   = @('Режим разработчика', 'Developer Mode')
        }
        theme = @{
            cursors               = @('Курсоры W11 by Jepri Creations', 'W11 cursors by Jepri Creations')
            eject                 = @('Тема EJECT', 'EJECT theme')
            'eject.enabled'       = @('Тема EJECT — установить', 'EJECT theme — install')
            'eject.patchUxTheme'  = @('UltraUXThemePatcher (нужен для сторонних тем, затем перезагрузка)', 'UltraUXThemePatcher (needed for third-party themes, then reboot)')
            'eject.themesFix'     = @('Themes Fix: тема не меняет значки, курсоры и обои', 'Themes Fix: the theme keeps icons, cursors and wallpaper')
            'eject.themesService' = @('Служба «Темы»: автозапуск и запуск', 'Themes service: automatic start')
            'eject.apply'         = @('Применить тему (сразу или после перезагрузки)', 'Apply the theme (now or after reboot)')
        }
    }
}

# Описания пунктов — показываются внизу экрана, когда пункт выбран (не длиннее ~180 символов: две строки).
# @('русский', 'english'), ключи — как в Get-ItemLabels.
function Get-ItemNotes {
    return @{
        privacy = @{
            disableTelemetry           = @('Минимум диагностики, отключает службы DiagTrack, dmwappushservice и 9 задач сбора данных. В «Параметрах» появится «управляется организацией».',
                                           'Minimum diagnostics; disables DiagTrack, dmwappushservice and 9 data collection tasks. Settings will say "managed by your organization".')
            disableAdvertisingId       = @('Приложения из Store перестают показывать рекламу, подобранную под вас. Сама реклама остаётся, но без слежки.',
                                           'Store apps stop showing ads targeted at you. Ads remain, just without tracking.')
            disableTailoredExperiences = @('Microsoft не подбирает советы и предложения по вашим диагностическим данным.',
                                           'Microsoft stops picking tips and offers based on your diagnostic data.')
            disableActivityHistory     = @('Windows перестаёт записывать, какие файлы и программы вы открывали, и отправлять это в облако.',
                                           'Windows stops recording which files and apps you opened and stops sending it to the cloud.')
            disableFeedbackRequests    = @('Убирает всплывающие опросы «Насколько вероятно, что вы порекомендуете Windows?».',
                                           'Removes the "How likely are you to recommend Windows?" pop-up surveys.')
            disableSuggestionsAndAds   = @('Без рекламы в Пуске и на экране блокировки, авто-установки Candy Crush, окна «Завершим настройку», рекламы OneDrive. Установленное не трогает.',
                                           'No ads in Start or on the lock screen, no auto-installed Candy Crush, "Let''s finish setup" screen or OneDrive ads. Keeps apps already installed.')
            disableCortana             = @('Запрещает Cortana политикой. На Windows 11 она почти не используется — пункт на всякий случай.',
                                           'Turns Cortana off by policy. Windows 11 barely uses it; this is just in case.')
            disableBingInSearch        = @('Поиск в Пуске ищет только по компьютеру — программы, файлы, настройки, без результатов и подсказок Bing из интернета.',
                                           'Start search looks only on this PC — apps, files, settings — with no Bing web results or suggestions.')
            disableCopilot             = @('Отключает Copilot политикой и убирает его кнопку с панели задач. Само приложение удаляется в разделе встроенных приложений.',
                                           'Turns Copilot off by policy and removes its taskbar button. The Copilot app itself, if installed, is removed by the built-in apps section.')
            disableRecall              = @('Запрещает Recall — снимки экрана каждые несколько секунд для ИИ-поиска по истории. Есть только на Copilot+ ПК, на остальных — для подстраховки.',
                                           'Blocks Recall — screenshots every few seconds for AI history search. Exists only on Copilot+ PCs; elsewhere it is just a safeguard.')
            disableDeliveryOptimization = @('Windows качает обновления только с серверов Microsoft и не раздаёт их чужим компьютерам через ваш интернет.', 'Windows downloads updates from Microsoft only and stops uploading them to other PCs over your connection.')
            disableEdgeBackground      = @('Закрытый Edge не висит в памяти и не запускается заранее при входе в Windows.', 'A closed Edge no longer stays in memory or preloads at sign-in.')
            disableLocation            = @('Отключает геолокацию для всей системы: перестанут работать авто-часовой пояс, «Найти устройство», погода и карты по местоположению.',
                                           'Turns off location for the whole system: auto time zone, Find my device, and location-based weather and maps stop working.')
        }
        debloat = @{
            removeOneDrive = @('Программа, папки, реестр, задачи, автоустановка у новых пользователей. Рабочий стол и Документы вернутся из OneDrive. Есть файлы только в облаке — отмена.',
                               'App, folders, registry, tasks, auto-install for new users. Desktop and Documents move back out of OneDrive. Cloud-only files present — cancelled.')
            removeOneDriveSetup = @('Удаляет OneDriveSetup.exe из System32 (только вместе с пунктом выше). Крупное обновление Windows может вернуть файл, но сам он не запустится.',
                                    'Deletes OneDriveSetup.exe from System32 (only with the item above). A major Windows update may restore the file, but it will not run.')
            removeEdge     = @('Удаляет Edge, WebView2 оставляет. Нужен другой браузер, иначе пропуск. Ссылки из виджетов и справки откроются в браузере по умолчанию.',
                               'Uninstalls Edge, keeps WebView2. Needs another browser, otherwise skipped. Widget and help links open in your default browser.')
            'Microsoft.WindowsCamera'           = @('Приложение «Камера». Веб-камера в Zoom, Discord и браузере работает и без него.', 'Camera app. The webcam still works in Zoom, Discord and browsers without it.')
            'Microsoft.WindowsSoundRecorder'    = @('Запись звука с микрофона. Сам микрофон в других программах работает и без него.', 'Records audio from the mic. The mic still works in other apps without it.')
            'MicrosoftCorporationII.QuickAssist' = @('Удалённая помощь по коду. Любимый инструмент телефонных мошенников. Удалите, если не помогаете близким через неё.', 'Remote help by code. A favourite tool of phone scammers. Remove it if you do not help family with it.')
            'Microsoft.MicrosoftStickyNotes'    = @('Заметки-стикеры на рабочем столе. Записки, не синхронизированные с облаком, пропадут.', 'Desktop sticky notes. Notes not synced to the cloud are lost.')
            'Microsoft.WindowsAlarms'           = @('Будильник, таймер, секундомер, мировое время и фокусировка. Часы на панели задач останутся.', 'Alarms, timer, stopwatch, world clock and focus sessions. The taskbar clock stays.')
            'Microsoft.WebMediaExtensions'      = @('Кодеки OGG/Vorbis/Theora для встроенных плееров и Проводника. Браузерам и VLC не нужны.', 'OGG/Vorbis/Theora codecs for built-in players and Explorer. Browsers and VLC do not need them.')
            '*Yandex.Music*'                    = @('Удаляет и версию из Microsoft Store, и программу с сайта Яндекса. Скачанные треки и вход в аккаунт пропадут.', 'Removes both the Microsoft Store version and the app from the Yandex site. Downloaded tracks and sign-in are lost.')
            'Microsoft.StartExperiencesApp'     = @('Веб-содержимое меню «Пуск» (рекомендации, панель телефона). Части «Пуска» могут не работать; обновление может вернуть.', 'Web content in Start (recommendations, phone panel). Parts of Start may break; an update may bring it back.')
            'Microsoft.549981C3F5F10'           = @('Голосовой помощник, в Windows 11 почти не используется.', 'Voice assistant, barely used in Windows 11.')
            'Microsoft.BingNews'                = @('Лента новостей от Microsoft.', 'Microsoft news feed.')
            'Microsoft.BingWeather'             = @('Погода от Microsoft. Погода в виджетах тоже пропадёт.', 'Microsoft weather. Weather in Widgets goes too.')
            'Microsoft.BingSearch'              = @('Приложение веб-поиска Bing. Поиск по компьютеру в Пуске работает и без него.', 'Bing web search app. Start search on this PC works without it.')
            'Microsoft.Copilot'                 = @('ИИ-помощник Microsoft.', 'Microsoft AI assistant.')
            'Microsoft.GamingApp'               = @('Приложение Xbox: Game Pass и игры из Microsoft Store. Не удаляйте, если ими пользуетесь.', 'Xbox app: Game Pass and Microsoft Store games. Keep it if you use them.')
            'Microsoft.Xbox.TCUI'               = @('Окна входа и друзей Xbox внутри игр. Нужно играм с Xbox Live и Game Pass.', 'Xbox sign-in and friends pop-ups in games. Needed by Xbox Live and Game Pass games.')
            'Microsoft.XboxGameOverlay'         = @('Старый оверлей Xbox для игр.', 'Old Xbox in-game overlay.')
            'Microsoft.XboxGamingOverlay'       = @('Игровая панель Win+G: запись экрана, FPS, скриншоты в играх. Не удаляйте, если пишете ею клипы.', 'Win+G Game Bar: game recording, FPS, screenshots. Keep it if you record clips with it.')
            'Microsoft.XboxIdentityProvider'    = @('Вход в Xbox-аккаунт для игр. Без него не запустятся игры из Store и Game Pass, где нужен вход.', 'Xbox account sign-in for games. Without it, Store and Game Pass games that need sign-in will not start.')
            'Microsoft.XboxSpeechToTextOverlay' = @('Перевод голоса в текст в чате Xbox-игр.', 'Speech-to-text for Xbox game chat.')
            'Microsoft.GetHelp'                 = @('Приложение «Получить справку» от Microsoft.', 'Microsoft Get Help app.')
            'Microsoft.Getstarted'              = @('«Советы» по Windows.', 'Windows Tips app.')
            'Microsoft.MicrosoftOfficeHub'      = @('Ярлык-реклама Microsoft 365. Сам Office, если установлен, не затрагивается.', 'Microsoft 365 promo launcher. Installed Office is not affected.')
            'Microsoft.MicrosoftSolitaireCollection' = @('Пасьянсы с рекламой.', 'Solitaire games with ads.')
            'Microsoft.People'                  = @('Контакты. В новых версиях Windows уже не используется.', 'Contacts. No longer used in recent Windows.')
            'Microsoft.PowerAutomateDesktop'    = @('Автоматизация действий в Windows (роботы-сценарии).', 'Windows task automation (desktop flows).')
            'Microsoft.Todos'                   = @('Список дел Microsoft To Do.', 'Microsoft To Do task list.')
            'Microsoft.WindowsFeedbackHub'      = @('Отправка отзывов в Microsoft.', 'Send feedback to Microsoft.')
            'Microsoft.WindowsMaps'             = @('Карты Windows (офлайн-карты).', 'Windows Maps (offline maps).')
            'Microsoft.MixedReality.Portal'     = @('Для VR-шлемов Windows Mixed Reality.', 'For Windows Mixed Reality VR headsets.')
            'Microsoft.SkypeApp'                = @('Skype. Сервис закрыт в 2025 году.', 'Skype. The service shut down in 2025.')
            'Microsoft.YourPhone'               = @('Связь с Android-телефоном: уведомления, СМС, фото на ПК.', 'Android phone link: notifications, texts, photos on the PC.')
            'Microsoft.ZuneMusic'               = @('Новый Media Player — проигрыватель музыки и видео Windows. Если ставите VLC, можно удалить.', 'The new Media Player for music and video. Safe to remove if you install VLC.')
            'Microsoft.ZuneVideo'               = @('Старый видеоплеер «Кино и ТВ».', 'Old Movies & TV player.')
            'Microsoft.OutlookForWindows'       = @('Новый Outlook — почтовый клиент Microsoft.', 'New Outlook mail client.')
            'Microsoft.Windows.DevHome'         = @('Панель для разработчиков. Microsoft её закрыла.', 'Developer dashboard. Microsoft has discontinued it.')
            'MicrosoftTeams'                    = @('Старый Teams (личный чат в Windows 11).', 'Classic Teams (personal chat in Windows 11).')
            'MSTeams'                           = @('Новый Teams.', 'New Teams.')
            'Clipchamp.Clipchamp'               = @('Видеоредактор Microsoft.', 'Microsoft video editor.')
            'microsoft.windowscommunicationsapps' = @('Старые «Почта» и «Календарь». Microsoft заменила их новым Outlook.', 'Old Mail and Calendar. Microsoft replaced them with the new Outlook.')
        }
        explorer = @{
            showFileExtensions          = @('Видно, что «фото.jpg.exe» — программа, а не картинка. Защищает от вирусов под видом документов.', 'You can see that "photo.jpg.exe" is a program, not a picture. Protects against disguised malware.')
            showHiddenFiles             = @('Видны скрытые папки вроде AppData — нужно, чтобы найти настройки программ и сохранения игр.', 'Shows hidden folders like AppData — needed to find app settings and game saves.')
            openExplorerToThisPC        = @('Win+E открывает список дисков, а не «Главную» с недавними файлами.', 'Win+E opens the drive list instead of Home with recent files.')
            classicContextMenu          = @('Правый клик сразу показывает полное меню (WinRAR, 7-Zip, Notepad++), без «Показать дополнительные параметры».', 'Right-click shows the full menu (WinRAR, 7-Zip, Notepad++) at once, without "Show more options".')
            hideRecentFilesInExplorer   = @('Проводник и Пуск не показывают, какие файлы вы недавно открывали, и не тянут файлы из облака.', 'Explorer and Start stop showing recently opened files and cloud files.')
            taskbarSearch               = @('box — поле поиска, iconLabel — значок с надписью.', 'box — search field, iconLabel — icon with label.')
            hideTaskView                = @('Убирает кнопку виртуальных рабочих столов. Win+Tab продолжает работать.', 'Removes the virtual desktops button. Win+Tab still works.')
            hideWidgets                 = @('Убирает виджеты с новостями и погодой с панели задач и запрещает их политикой.', 'Removes the news and weather widgets from the taskbar and disables them by policy.')
            hideChat                    = @('Убирает кнопку Teams-чата (была в ранних версиях Windows 11).', 'Removes the Teams chat button (early Windows 11 builds).')
            hideCopilotButton           = @('Убирает кнопку Copilot с панели задач.', 'Removes the Copilot button from the taskbar.')
            endTaskInTaskbar            = @('Правый клик по программе на панели задач → «Завершить задачу», без Диспетчера задач.', 'Right-click an app on the taskbar → "End task", no Task Manager needed.')
            disableStartRecommendations = @('Убирает из Пуска блок «Рекомендуем» с недавними файлами и советами.', 'Removes the "Recommended" block with recent files and tips from Start.')
            darkTheme                   = @('Тёмная тема для Windows и приложений.', 'Dark mode for Windows and apps.')
            compactView                 = @('Меньше отступы между файлами — в окно влезает больше строк.', 'Less padding between files — more rows fit in the window.')
            hideStatusBar               = @('Убирает строку внизу окна Проводника с числом и размером выбранных файлов.', 'Removes the bar at the bottom of Explorer with the count and size of selected files.')
            hideHomeInNavPane           = @('Убирает «Главная» из левой панели Проводника.', 'Removes "Home" from the Explorer nav pane.')
            hideGalleryInNavPane        = @('Убирает «Галерея» (фото из папки Изображения) из левой панели.', 'Removes "Gallery" (photos from Pictures) from the nav pane.')
            hideNetworkInNavPane        = @('Убирает «Сеть» из левой панели. Если открываете сетевые папки или NAS — не отмечайте.', 'Removes "Network" from the nav pane. Leave it if you open network shares or a NAS.')
            showRecycleBinInNavPane     = @('Добавляет «Корзину» в левую панель Проводника.', 'Adds "Recycle Bin" to the Explorer nav pane.')
            hideDesktopThisPC           = @('Убирает значок «Этот компьютер» с рабочего стола. На чистой Windows его там и нет.', 'Removes the "This PC" icon from the desktop. A clean Windows does not show it anyway.')
            hideDesktopRecycleBin       = @('Убирает значок корзины с рабочего стола. Удобно вместе с MiniBin или корзиной в левой панели.', 'Removes the Recycle Bin icon from the desktop. Pairs with MiniBin or the nav pane Recycle Bin.')
            taskbarAlignLeft            = @('Кнопки панели задач и Пуск слева, как в Windows 10.', 'Taskbar buttons and Start on the left, like Windows 10.')
            showSecondsInClock          = @('Часы на панели задач показывают секунды.', 'The taskbar clock shows seconds.')
            showMorePinsInStart         = @('Больше места под закреплённые программы в Пуске, меньше под «Рекомендуем».', 'More room for pinned apps in Start, less for "Recommended".')
        }
        theme = @{
            cursors         = @('Курсоры в стиле Windows 11, тёмные или светлые. Применяются сразу.', 'Windows 11 style cursors, dark or light. Applied right away.')
            'eject.enabled' = @('Сторонняя тема окон. Ставит UltraUXThemePatcher, после него нужна перезагрузка — тема включится сама.', 'Third-party window theme. Installs UltraUXThemePatcher; reboot afterwards and the theme turns on by itself.')
        }
        system = @{
            enableLongPaths                 = @('Снимает лимит 260 символов на путь к файлу. Нужно Python, Node.js, Git и глубоким папкам проектов.', 'Lifts the 260-character file path limit. Needed by Python, Node.js, Git and deep project folders.')
            dns                             = @('google — 8.8.8.8, cloudflare — 1.1.1.1, с шифрованием.', 'google — 8.8.8.8, cloudflare — 1.1.1.1, encrypted.')
            enableClipboardHistory          = @('Win+V показывает последние скопированные тексты и картинки, а не только последнее.', 'Win+V shows recently copied text and images, not just the last one.')
            disableStickyKeysShortcut       = @('Пять нажатий Shift в игре больше не вызывают окно «Залипание клавиш». Само залипание можно включить в Параметрах.', 'Pressing Shift five times in a game no longer pops up Sticky Keys. You can still turn it on in Settings.')
            powerPlan                       = @('balanced на Ryzen обычно не хуже high; ultimate — максимум.', 'balanced is usually as good as high on Ryzen; ultimate is maximum.')
            monitorTimeoutMinutesAC         = @('Через сколько минут простоя гаснет экран.', 'Minutes of idle time before the display turns off.')
            sleepTimeoutMinutesAC           = @('Через сколько минут простоя компьютер уходит в сон. 0 — не уходит никогда.', 'Minutes of idle time before the PC sleeps. 0 — never.')
            disableHibernation              = @('Удаляет hiberfil.sys (освобождает гигабайты на C:). Вместе с ним выключается и быстрый запуск.', 'Deletes hiberfil.sys (frees gigabytes on C:). Fast startup goes with it.')
            disableFastStartup              = @('Выключение становится полным. Помогает при глюках драйверов после включения и при двух системах на ПК.', 'Shutdown becomes a full one. Helps with driver glitches after power-on and with dual boot.')
            verboseLogonStatus              = @('При входе и выключении видно, чем Windows занята, вместо «Подождите». Помогает найти, что тормозит.', 'Shows what Windows is doing at sign-in and shutdown instead of "Please wait". Helps find what is slow.')
            excludeDriversFromWindowsUpdate = @('Windows Update перестаёт подменять драйверы — их ставите вы (NVIDIA App, GIGABYTE Control Center).', 'Windows Update stops replacing drivers — you install them (NVIDIA App, GIGABYTE Control Center).')
            developerMode                   = @('Разрешает ставить приложения не из Store и создавать символические ссылки без прав администратора.', 'Allows sideloading apps and creating symbolic links without admin rights.')
        }
    }
}

# Пункты, которых нет в меню: они выполняются по config.json как есть.
# Шаги установки EJECT без самой темы не нужны, а без них тема не встанет — в меню только «Тема EJECT».
function Get-HiddenItems {
    return @{
        theme = @('eject.patchUxTheme', 'eject.themesFix', 'eject.themesService', 'eject.apply')
    }
}

# Группы для простых пунктов раздела (галочки и значения): ключ пункта → @('русский', 'english').
# '*' — группа по умолчанию («Рекомендуется»). Пункт, названный явно, — необязательный:
# при запуске меню он не отмечен, даже если в config.json стоит true.
# Пункты одной группы должны идти в config.json подряд, иначе заголовок повторится.
function Get-ItemGroups {
    return @{
        privacy = @{
            '*'             = @('Рекомендуется', 'Recommended')
            disableLocation = @('По желанию', 'Optional')
        }
        explorer = @{
            '*'                     = @('Рекомендуется', 'Recommended')
            darkTheme               = @('По желанию', 'Optional')
            compactView             = @('По желанию', 'Optional')
            hideStatusBar           = @('По желанию', 'Optional')
            hideHomeInNavPane       = @('По желанию', 'Optional')
            hideGalleryInNavPane    = @('По желанию', 'Optional')
            hideNetworkInNavPane    = @('По желанию', 'Optional')
            showRecycleBinInNavPane = @('По желанию', 'Optional')
            hideDesktopThisPC       = @('По желанию', 'Optional')
            hideDesktopRecycleBin   = @('По желанию', 'Optional')
            taskbarAlignLeft        = @('По желанию', 'Optional')
            showSecondsInClock      = @('По желанию', 'Optional')
            showMorePinsInStart     = @('По желанию', 'Optional')
        }
        system = @{
            '*'                             = @('Рекомендуется', 'Recommended')
            powerPlan                       = @('По желанию', 'Optional')
            monitorTimeoutMinutesAC         = @('По желанию', 'Optional')
            sleepTimeoutMinutesAC           = @('По желанию', 'Optional')
            disableHibernation              = @('По желанию', 'Optional')
            disableFastStartup              = @('По желанию', 'Optional')
            verboseLogonStatus              = @('По желанию', 'Optional')
            excludeDriversFromWindowsUpdate = @('По желанию', 'Optional')
            developerMode                   = @('По желанию', 'Optional')
        }
    }
}

# Строковые параметры с вариантами — повторный ввод номера переключает по кругу
function Get-ItemChoices {
    return @{
        'explorer.taskbarSearch' = @('icon', 'box', 'iconLabel', 'hidden', '')
        'system.powerPlan'       = @('high', 'balanced', 'ultimate', '')
        'system.dns'             = @('google', 'cloudflare', '')
        'theme.cursors'          = @('dark', 'light', '')
    }
}

function New-CfgItem {
    param([string]$Label, [string]$Note = '', [string]$Group = '', [string]$Kind, [string[]]$Path,
          [int]$Index = -1, $Value = $null, [bool]$On, [bool]$Fixed = $false, [string[]]$Options = @(), [bool]$Optional = $false)
    return [pscustomobject]@{
        Label = $Label; Note = $Note; Group = $Group; Kind = $Kind; Path = $Path; Index = $Index
        Value = $Value; Orig = $Value; On = $On; Fixed = $Fixed; Options = $Options; Optional = $Optional
    }
}

# Подпись из Get-ItemLabels: строка или @('русский', 'english')
function Get-LabelText {
    param($Value)
    if ($Value -is [array]) { return [string]$Value[$(if ($Global:WDP_Lang -eq 'en') { 1 } else { 0 })] }
    return [string]$Value
}

# Рекурсивно превращает секцию конфига в список пунктов
function Add-PropertyItems {
    param($List, [string]$Module, $Obj, [string[]]$Prefix, [string]$Group, $Labels, $Choices, $Notes = @{}, $Groups = @{}, [string[]]$Hidden = @())
    foreach ($p in $Obj.PSObject.Properties) {
        $key = $p.Name; $v = $p.Value
        if ($key -in @('cursorsFolder', 'folder', 'source')) { continue }
        # папка установки выбирается отдельным экраном (Show-InstallRootPicker), не галочками
        if ($Module -eq 'apps' -and $Prefix.Count -eq 1 -and $key -in @('installRoot', 'askInstallRoot')) { continue }
        if ($Prefix.Count -eq 1 -and $key -in @('enabled', 'menuPreselect')) { continue }
        $path  = [string[]]($Prefix + $key)
        $lkey  = (($path | Select-Object -Skip 1) -join '.')
        $label = if ($Labels[$lkey]) { Get-LabelText $Labels[$lkey] } else { $key }
        $ckey  = "$Module.$lkey"
        if ($Hidden -contains $lkey) { continue }
        $desc  = if ($Notes[$lkey]) { Get-LabelText $Notes[$lkey] } else { '' }
        $opt   = [bool]$Groups[$lkey]
        $grp   = if ($Groups[$lkey]) { Get-LabelText $Groups[$lkey] } elseif (-not $Group -and $Groups['*']) { Get-LabelText $Groups['*'] } else { $Group }

        if ($v -is [bool]) {
            $List.Add((New-CfgItem -Label $label -Note $desc -Group $grp -Kind 'bool' -Path $path -Value $v -On $v -Optional $opt))
        }
        elseif ($v -is [string]) {
            if ($Choices[$ckey]) {
                $List.Add((New-CfgItem -Label $label -Note $desc -Group $grp -Kind 'choice' -Path $path -Value $v -On ($v -ne '') -Options $Choices[$ckey] -Optional $opt))
            } else {
                $List.Add((New-CfgItem -Label $label -Note $desc -Group $grp -Kind 'string' -Path $path -Value $v -On ($v -ne '') -Fixed ($v -eq '') -Optional $opt))
            }
        }
        elseif ($v -is [int] -or $v -is [long] -or $v -is [double] -or $v -is [decimal]) {
            $List.Add((New-CfgItem -Label $label -Note $desc -Group $grp -Kind 'int' -Path $path -Value $v -On ($v -ne -1) -Fixed ($v -eq -1) -Optional $opt))
        }
        elseif ($v -is [array]) {
            $g = if ($Labels[$lkey]) { Get-LabelText $Labels[$lkey] } else { $key }
            for ($i = 0; $i -lt $v.Count; $i++) {
                $e = $v[$i]
                # элемент — строка ("Microsoft.BingNews") или объект { "id": ..., "name": ..., "enabled": ... }
                if ($e -is [string]) { $id = $e; $cname = ''; $en = $true }
                else {
                    $id    = [string](Get-Cfg $e 'id' (Get-Cfg $e 'repo' ''))
                    $cname = [string](Get-Cfg $e 'name' '')
                    $en    = [bool](Get-Cfg $e 'enabled' $true)
                }
                $name = if ($cname) { $cname } elseif ($Labels[$id]) { Get-LabelText $Labels[$id] } else { $id }
                $note = if ($name -ne $id) { $id } else { '' }
                if ($Notes[$id]) { $note = $(if ($note) { "$note — " } else { '' }) + (Get-LabelText $Notes[$id]) }
                $List.Add((New-CfgItem -Label $name -Note $note -Group $g -Kind 'list' -Path $path -Index $i -On $en))
            }
        }
        elseif ($v -is [System.Management.Automation.PSCustomObject]) {
            $g = if ($Labels[$lkey]) { Get-LabelText $Labels[$lkey] } else { $key }
            Add-PropertyItems -List $List -Module $Module -Obj $v -Prefix $path -Group $g -Labels $Labels -Choices $Choices -Notes $Notes -Groups $Groups -Hidden $Hidden
        }
    }
}

# «Установка программ»: пункты — программы, группы — категории (apps.categories[c].apps[j])
function Get-AppsMenuItems {
    param($Section)
    $list = New-Object System.Collections.Generic.List[object]
    $cats = @(Get-Cfg $Section 'categories' @())
    for ($c = 0; $c -lt $cats.Count; $c++) {
        $group = Get-LocText (Get-Cfg $cats[$c] 'name' '')
        $apps  = @(Get-Cfg $cats[$c] 'apps' @())
        for ($j = 0; $j -lt $apps.Count; $j++) {
            $app  = $apps[$j]
            $note = Get-AppSourceText $app
            $extra = Get-LocText (Get-Cfg $app 'note')
            if ($extra) { $note = "$note — $extra" }
            $list.Add((New-CfgItem -Label ([string](Get-Cfg $app 'name' '?')) -Note $note -Group $group -Kind 'app' `
                        -Path @('apps', 'categories', "$c", "$j") -On ([bool](Get-Cfg $app 'enabled' $true))))
        }
    }
    return @($list.ToArray())
}

function Get-ModuleItems {
    param([string]$Module, $Config)
    $list = New-Object System.Collections.Generic.List[object]
    $section = Get-Cfg $Config $Module
    if ($null -eq $section) { return @() }
    if ($Module -eq 'apps') { return @(Get-AppsMenuItems $section) }
    $labels  = (Get-ItemLabels)[$Module]; if (-not $labels) { $labels = @{} }
    $notes   = (Get-ItemNotes)[$Module]; if (-not $notes) { $notes = @{} }
    $groups  = (Get-ItemGroups)[$Module]; if (-not $groups) { $groups = @{} }
    Add-PropertyItems -List $list -Module $Module -Obj $section -Prefix @($Module) -Group '' -Labels $labels -Choices (Get-ItemChoices) -Notes $notes -Groups $groups -Hidden @((Get-HiddenItems)[$Module])
    return @($list.ToArray())
}

# ---------- Сохранённый выбор (selection.json) ----------
# Ключ пункта не зависит от порядка в config.json: программа — по имени, настройка — по пути,
# элемент списка — по своему значению (имя пакета или id).

function Get-ItemKey {
    param([string]$Module, $It, $Config)
    switch ($It.Kind) {
        'app'  { return "apps|$($It.Label)" }
        'list' {
            $e = @(Get-CfgPath $Config $It.Path)[$It.Index]
            $id = if ($e -is [string]) { $e } else { [string](Get-Cfg $e 'id' (Get-Cfg $e 'repo' (Get-Cfg $e 'name' ''))) }
            return "$Module|$($It.Path -join '.')|$id"
        }
        default { return "$Module|$($It.Path -join '.')" }
    }
}

function Save-MenuSelection {
    param([string]$File, $State, [string[]]$Keys, $Config, $InstallChoice)
    $items = [ordered]@{}
    foreach ($k in $Keys) {
        foreach ($it in $State[$k].Items) {
            if ($it.Fixed) { continue }
            $items[(Get-ItemKey $k $it $Config)] = [ordered]@{ on = [bool]$it.On; value = $it.Value }
        }
    }
    $sec = [ordered]@{}; foreach ($k in $Keys) { $sec[$k] = [bool]$State[$k].On }
    $obj = [ordered]@{ saved = (Get-Date).ToString('s'); sections = $sec; items = $items }
    if ($InstallChoice) { $obj.installRoot = [string]$InstallChoice.Path }
    [IO.File]::WriteAllText($File, ($obj | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $false))
}

# Применяет сохранённый выбор к пунктам меню. Возвращает @{ Saved = дата; InstallRoot = путь или $null } или $null.
function Import-MenuSelection {
    param([string]$File, $State, [string[]]$Keys, $Config)
    if (-not (Test-Path $File)) { return $null }
    try { $j = Get-Content $File -Raw -Encoding UTF8 | ConvertFrom-Json } catch { return $null }
    foreach ($k in $Keys) {
        $p = if ($j.sections) { $j.sections.PSObject.Properties[$k] } else { $null }
        if ($p) { $State[$k].On = [bool]$p.Value }
        foreach ($it in $State[$k].Items) {
            if ($it.Fixed -or -not $j.items) { continue }
            $e = $j.items.PSObject.Properties[(Get-ItemKey $k $it $Config)]
            if (-not $e) { continue }   # пункт добавлен в config.json после сохранения — остаётся как есть
            if ($it.Kind -in @('choice', 'int', 'string')) { $it.Value = $e.Value.value }
            $it.On = [bool]$e.Value.on
        }
    }
    $root = $null
    if ($j.PSObject.Properties['installRoot']) { $root = [string]$j.installRoot }
    return @{ Saved = [datetime]$j.saved; InstallRoot = $root }
}

# ---------- Применение выбора к копии конфига ----------

function Get-CfgPath {
    param($Obj, [string[]]$Path)
    $o = $Obj
    foreach ($k in $Path) { if ($null -eq $o) { return $null }; $o = $o.PSObject.Properties[$k].Value }
    return $o
}

function Set-CfgPath {
    param($Obj, [string[]]$Path, $Value)
    $o = $Obj
    for ($i = 0; $i -lt $Path.Count - 1; $i++) { $o = $o.PSObject.Properties[$Path[$i]].Value }
    $o | Add-Member -NotePropertyName $Path[-1] -NotePropertyValue $Value -Force
}

function Copy-Config {
    param($Config)
    return ($Config | ConvertTo-Json -Depth 32 | ConvertFrom-Json)
}

function ConvertTo-SelectedConfig {
    param($Config, $Items)
    $clone = Copy-Config $Config
    $lists = [ordered]@{}
    foreach ($it in $Items) {
        switch ($it.Kind) {
            'bool'   { Set-CfgPath $clone $it.Path ([bool]$it.On) }
            'choice' { Set-CfgPath $clone $it.Path ([string]$it.Value) }
            'string' { Set-CfgPath $clone $it.Path $(if ($it.On) { [string]$it.Value } else { '' }) }
            'int'    { Set-CfgPath $clone $it.Path $(if ($it.On) { $it.Value } else { -1 }) }
            'app'    {
                $app = @(@($clone.apps.categories)[[int]$it.Path[2]].apps)[[int]$it.Path[3]]
                $app | Add-Member -NotePropertyName 'enabled' -NotePropertyValue ([bool]$it.On) -Force
            }
            'list'   {
                $k = $it.Path -join '/'
                if (-not $lists.Contains($k)) { $lists[$k] = @{ Path = $it.Path; Keep = New-Object System.Collections.Generic.List[int] } }
                if ($it.On) { $lists[$k].Keep.Add($it.Index) }
            }
        }
    }
    foreach ($l in $lists.Values) {
        $orig = @(Get-CfgPath $clone $l.Path)
        $new = New-Object System.Collections.Generic.List[object]
        foreach ($i in $l.Keep) {
            $e = $orig[$i]
            if ($e -isnot [string]) { $e | Add-Member -NotePropertyName 'enabled' -NotePropertyValue $true -Force }
            $new.Add($e)
        }
        Set-CfgPath $clone $l.Path ([object[]]$new.ToArray())
    }
    return $clone
}

# ---------- Консольный интерфейс: стрелки, пробел, Enter ----------

$script:TuiLastSize = ''

function Get-TuiSize {
    $w = 100; $h = 30
    try { $w = [Console]::WindowWidth; $h = [Console]::WindowHeight } catch {}
    if ($w -lt 40) { $w = 40 }
    if ($h -lt 12) { $h = 12 }
    return @{ W = $w; H = $h }
}

function Set-TuiCursor { param([bool]$Visible) try { [Console]::CursorVisible = $Visible } catch {} }

# Следующая отрисовка начнётся с очистки экрана (после вывода модулей и т.п.)
function Reset-TuiScreen { $script:TuiLastSize = '' }

# Строка экрана — набор кусков @(текст, цвет). Выделенная строка рисуется инверсией.
function New-TuiRow {
    param([object[]]$Segments = @(), [bool]$Selected = $false)
    return @{ Seg = $Segments; Sel = $Selected }
}

# Строка из одного куска текста
function New-TuiText {
    param([string]$Text = '', [string]$Color = 'Gray')
    return (New-TuiRow -Segments (, @($Text, $Color)))
}

# Кусок строки: @(текст, цвет) или @(текст, цвет, $true) — выделенный (инверсия только этого куска).
# Соседние куски одного вида выводятся одним Write-Host: в несколько колонок их много.
function Write-TuiRow {
    param($Row, [int]$Width)
    $used = 0; $buf = ''; $bufCol = $null; $bufSel = $false
    $flush = {
        if ($buf -eq '') { return }
        if ($bufSel) { Write-Host $buf -NoNewline -ForegroundColor Black -BackgroundColor Cyan }
        else         { Write-Host $buf -NoNewline -ForegroundColor $bufCol }
    }
    foreach ($s in $Row.Seg) {
        if ($used -ge $Width) { break }
        $t = [string]$s[0]
        if ($t -eq '') { continue }
        if ($used + $t.Length -gt $Width) { $t = $t.Substring(0, $Width - $used) }
        $sel = $Row.Sel -or ($s.Count -gt 2 -and $s[2])
        $col = if ($sel) { 'Black' } else { [string]$s[1] }
        if ($buf -ne '' -and ($sel -ne $bufSel -or $col -ne $bufCol)) { & $flush; $buf = '' }
        $buf += $t; $bufCol = $col; $bufSel = $sel
        $used += $t.Length
    }
    & $flush
    if ($used -lt $Width) {
        $pad = ' ' * ($Width - $used)
        if ($Row.Sel) { Write-Host $pad -NoNewline -BackgroundColor Cyan } else { Write-Host $pad -NoNewline }
    }
}

# Перерисовывает окно целиком поверх старого содержимого (без мерцания)
function Show-TuiScreen {
    param($Rows)
    $sz  = Get-TuiSize
    $key = "$($sz.W)x$($sz.H)"
    if ($script:TuiLastSize -ne $key) { Clear-Host; $script:TuiLastSize = $key }
    try { [Console]::SetCursorPosition(0, [Console]::WindowTop) } catch { Clear-Host }
    $n = $sz.H - 1
    for ($i = 0; $i -lt $n; $i++) {
        $row = if ($i -lt $Rows.Count) { $Rows[$i] } else { New-TuiRow }
        Write-TuiRow $row ($sz.W - 1)
        if ($i -lt $n - 1) { Write-Host '' }
    }
}

# Перенос текста по словам, не больше $MaxLines строк
function Split-TuiText {
    param([string]$Text, [int]$Width, [int]$MaxLines = 2)
    $out = New-Object System.Collections.Generic.List[string]
    $line = ''
    foreach ($w in ($Text -split ' ')) {
        if ($line -eq '') { $line = $w }
        elseif (($line.Length + 1 + $w.Length) -le $Width) { $line = "$line $w" }
        else { $out.Add($line); $line = $w }
    }
    if ($line -ne '') { $out.Add($line) }
    return @($out | Select-Object -First $MaxLines)
}

# ---------- Список с галочками внутри раздела ----------

function Set-ItemOn {
    param($It, [bool]$On)
    if ($It.Fixed) { return }
    switch ($It.Kind) {
        'choice' {
            if ($On) { if ($It.Value -eq '') { $It.Value = @($It.Options | Where-Object { $_ })[0] } }
            else     { $It.Value = '' }
            $It.On = ($It.Value -ne '')
        }
        'int'    { $It.Value = if ($On) { $It.Orig } else { -1 }; $It.On = $On }
        'string' { $It.Value = if ($On) { $It.Orig } else { '' }; $It.On = $On }
        default  { $It.On = $On }
    }
}

# Пункт с вариантами — шаг вперёд/назад по кругу; остальные — вкл/выкл
function Step-Item {
    param($It, [int]$Dir = 1)
    if ($It.Fixed) { return }
    if ($It.Kind -eq 'choice') {
        $n = $It.Options.Count
        $i = [array]::IndexOf([string[]]$It.Options, [string]$It.Value)
        $It.Value = $It.Options[(($i + $Dir) % $n + $n) % $n]
        $It.On = ($It.Value -ne '')
    } else { Set-ItemOn $It (-not $It.On) }
}

function Get-ItemValueText {
    param($It)
    switch ($It.Kind) {
        'choice' { if ($It.On) { return [string]$It.Value } else { return (Tr 'val.nochange') } }
        'int'    { if ($It.On) { return [string]$It.Value } else { return (Tr 'val.nochange') } }
        'string' { if ($It.Fixed) { return (Tr 'val.notset') } elseif ($It.On) { return [string]$It.Value } else { return (Tr 'val.nochange') } }
    }
    return $null
}

function Get-ItemHint {
    param($It)
    if ($It.Fixed) { return (Tr 'hint.fixed') }
    switch ($It.Kind) {
        'choice' {
            $opts = ($It.Options | ForEach-Object { if ($_) { $_ } else { (Tr 'val.nochange') } }) -join ' / '
            $h = Tr 'hint.choice' $opts
            if ($It.Note) { $h = "$($It.Note) $h" }
            return $h
        }
        'int'    { return (Tr 'hint.value' $It.Orig) }
        'string' { return (Tr 'hint.value' $It.Orig) }
    }
    if ($It.Note -and $It.Note -ne $It.Label) { return $It.Note }
    return ''
}

# Укоротить текст до $Width символов, обрезанное помечается «…»
function Format-TuiFit {
    param([string]$Text, [int]$Width)
    if ($Width -le 0) { return '' }
    if ($Text.Length -le $Width) { return $Text }
    if ($Width -eq 1) { return '…' }
    return $Text.Substring(0, $Width - 1) + '…'
}

# Пункты подряд одной группы: @{ Header = имя или $null; Idx = номера пунктов }
function Get-ChecklistGroups {
    param($Items)
    $groups = New-Object System.Collections.Generic.List[object]
    $g = $null; $last = $null
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $grp = [string]$Items[$i].Group
        if ($null -eq $g -or $grp -ne $last) {
            $h = $null
            if ($grp) { $h = $grp } elseif ($last) { $h = (Tr 'list.other') }
            $g = @{ Header = $h; Idx = New-Object System.Collections.Generic.List[int] }
            $groups.Add($g)
            $last = $grp
        }
        $g.Idx.Add($i)
    }
    return , $groups
}

# Раскладывает группы по колонкам высотой $Height (как в газете).
# Строка колонки: @{ K = 'h'; T = заголовок } | @{ K = 'i'; I = номер пункта } | @{ K = 'b' } (пустая).
# Группа целиком переносится в следующую колонку, если не влезает; делится, только если выше колонки.
# $Height -le 0 — одна колонка без ограничения высоты (прокрутка вверх-вниз).
function Get-ChecklistColumns {
    param($Groups, [int]$Height)
    $cols = New-Object System.Collections.Generic.List[object]
    $col  = New-Object System.Collections.Generic.List[object]
    $cols.Add($col)
    foreach ($g in $Groups) {
        $head = if ($g.Header) { 1 } else { 0 }
        $need = $head + $g.Idx.Count
        if ($Height -gt 0 -and $col.Count -gt 0) {
            $free = $Height - $col.Count - 1          # 1 — пустая строка между группами
            if ($need -gt $free -and ($need -le $Height -or $free -lt $head + 2)) {
                $col = New-Object System.Collections.Generic.List[object]; $cols.Add($col)
            } else { $col.Add(@{ K = 'b' }) }
        }
        if ($g.Header) { $col.Add(@{ K = 'h'; T = $g.Header }) }
        foreach ($i in $g.Idx) {
            if ($Height -gt 0 -and $col.Count -ge $Height) {
                $col = New-Object System.Collections.Generic.List[object]; $cols.Add($col)
                if ($g.Header) { $col.Add(@{ K = 'h'; T = $g.Header }) }
            }
            $col.Add(@{ K = 'i'; I = $i })
        }
    }
    return , $cols
}

# Ячейка колонки шириной ровно $Width; последний символ — промежуток до соседней колонки
function Get-ChecklistCell {
    param($Line, $Items, [int]$Width, [int]$Indent, [bool]$Selected)
    $segs = New-Object System.Collections.Generic.List[object]
    if ($null -eq $Line -or $Line.K -eq 'b') { $segs.Add(@((' ' * $Width), 'Gray')); return , $segs }
    if ($Line.K -eq 'h') {
        $t = Format-TuiFit ((' ' * [math]::Max(0, $Indent - 2)) + "── $($Line.T) ") ($Width - 1)
        $segs.Add(@($t.PadRight($Width), 'DarkCyan')); return , $segs
    }
    $It   = $Items[$Line.I]
    $mark = if ($It.Fixed) { '[-]' } elseif ($It.On) { '[x]' } else { '[ ]' }
    $mcol = if ($It.On -and -not $It.Fixed) { 'Green' } else { 'DarkGray' }
    $tcol = if ($It.Fixed) { 'DarkGray' } elseif ($It.On) { 'White' } else { 'Gray' }
    $vcol = if ($It.On -and -not $It.Fixed) { 'Yellow' } else { 'DarkGray' }
    $val  = Get-ItemValueText $It
    $vtxt = if ($null -ne $val) { ":  $val" } else { '' }
    $room = $Width - 1 - $Indent - 4                  # место под « название: значение»
    $vtxt = Format-TuiFit $vtxt ([math]::Max(0, $room - 4))
    $lbl  = Format-TuiFit ([string]$It.Label) ($room - $vtxt.Length)
    $body = 4 + $lbl.Length + $vtxt.Length
    $segs.Add(@((' ' * $Indent), 'Gray'))
    $segs.Add(@($mark, $mcol, $Selected))
    $segs.Add(@(" $lbl", $tcol, $Selected))
    if ($vtxt) { $segs.Add(@($vtxt, $vcol, $Selected)) }
    $pad = $Width - 1 - $Indent - $body
    if ($pad -gt 0) { $segs.Add(@((' ' * $pad), 'Gray', $Selected)) }
    $segs.Add(@(' ', 'Gray'))
    return , $segs
}

# Самое длинное значение пункта (": значение"), чтобы ширина колонки не прыгала при переключении
function Get-ItemValueMax {
    param($It)
    $vals = switch ($It.Kind) {
        'choice' { $It.Options | ForEach-Object { if ($_) { $_ } else { (Tr 'val.nochange') } } }
        'int'    { [string]$It.Orig, (Tr 'val.nochange') }
        'string' { [string]$It.Orig, (Tr 'val.nochange'), (Tr 'val.notset') }
        default  { @() }
    }
    $m = 0; foreach ($v in $vals) { if (([string]$v).Length -gt $m) { $m = ([string]$v).Length } }
    if ($It.Kind -in @('choice', 'int', 'string')) { return 3 + $m }
    return 0
}

# Ширина колонок: каждой — сколько нужно её содержимому. Если вместе не влезают в $Avail,
# самые широкие урезаются до общего предела (остальные не трогаются); лишнее место делится поровну.
function Get-ChecklistWidths {
    param($Cols, $Items, [int]$Indent, [int]$Avail)
    $nat = @(foreach ($col in $Cols) {
        $w = 0
        foreach ($ln in $col) {
            $n = if ($ln.K -eq 'h') { [math]::Max(0, $Indent - 2) + 4 + $ln.T.Length + 1 }
                 elseif ($ln.K -eq 'i') { $Indent + 4 + ([string]$Items[$ln.I].Label).Length + (Get-ItemValueMax $Items[$ln.I]) + 1 }
                 else { 0 }
            if ($n -gt $w) { $w = $n }
        }
        $w
    })
    $sum = ($nat | Measure-Object -Sum).Sum
    if ($sum -le $Avail) {
        $extra = [math]::Floor(($Avail - $sum) / $nat.Count)
        return @($nat | ForEach-Object { $_ + $extra })
    }
    # предел подбирается так, чтобы сумма min(нужно, предел) уложилась в $Avail
    $cap = [math]::Floor($Avail / $nat.Count)
    while ($true) {
        $next = $cap + 1
        $s = 0; foreach ($n in $nat) { $s += [math]::Min($n, $next) }
        if ($s -gt $Avail -or $next -gt ($nat | Measure-Object -Maximum).Maximum) { break }
        $cap = $next
    }
    return @($nat | ForEach-Object { [math]::Min($_, $cap) })
}

# Пункт в колонке $Col, ближайший к строке $Row; -1 — в колонке нет пунктов
function Find-ChecklistItem {
    param($Col, [int]$Row)
    $best = -1; $dist = [int]::MaxValue
    for ($r = 0; $r -lt $Col.Count; $r++) {
        if ($Col[$r].K -ne 'i') { continue }
        $d = [math]::Abs($r - $Row)
        if ($d -lt $dist) { $dist = $d; $best = $Col[$r].I }
    }
    return $best
}

# Редактирует отметки в $Items на месте. Enter или Esc — вернуться.
# Если пункты не влезают в окно по высоте, они раскладываются в несколько колонок;
# колонки, которые не влезли по ширине, листаются стрелками ←→.
function Show-Checklist {
    param([string]$Title, $Items)
    if ($Items.Count -eq 0) { return }
    $groups = Get-ChecklistGroups $Items
    $cur = 0; $top = 0; $left = 0; $layoutKey = ''
    $minColW = 26

    Set-TuiCursor $false
    while ($true) {
        $sz    = Get-TuiSize
        $bodyH = [math]::Max(3, $sz.H - 1 - 5)
        $key   = "$($sz.W)x$($sz.H)"
        if ($key -ne $layoutKey) {
            # раскладка пересчитывается только при изменении размера окна
            $layoutKey = $key
            $maxCols = [math]::Max(1, [math]::Floor(($sz.W - 1) / $minColW))
            $cols = Get-ChecklistColumns $groups $bodyH
            if ($cols.Count -le 1 -or $maxCols -le 1) {
                $multi = $false; $nVis = 1
                $cols = Get-ChecklistColumns $groups 0
                $indent = 4
            } else {
                $multi = $true; $nVis = [math]::Min($cols.Count, $maxCols)
                $indent = 2
            }
            $where = @{}
            for ($c = 0; $c -lt $cols.Count; $c++) {
                for ($r = 0; $r -lt $cols[$c].Count; $r++) {
                    $ln = $cols[$c][$r]
                    if ($ln.K -eq 'i') { $where[$ln.I] = @($c, $r) }
                }
            }
            $top = 0; $left = 0
        }

        $cc = $where[$cur][0]; $cr = $where[$cur][1]
        if ($multi) {
            if ($cc -lt $left) { $left = $cc }
            if ($cc -ge $left + $nVis) { $left = $cc - $nVis + 1 }
        } else {
            $lines = $cols[0]
            $first = if ($cr -gt 0 -and $lines[$cr - 1].K -eq 'h') { $cr - 1 } else { $cr }
            if ($first -lt $top) { $top = $first }
            if ($cr -ge $top + $bodyH) { $top = $cr - $bodyH + 1 }
        }
        $widths = if ($multi) {
            $vis = @(for ($v = 0; $v -lt $nVis; $v++) { , $cols[$left + $v] })
            Get-ChecklistWidths $vis $Items $indent ($sz.W - 1)
        } else { @($sz.W - 1) }

        $it  = $Items[$cur]
        $on  = @($Items | Where-Object { $_.On -and -not $_.Fixed }).Count
        $rows = New-Object System.Collections.Generic.List[object]
        $rows.Add((New-TuiRow -Segments @(@("  $Title", 'Cyan'), @("   $((Tr 'list.count' $on $Items.Count).Trim())", 'Gray'))))
        for ($r = 0; $r -lt $bodyH; $r++) {
            $segs = New-Object System.Collections.Generic.List[object]
            for ($v = 0; $v -lt $nVis; $v++) {
                $c = $left + $v
                $line = $null
                if ($c -lt $cols.Count -and ($top + $r) -lt $cols[$c].Count) { $line = $cols[$c][$top + $r] }
                $sel = ($null -ne $line -and $line.K -eq 'i' -and $line.I -eq $cur)
                foreach ($s in (Get-ChecklistCell $line $Items $widths[$v] $indent $sel)) { $segs.Add($s) }
            }
            $rows.Add((New-TuiRow -Segments $segs.ToArray()))
        }
        # что ещё есть за краем экрана
        if ($multi) {
            $l = if ($left -gt 0) { (Tr 'list.left') } else { '' }
            $rt = if ($left + $nVis -lt $cols.Count) { (Tr 'list.right' ($left + 1) ($left + $nVis) $cols.Count) } else { '' }
            $gap = [math]::Max(1, $sz.W - 1 - $l.Length - $rt.Length - 2)
            $rows.Add((New-TuiText ($l + (' ' * $gap) + $rt) 'DarkGray'))
        } else {
            $u = if ($top -gt 0) { (Tr 'list.up') } else { '' }
            $d = if ($top + $bodyH -lt $cols[0].Count) { (Tr 'list.down') } else { '' }
            $rows.Add((New-TuiText ($u + $d) 'DarkGray'))
        }
        # подсказка; если название в колонке обрезано — сначала полное название
        $hintText = if ($multi -and $it.Kind -eq 'choice' -and -not $it.Fixed) {
            $opts = ($it.Options | ForEach-Object { if ($_) { $_ } else { (Tr 'val.nochange') } }) -join ' / '
            $h = Tr 'hint.choice.cols' $opts
            if ($it.Note) { "$($it.Note) $h" } else { $h }
        } else { Get-ItemHint $it }
        $val = Get-ItemValueText $it
        $full = $indent + 4 + ([string]$it.Label).Length + $(if ($null -ne $val) { 3 + ([string]$val).Length } else { 0 })
        if ($full -gt $widths[$cc - $left] - 1) { $hintText = if ($hintText) { "$($it.Label) — $hintText" } else { [string]$it.Label } }
        $hint = @(Split-TuiText $hintText ($sz.W - 6) 2)
        for ($h = 0; $h -lt 2; $h++) { $rows.Add((New-TuiText $(if ($h -lt $hint.Count) { "  $($hint[$h])" } else { '' }) 'DarkGray')) }
        $rows.Add((New-TuiText $(if ($multi) { (Tr 'list.keys.cols') } else { (Tr 'list.keys') }) 'DarkYellow'))
        Show-TuiScreen $rows

        $k = [Console]::ReadKey($true)
        switch ($k.Key) {
            'UpArrow'    { if ($cur -gt 0) { $cur-- } }
            'DownArrow'  { if ($cur -lt $Items.Count - 1) { $cur++ } }
            'LeftArrow'  {
                if ($multi) { for ($c = $cc - 1; $c -ge 0; $c--) { $n = Find-ChecklistItem $cols[$c] $cr; if ($n -ge 0) { $cur = $n; break } } }
                elseif ($it.Kind -eq 'choice') { Step-Item $it -1 }
            }
            'RightArrow' {
                if ($multi) { for ($c = $cc + 1; $c -lt $cols.Count; $c++) { $n = Find-ChecklistItem $cols[$c] $cr; if ($n -ge 0) { $cur = $n; break } } }
                elseif ($it.Kind -eq 'choice') { Step-Item $it 1 }
            }
            'PageUp'     {
                if ($multi) { $c = [math]::Max(0, $cc - $nVis); $n = Find-ChecklistItem $cols[$c] $cr; if ($n -ge 0) { $cur = $n } }
                else { $cur = [math]::Max(0, $cur - $bodyH) }
            }
            'PageDown'   {
                if ($multi) { $c = [math]::Min($cols.Count - 1, $cc + $nVis); $n = Find-ChecklistItem $cols[$c] $cr; if ($n -ge 0) { $cur = $n } }
                else { $cur = [math]::Min($Items.Count - 1, $cur + $bodyH) }
            }
            'Home'       { $cur = 0 }
            'End'        { $cur = $Items.Count - 1 }
            'Spacebar'   { Step-Item $it 1 }
            'A'          { foreach ($x in $Items) { Set-ItemOn $x $true } }
            'N'          { foreach ($x in $Items) { Set-ItemOn $x $false } }
            'I'          { foreach ($x in $Items) { Set-ItemOn $x (-not $x.On) } }
            'Enter'      { return }
            'Escape'     { return }
        }
    }
}
