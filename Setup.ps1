<#
.SYNOPSIS
    WindowsDoProgram — настройка Windows после переустановки.

.DESCRIPTION
    Читает config.json и применяет выбранные модули:
      apps     — установка программ через winget
      privacy  — приватность и телеметрия
      debloat  — удаление встроенных приложений
      explorer — Проводник, панель задач, внешний вид
      theme    — курсоры и тема EJECT из папки WatchThisFolder
      system   — питание, системные параметры
    Отдельно: диагностика сети (пинг, скачки) с исправлениями и замером «до и после».

.EXAMPLE
    .\Setup.ps1                       # интерактивное меню
    .\Setup.ps1 -All                  # всё из config.json без вопросов
    .\Setup.ps1 -Modules privacy,explorer
    .\Setup.ps1 -All -DryRun          # только показать, что будет сделано
    .\Setup.ps1 -Lang en              # меню на английском / English menu
    .\Setup.ps1 -NetCheck             # диагностика сети
#>
[CmdletBinding()]
param(
    [switch]$All,
    [ValidateSet('apps', 'privacy', 'debloat', 'explorer', 'theme', 'system')]
    [string[]]$Modules,
    [string]$ConfigPath,
    [switch]$NoRestorePoint,
    [switch]$DryRun,
    [ValidateSet('auto', 'ru', 'en')]
    [string]$Lang,
    [switch]$NetCheck
)

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

# ---------- Самоповышение до администратора ----------
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Требуются права администратора. Перезапуск... / Administrator rights required. Restarting...' -ForegroundColor Yellow
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    foreach ($kv in $PSBoundParameters.GetEnumerator()) {
        if ($kv.Value -is [switch]) { if ($kv.Value) { $argList += "-$($kv.Key)" } }
        else { $argList += "-$($kv.Key)"; $argList += ($kv.Value -join ',') }
    }
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList
    exit
}

# ---------- Пути, лог ----------
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $Root
if (-not $ConfigPath) { $ConfigPath = Join-Path $Root 'config.json' }
$logDir = Join-Path $Root 'logs'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
$Global:WDP_LogFile = Join-Path $logDir ("setup_{0}.log" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
$Global:WDP_DryRun  = [bool]$DryRun
$Global:WDP_Root    = $Root

# ---------- Загрузка модулей ----------
Get-ChildItem -Path (Join-Path $Root 'modules') -Filter '*.ps1' | Sort-Object Name | ForEach-Object { . $_.FullName }

# ---------- Загрузка конфига (JSON с // комментариями) ----------
function Import-Config {
    param([string]$Path)
    if (-not (Test-Path $Path)) { throw "Файл конфигурации не найден: $Path" }
    $raw = Get-Content -Path $Path -Raw -Encoding UTF8
    # убираем // комментарии (целые строки и хвосты строк вне кавычек)
    $lines = $raw -split "`r?`n" | ForEach-Object {
        $line = $_
        if ($line.TrimStart().StartsWith('//')) { return '' }
        $inStr = $false; $cut = -1
        for ($i = 0; $i -lt $line.Length - 1; $i++) {
            $c = $line[$i]
            if ($c -eq '"' -and ($i -eq 0 -or $line[$i-1] -ne '\')) { $inStr = -not $inStr }
            elseif (-not $inStr -and $c -eq '/' -and $line[$i+1] -eq '/') { $cut = $i; break }
        }
        if ($cut -ge 0) { $line.Substring(0, $cut) } else { $line }
    }
    $json = $lines -join "`n"
    # убираем висящие запятые перед ] или }
    $json = [regex]::Replace($json, ',(\s*[\]\}])', '$1')
    try { return $json | ConvertFrom-Json }
    catch { throw "Ошибка разбора config.json: $($_.Exception.Message)" }
}

try { $Config = Import-Config -Path $ConfigPath }
catch { Write-Host $_.Exception.Message -ForegroundColor Red; Read-Host 'Нажмите Enter для выхода / Press Enter to exit'; exit 1 }

# ---------- Язык: -Lang > config.json "language" > язык Windows ----------
$Global:WDP_Lang = Resolve-Language $(if ($Lang) { $Lang } else { [string](Get-Cfg $Config 'language' 'auto') })

# ---------- Карта модулей ----------
$ModuleMap = [ordered]@{
    apps     = @{ TitleKey = 'mod.apps';                            Action = { param($c) Invoke-AppsModule     -Config $c } }
    privacy  = @{ TitleKey = 'mod.privacy';                         Action = { param($c) Invoke-PrivacyModule  -Config $c } }
    debloat  = @{ TitleKey = 'mod.debloat';                         Action = { param($c) Invoke-DebloatModule  -Config $c } }
    explorer = @{ TitleKey = 'mod.explorer';                        Action = { param($c) Invoke-ExplorerModule -Config $c } }
    theme    = @{ TitleKey = 'mod.theme';                           Action = { param($c) Invoke-ThemeModule    -Config $c } }
    system   = @{ TitleKey = 'mod.system';                          Action = { param($c) Invoke-SystemModule   -Config $c } }
}

# Название раздела на текущем языке
function Get-ModuleTitle {
    param([string]$Key)
    $m = $ModuleMap[$Key]
    if ($m.TitleKey) { return (Tr $m.TitleKey) }
    return $m.Title
}

function Invoke-Modules {
    param([string[]]$Names, $Cfg)
    if ($null -eq $Cfg) { $Cfg = $Config }   # без выбора в меню — всё по config.json
    $start = Get-Date
    $mode = if ($Global:WDP_DryRun) { ' [DRY RUN]' } else { '' }
    Write-Log (Tr 'run.start' $ConfigPath $Global:WDP_LogFile $mode)

    if (-not $NoRestorePoint -and (Get-Cfg $Config 'createRestorePoint' $true)) {
        Invoke-Step (Tr 'run.restore') { New-RestorePointSafe }
    }

    $Global:WDP_Tally = [ordered]@{}
    foreach ($n in $Names) {
        $m = $ModuleMap[$n]
        $Global:WDP_Tally[$n] = @{ Ok = 0; Dry = 0; Warn = 0; Err = 0; Msgs = (New-Object System.Collections.Generic.List[string]) }
        $Global:WDP_TallyKey = $n
        Write-Host ''
        Write-Host ('=' * 64) -ForegroundColor DarkCyan
        Write-Host ("  {0}" -f (Get-ModuleTitle $n)) -ForegroundColor White
        Write-Host ('=' * 64) -ForegroundColor DarkCyan
        try { & $m.Action $Cfg }
        catch { Write-Log (Tr 'run.moderror' $n $_.Exception.Message) 'ERROR' }
    }
    $Global:WDP_TallyKey = $null

    if ($Names -contains 'explorer' -or $Names -contains 'privacy' -or $Names -contains 'theme') { Restart-Explorer }

    $elapsed = [int]((Get-Date) - $start).TotalSeconds
    Write-Host ''
    Write-Log (Tr 'run.done' $elapsed) 'OK'
    if ($Global:WDP_RebootRequired) {
        Write-Log (Tr 'run.reboot') 'WARN'
    }
    Show-RunSummary
}

# Короткий итог: по разделу — сколько сделано, предупреждений и ошибок; затем сами ошибки
function Show-RunSummary {
    $t = $Global:WDP_Tally
    if (-not $t -or $t.Count -eq 0) { return }
    $dry = [bool]$Global:WDP_DryRun
    Write-Host ''
    Write-Host ('=' * 64) -ForegroundColor DarkCyan
    Write-Host (NL '  Итог' '  Summary') -ForegroundColor White
    Write-Host ('=' * 64) -ForegroundColor DarkCyan
    Write-Host ('  {0,-40} {1,8} {2,8} {3,8}' -f '', $(if ($dry) { (NL 'показано' 'shown') } else { (NL 'сделано' 'done') }), (NL 'предупр.' 'warnings'), (NL 'ошибки' 'errors')) -ForegroundColor DarkGray
    foreach ($k in $t.Keys) {
        $x = $t[$k]
        $col = if ($x.Err) { 'Red' } elseif ($x.Warn) { 'Yellow' } else { 'Green' }
        $done = if ($dry) { $x.Dry } else { $x.Ok }
        Write-Host ('  {0,-40} {1,8} {2,8} {3,8}' -f (Get-ModuleTitle $k), $done, $x.Warn, $x.Err) -ForegroundColor $col
    }
    $msgs = @(foreach ($k in $t.Keys) { foreach ($m in $t[$k].Msgs) { "  $m" } })
    if ($msgs.Count) {
        Write-Host ''
        Write-Host (NL '  Что пошло не так (! предупреждение, x ошибка):' '  What went wrong (! warning, x error):') -ForegroundColor Yellow
        $w = [math]::Max(40, (Get-TuiSize).W - 4)
        foreach ($m in ($msgs | Select-Object -First 15)) { Write-Host $(if ($m.Length -gt $w) { $m.Substring(0, $w - 1) + '…' } else { $m }) -ForegroundColor Gray }
        if ($msgs.Count -gt 15) { Write-Host ((NL '  …и ещё {0} — в полном логе.' '  …and {0} more — see the full log.') -f ($msgs.Count - 15)) -ForegroundColor DarkGray }
    } else {
        Write-Host ''
        Write-Host (NL '  Всё прошло без ошибок.' '  Everything went without errors.') -ForegroundColor Green
    }
    Write-Host ''
    if ($Global:WDP_RebootRequired) { Write-Host (NL '  Перезагрузка: НУЖНА (UltraUXThemePatcher).' '  Reboot: REQUIRED (UltraUXThemePatcher).') -ForegroundColor Yellow }
    else { Write-Host (NL '  Перезагрузка: не обязательна, но часть настроек применится только после неё.' '  Reboot: not required, though some settings apply only after one.') -ForegroundColor Gray }
    $Global:WDP_Tally = $null
}

# ---------- Режим без меню ----------
if ($NetCheck) {
    Invoke-NetworkCheck -Config $Config
    Write-Host ''; Write-Host (Tr 'after.key') -ForegroundColor Yellow; [void][Console]::ReadKey($true)
    exit 0
}
if ($All)     { Invoke-Modules -Names @($ModuleMap.Keys); exit 0 }
if ($Modules) { Invoke-Modules -Names $Modules;           exit 0 }

# ---------- Интерактивное меню ----------
$Global:WDP_Interactive = $true   # модули могут задавать вопросы (например, папку установки)

$keys  = @($ModuleMap.Keys)
$State = @{}
# menuPreselect: false (по умолчанию) — разделы включены, но галочек внутри нет, отмечаете сами
$preselect = [bool](Get-Cfg $Config 'menuPreselect' $false)
foreach ($k in $keys) {
    $State[$k] = @{
        On    = [bool](Get-Cfg (Get-Cfg $Config $k) 'enabled' $true)
        Items = @(Get-ModuleItems -Module $k -Config $Config)
    }
    # у раздела может быть свой menuPreselect (debloat: рекомендуемое сразу отмечено)
    $pre = [bool](Get-Cfg (Get-Cfg $Config $k) 'menuPreselect' $preselect)
    if (-not $pre) { foreach ($it in $State[$k].Items) { Set-ItemOn $it $false } }
    # пункты группы «По желанию» при запуске меню не отмечены никогда
    foreach ($it in $State[$k].Items) { if ($it.Optional) { Set-ItemOn $it $false } }
}

# Смена языка: пересобрать пункты (подписи и группы), сохранив отметки
function Update-MenuLanguage {
    foreach ($k in $keys) {
        $old = @{}; foreach ($it in $State[$k].Items) { $old["$($it.Path -join '/')#$($it.Index)"] = $it }
        $new = @(Get-ModuleItems -Module $k -Config $Config)
        foreach ($it in $new) {
            $o = $old["$($it.Path -join '/')#$($it.Index)"]
            if ($o) { $it.On = $o.On; $it.Value = $o.Value }
        }
        $State[$k].Items = $new
    }
}

function Switch-MenuLanguage {
    $Global:WDP_Lang = if ($Global:WDP_Lang -eq 'ru') { 'en' } else { 'ru' }
    Update-MenuLanguage
}

$Entries = @()
foreach ($k in $keys) { $Entries += @{ Type = 'module'; Key = $k } }
$Entries += @{ Type = 'lang' }
$Entries += @{ Type = 'dry' }
$Entries += @{ Type = 'run' }
$Entries += @{ Type = 'save' }
$Entries += @{ Type = 'upgrade' }
$Entries += @{ Type = 'backup' }
$Entries += @{ Type = 'net' }
$Entries += @{ Type = 'exit' }

# Папка для программ: выбирается при открытии раздела «Установка программ» или при запуске
$script:InstallChoice = $null   # @{ Path; Note }, Path = '' — стандартная папка

# Сохранённый выбор (пункт «Сохранить выбор»): отметки во всех разделах и папка для программ
$SelectionFile = Join-Path $Root 'selection.json'
$script:SelectionSaved = $null
$sel = Import-MenuSelection -File $SelectionFile -State $State -Keys $keys -Config $Config
if ($sel) {
    $script:SelectionSaved = $sel.Saved
    if ($null -ne $sel.InstallRoot) { $script:InstallChoice = @{ Path = $sel.InstallRoot; Note = (NL 'сохранённый выбор' 'saved choice') } }
}

function Get-InstallChoiceText {
    $p = [string]$script:InstallChoice.Path
    if ($p) { return $p } else { return $(if ($env:ProgramFiles) { $env:ProgramFiles } else { 'C:\Program Files' }) }
}

# Показывает выбор диска. Возвращает выбранное или $null (Esc).
function Select-InstallRoot {
    if ($script:InstallChoice) { $sugg = $script:InstallChoice; $mark = Tr 'pick.current' }
    else {
        $sugg = $null; $mark = Tr 'pick.recommended'
        $spec = @(Get-Cfg (Get-Cfg $Config 'apps') 'installRoot' @())
        if ($spec.Count -gt 0) { $sugg = Resolve-InstallRoot -Spec $spec }
    }
    $pick = Show-InstallRootPicker -Suggested $sugg -Mark $mark
    if ($null -ne $pick) { $script:InstallChoice = $pick }
    return $pick
}

function Get-ModuleSummary {
    param([string]$Key)
    $s = $State[$Key]
    if (-not $s.On) { return (Tr 'menu.off') }
    if ($s.Items.Count -eq 0) { return '' }
    $on = @($s.Items | Where-Object { $_.On -and -not $_.Fixed }).Count
    $text = Tr 'menu.count' $on $s.Items.Count
    if ($Key -eq 'apps' -and $script:InstallChoice) { $text += "  → $(Get-InstallChoiceText)" }
    return $text
}

function Get-EntryHint {
    param($E)
    switch ($E.Type) {
        'module' {
            if ($E.Key -eq 'apps') { return (Tr 'hint.apps') }
            return (Tr 'hint.module') }
        'lang'   { return (Tr 'hint.lang') }
        'dry'    { return (Tr 'hint.dry') }
        'run'    { return (Tr 'hint.run') }
        'save'    { return (Tr 'hint.save') }
        'upgrade' { return (Tr 'hint.upgrade') }
        'backup'  { return (Tr 'hint.backup') }
        'net'    { return (Tr 'hint.net') }
        'exit'   { return (Tr 'hint.exit') }
    }
}

# Раздел будет выполнен: включён и внутри что-то отмечено (или пунктов нет вовсе)
function Test-SectionActive {
    param([string]$Key)
    $s = $State[$Key]
    if (-not $s.On) { return $false }
    if ($s.Items.Count -eq 0) { return $true }
    return (@($s.Items | Where-Object { $_.On -and -not $_.Fixed }).Count -gt 0)
}

function Get-MenuRows {
    param([int]$Cur)
    $sz   = Get-TuiSize
    $rows = New-Object System.Collections.Generic.List[object]
    $rows.Add((New-TuiText (Tr 'menu.title') 'Cyan'))
    $rows.Add((New-TuiText (Tr 'menu.subtitle') 'DarkGray'))
    $rows.Add((New-TuiRow))
    for ($i = 0; $i -lt $Entries.Count; $i++) {
        $e   = $Entries[$i]
        $sel = ($i -eq $Cur)
        switch ($e.Type) {
            'module' {
                $on   = $State[$e.Key].On
                $mark = if ($on) { '[x]' } else { '[ ]' }
                $seg  = @(@('    ', 'Gray'), @($mark, $(if ($on) { 'Green' } else { 'DarkGray' })),
                          @((' ' + (Get-ModuleTitle $e.Key)).PadRight(42), $(if ($on) { 'White' } else { 'Gray' })),
                          @((Get-ModuleSummary $e.Key), 'DarkGray'))
                $rows.Add((New-TuiRow -Segments $seg -Selected $sel))
            }
            'lang' {
                $rows.Add((New-TuiRow))
                $seg = @(@('       ', 'Gray'), @((Tr 'menu.lang'), 'Gray'), @("< $(Tr 'menu.lang.name') >", 'Yellow'))
                $rows.Add((New-TuiRow -Segments $seg -Selected $sel))
            }
            'dry' {
                $d = $Global:WDP_DryRun
                $seg = @(@('    ', 'Gray'), @($(if ($d) { '[x]' } else { '[ ]' }), $(if ($d) { 'Magenta' } else { 'DarkGray' })),
                         @((Tr 'menu.dry'), $(if ($d) { 'Magenta' } else { 'Gray' })))
                $rows.Add((New-TuiRow -Segments $seg -Selected $sel))
                $rows.Add((New-TuiRow))
            }
            'run' {
                $n = @($keys | Where-Object { Test-SectionActive $_ }).Count
                $t = if ($Global:WDP_DryRun) { Tr 'menu.run.dry' $n } else { Tr 'menu.run' $n }
                $rows.Add((New-TuiRow -Segments (, @($t, $(if ($n) { 'Green' } else { 'DarkGray' }))) -Selected $sel))
            }
            'save' {
                $st = if ($script:SelectionSaved) { Tr 'menu.save.at' $script:SelectionSaved.ToString('dd.MM HH:mm') } else { Tr 'menu.save.none' }
                $rows.Add((New-TuiRow -Segments @(@((Tr 'menu.save').PadRight(49), 'Gray'), @($st, 'DarkGray')) -Selected $sel))
            }
            'upgrade' { $rows.Add((New-TuiRow -Segments (, @((Tr 'menu.upgrade'), 'Gray')) -Selected $sel)) }
            'backup'  { $rows.Add((New-TuiRow -Segments (, @((Tr 'menu.backup'), 'Gray')) -Selected $sel)) }
            'net'  { $rows.Add((New-TuiRow -Segments (, @((Tr 'menu.net'), 'Gray')) -Selected $sel)) }
            'exit' { $rows.Add((New-TuiRow -Segments (, @((Tr 'menu.exit'), 'Gray')) -Selected $sel)) }
        }
    }
    $hint = @(Split-TuiText (Get-EntryHint $Entries[$Cur]) ($sz.W - 6) 2)
    $footer = 4
    while ($rows.Count -lt $sz.H - 1 - $footer) { $rows.Add((New-TuiRow)) }
    for ($h = 0; $h -lt 2; $h++) { $rows.Add((New-TuiText $(if ($h -lt $hint.Count) { "  $($hint[$h])" } else { '' }) 'DarkGray')) }
    $rows.Add((New-TuiRow))
    $rows.Add((New-TuiText (Tr 'menu.keys') 'DarkYellow'))
    return $rows
}

function Start-SelectedRun {
    # включённые разделы, где ничего не отмечено, пропускаются
    $names = @($keys | Where-Object { Test-SectionActive $_ })
    if ($names.Count -eq 0) { return }

    # Конфиг с учётом отметок
    $cfg = Copy-Config $Config
    foreach ($n in $names) {
        if ($State[$n].Items.Count -gt 0) { $cfg = ConvertTo-SelectedConfig -Config $cfg -Items $State[$n].Items }
        Set-CfgPath $cfg @($n, 'enabled') $true   # раздел выбран явно — выполняем, даже если выключен в конфиге
    }

    # Папка для программ — спрашиваем до начала установки
    $rootText = $null
    if ($names -contains 'apps') {
        # не выбрали, открывая раздел, — спрашиваем сейчас
        if ($null -eq $script:InstallChoice -and $null -eq (Select-InstallRoot)) { return }   # Esc — назад в меню
        $p = [string]$script:InstallChoice.Path
        Set-CfgPath $cfg @('apps', 'installRoot') ([object[]]$(if ($p) { @($p) } else { @() }))
        $rootText = (Get-InstallChoiceText) + '\' + (Tr 'app.placeholder')
    }

    # Подтверждение
    $rows = New-Object System.Collections.Generic.List[object]
    $rows.Add((New-TuiText (Tr 'confirm.title') 'Cyan'))
    $rows.Add((New-TuiRow))
    foreach ($n in $names) {
        $sum = Get-ModuleSummary $n
        $rows.Add((New-TuiText ("    • {0}{1}" -f (Get-ModuleTitle $n), $(if ($sum) { "  ($sum)" } else { '' })) 'White'))
    }
    $rows.Add((New-TuiRow))
    if ($rootText) { $rows.Add((New-TuiRow -Segments @(@((Tr 'confirm.root'), 'Gray'), @($rootText, 'Yellow')))); $rows.Add((New-TuiRow)) }
    if ($Global:WDP_DryRun) { $rows.Add((New-TuiText (Tr 'confirm.dry') 'Magenta')) }
    $rows.Add((New-TuiText (Tr 'confirm.keys') 'Yellow'))
    Show-TuiScreen $rows
    while ($true) {
        $k = [Console]::ReadKey($true).Key
        if ($k -eq 'Escape') { return }
        if ($k -eq 'Enter')  { break }
    }

    Set-TuiCursor $true
    Clear-Host
    Invoke-Modules -Names $names -Cfg $cfg
    Write-Host ''
    Write-Host (Tr 'after.log' $Global:WDP_LogFile) -ForegroundColor DarkGray
    Write-Host (Tr 'after.key') -ForegroundColor Yellow
    [void][Console]::ReadKey($true)
    Reset-TuiScreen
    Set-TuiCursor $false
}

$cur = 0
Set-TuiCursor $false
try {
    while ($true) {
        Show-TuiScreen (Get-MenuRows $cur)
        $e = $Entries[$cur]
        switch ([Console]::ReadKey($true).Key) {
            'UpArrow'   { if ($cur -gt 0) { $cur-- } }
            'DownArrow' { if ($cur -lt $Entries.Count - 1) { $cur++ } }
            'Home'      { $cur = 0 }
            'End'       { $cur = $Entries.Count - 1 }
            'Escape'    { return }
            'Delete'    {
                if ($e.Type -eq 'save' -and (Test-Path $SelectionFile)) { Remove-Item $SelectionFile -Force -ErrorAction SilentlyContinue; $script:SelectionSaved = $null }
            }
            'Spacebar'  {
                # только включает/выключает раздел; галочки внутри не трогает
                if ($e.Type -eq 'module') { $State[$e.Key].On = -not $State[$e.Key].On }
                elseif ($e.Type -eq 'dry') { $Global:WDP_DryRun = -not $Global:WDP_DryRun }
                elseif ($e.Type -eq 'lang') { Switch-MenuLanguage }
            }
            'LeftArrow'  { if ($e.Type -eq 'lang') { Switch-MenuLanguage } }
            'RightArrow' { if ($e.Type -eq 'lang') { Switch-MenuLanguage } }
            'Enter' {
                switch ($e.Type) {
                    'module' {
                        $s = $State[$e.Key]
                        $title = Get-ModuleTitle $e.Key
                        # «Установка программ»: сначала выбрать диск, потом список программ (Esc — назад в меню)
                        $open = $true
                        if ($e.Key -eq 'apps') {
                            $open = ($null -ne (Select-InstallRoot))
                            if ($open) { $title = "$title  →  $(Get-InstallChoiceText)\$(Tr 'app.placeholder')" }
                        }
                        if ($open -and $s.Items.Count -gt 0) {
                            Show-Checklist -Title $title -Items $s.Items
                            # что-то отмечено внутри — раздел включается; ничего — остаётся как был
                            if (@($s.Items | Where-Object { $_.On -and -not $_.Fixed }).Count -gt 0) { $s.On = $true }
                        } elseif ($open) { $s.On = -not $s.On }
                    }
                    'dry'  { $Global:WDP_DryRun = -not $Global:WDP_DryRun }
                    'lang' { Switch-MenuLanguage }
                    'run'  { Start-SelectedRun }
                    'save' {
                        Save-MenuSelection -File $SelectionFile -State $State -Keys $keys -Config $Config -InstallChoice $script:InstallChoice
                        $script:SelectionSaved = Get-Date
                    }
                    'upgrade' {
                        Set-TuiCursor $true
                        Invoke-UpgradeAll -Config $Config
                        Write-Host ''; Write-Host (Tr 'after.key') -ForegroundColor Yellow
                        [void][Console]::ReadKey($true)
                        Reset-TuiScreen; Set-TuiCursor $false
                    }
                    'backup' {
                        Set-TuiCursor $true
                        Invoke-BackupMenu -Config $Config
                        Write-Host ''; Write-Host (Tr 'after.key') -ForegroundColor Yellow
                        [void][Console]::ReadKey($true)
                        Reset-TuiScreen; Set-TuiCursor $false
                    }
                    'net'  {
                        Set-TuiCursor $true
                        Invoke-NetworkCheck -Config $Config
                        Write-Host ''; Write-Host (Tr 'after.key') -ForegroundColor Yellow
                        [void][Console]::ReadKey($true)
                        Reset-TuiScreen; Set-TuiCursor $false
                    }
                    'exit' { return }
                }
            }
        }
    }
}
finally {
    Set-TuiCursor $true
    Clear-Host
}
