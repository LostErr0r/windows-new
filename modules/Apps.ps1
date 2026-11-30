# ============================================================
#  Apps.ps1 — установка программ по категориям (apps.categories)
#  Источники: winget, последний релиз GitHub, прямая ссылка, установщик с диска, вручную
# ============================================================

function Test-WingetInstalled {
    param([string]$Id, [string[]]$SourceArgs = @())
    $out = & winget list --id $Id -e --accept-source-agreements @SourceArgs 2>$null
    return ($LASTEXITCODE -eq 0 -and (($out -join "`n") -match [regex]::Escape($Id)))
}

# Проверка по «Установка и удаление программ» (DisplayName содержит $Pattern)
function Test-ProgramInstalled {
    param([string]$Pattern)
    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $hit = Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
           Where-Object { $_.DisplayName -and $_.DisplayName -like "*$Pattern*" } |
           Select-Object -First 1
    return [bool]$hit
}

# ---------- Программы из категорий ----------

$script:AppSources = @('winget', 'github', 'download', 'local', 'manual')

# Какой источник у программы: winget / github / download / local / manual
function Get-AppSource {
    param($App)
    foreach ($s in $script:AppSources) { if ($null -ne (Get-Cfg $App $s)) { return $s } }
    return $null
}

# Короткое описание источника — подсказка в меню
function Get-AppSourceText {
    param($App)
    switch (Get-AppSource $App) {
        'winget'   { return (Tr 'src.winget'   (Get-LocText (Get-Cfg $App 'winget'))) }
        'github'   { return (Tr 'src.github'   ([string](Get-Cfg (Get-Cfg $App 'github') 'repo' ''))) }
        'download' { return (Tr 'src.download' ([string](Get-Cfg (Get-Cfg $App 'download') 'url' ''))) }
        'local'    { return (Tr 'src.local'    ([string](Get-Cfg (Get-Cfg $App 'local') 'path' ''))) }
        'manual'   { return (Tr 'src.manual'   ([string](Get-Cfg $App 'manual'))) }
    }
    return ''
}

# Все включённые программы всех категорий: @{ App; Name; Source; Category }
function Get-SelectedApps {
    param($Cfg)
    $out = New-Object System.Collections.Generic.List[object]
    foreach ($cat in @(Get-Cfg $Cfg 'categories' @())) {
        $cname = Get-LocText (Get-Cfg $cat 'name' '')
        foreach ($app in @(Get-Cfg $cat 'apps' @())) {
            if (-not (Get-Cfg $app 'enabled' $true)) { continue }
            $src = Get-AppSource $app
            if (-not $src) { continue }
            $out.Add(@{ App = $app; Name = [string](Get-Cfg $app 'name' '?'); Source = $src; Category = $cname })
        }
    }
    return @($out.ToArray())
}

function Write-AppNote {
    param($App)
    $note = Get-LocText (Get-Cfg $App 'note')
    if ($note) { Write-Host ("      {0}" -f $note) -ForegroundColor Gray }
}

# ---------- Папка установки ----------

# Имя подпапки из названия программы: «Firefox (русский)» → «Firefox»
function Get-SafeFolderName {
    param([string]$Name, [string]$Fallback = 'App')
    $n = $Name -replace '\s*\([^)]*\)', ''          # убрать скобки с пояснениями
    $n = $n -replace '[\\/:*?"<>|]', ''             # недопустимые символы
    $n = ($n -replace '\s+', ' ').Trim().TrimEnd('.')
    if (-not $n) { $n = ($Fallback -split '\.')[-1] }
    return $n
}

# Самый свободный несистемный локальный диск → <диск>\Programs
function Find-AutoInstallRoot {
    $sys = $env:SystemDrive
    $d = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue |
         Where-Object { $_.DeviceID -ne $sys -and $_.FreeSpace -gt 0 } |
         Sort-Object FreeSpace -Descending | Select-Object -First 1
    if (-not $d) { return $null }
    return @{ Path = (Join-Path "$($d.DeviceID)\" 'Programs'); Note = (Tr 'root.auto' $d.DeviceID ([math]::Round($d.FreeSpace / 1GB))) }
}

# Перебирает варианты installRoot по порядку, возвращает @{Path; Note} или $null
function Resolve-InstallRoot {
    param($Spec)   # строка или список строк; "auto" — самый свободный несистемный диск
    $cands = @($Spec | ForEach-Object { [string]$_ } | Where-Object { $_ })
    foreach ($c in $cands) {
        if ($c -ieq 'auto') {
            $a = Find-AutoInstallRoot
            if ($a) { return $a }
            Write-Log (Tr 'root.auto.none') 'WARN'
            continue
        }
        $p = [Environment]::ExpandEnvironmentVariables($c)
        $drive = [IO.Path]::GetPathRoot($p)
        if ($drive -and (Test-Path $drive)) { return @{ Path = $p; Note = $c } }
        Write-Log (Tr 'root.nodrive' $p $drive) 'WARN'
    }
    return $null
}

# Выбор папки установки стрелками: <диск>\Programs для каждого диска (и системного тоже),
# стандартная папка C:\Program Files, свой путь.
# $Suggested — что подсветить (@{Path; Note}); $Mark — пометка у него.
# Возвращает @{ Path; Note } (Path = '' — стандартная папка) или $null, если нажат Esc.
function Show-InstallRootPicker {
    param($Suggested, [string]$Mark = '', [string]$FolderName = 'Programs')
    if (-not $Mark) { $Mark = Tr 'pick.recommended' }
    $sys   = $env:SystemDrive
    $disks = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue | Sort-Object DeviceID)
    $pf    = if ($env:ProgramFiles) { $env:ProgramFiles } else { "$sys\Program Files" }

    $opts = New-Object System.Collections.Generic.List[object]
    $addDisk = {
        param($d)
        $p     = Join-Path "$($d.DeviceID)\" $FolderName
        $label = if ($d.VolumeName) { " «$($d.VolumeName)»" } else { '' }
        $info  = Tr 'pick.disk' $d.DeviceID $label ([math]::Round($d.FreeSpace / 1GB)) ([math]::Round($d.Size / 1GB))
        if ($d.DeviceID -eq $sys) { $info += (Tr 'pick.system') }
        $opts.Add(@{ Path = $p; Info = $info; Note = (Tr 'pick.disknote' $d.DeviceID); Hint = (Tr 'pick.diskhint' $p $sys) })
    }
    # все несистемные диски — сколько бы их ни было
    foreach ($d in $disks | Where-Object { $_.DeviceID -ne $sys }) { & $addDisk $d }
    # системный диск: стандартная папка и отдельная папка Programs
    $opts.Add(@{ Path = ''; Info = (Tr 'pick.def.info' $sys); Note = (Tr 'pick.def.note'); Label = $pf; Hint = (Tr 'pick.def.hint' $sys $pf) })
    foreach ($d in $disks | Where-Object { $_.DeviceID -eq $sys }) { & $addDisk $d }
    # путь, которого нет среди вариантов (из config.json или введённый раньше, например E:\Soft)
    if ($Suggested -and $Suggested.Path -and -not ($opts | Where-Object { $_.Path -ieq $Suggested.Path })) {
        $opts.Insert(0, @{ Path = $Suggested.Path; Info = [string]$Suggested.Note; Note = $Suggested.Note; Hint = (Tr 'pick.sugg.hint' $Suggested.Path) })
    }
    $opts.Add(@{ Custom = $true; Label = (Tr 'pick.custom'); Info = ''; Hint = (Tr 'pick.custom.hint') })

    # подсветить предложенный вариант; без предложения — стандартную папку
    $want = if ($Suggested) { [string]$Suggested.Path } else { '' }
    $cur = 0
    for ($i = 0; $i -lt $opts.Count; $i++) { if (-not $opts[$i].Custom -and [string]$opts[$i].Path -ieq $want) { $cur = $i; break } }
    $rec = $cur
    $err = ''

    Reset-TuiScreen
    Set-TuiCursor $false
    while ($true) {
        $sz   = Get-TuiSize
        $rows = New-Object System.Collections.Generic.List[object]
        $rows.Add((New-TuiText (Tr 'pick.title') 'Cyan'))
        $rows.Add((New-TuiText (Tr 'pick.sub') 'DarkGray'))
        $rows.Add((New-TuiRow))
        $w = [math]::Max(18, (@($opts | ForEach-Object { $(if ($_.Label) { $_.Label } else { $_.Path }).Length }) | Measure-Object -Maximum).Maximum + 3)
        for ($i = 0; $i -lt $opts.Count; $i++) {
            $o = $opts[$i]
            $label = if ($o.Label) { $o.Label } else { $o.Path }
            $tail  = $o.Info + $(if ($i -eq $rec -and -not $o.Custom) { "   ($Mark)" } else { '' })
            if ($o.Custom) { $rows.Add((New-TuiRow)) }
            $seg = @(@('    ', 'Gray'), @($label.PadRight($w), 'White'), @($tail, 'DarkGray'))
            $rows.Add((New-TuiRow -Segments $seg -Selected ($i -eq $cur)))
        }
        $rows.Add((New-TuiRow))
        if ($err) { $rows.Add((New-TuiText "  $err" 'Red')) }
        $hint = @(Split-TuiText $opts[$cur].Hint ($sz.W - 6) 3)
        while ($rows.Count -lt $sz.H - 1 - 5) { $rows.Add((New-TuiRow)) }
        for ($h = 0; $h -lt 3; $h++) { $rows.Add((New-TuiText $(if ($h -lt $hint.Count) { "  $($hint[$h])" } else { '' }) 'DarkGray')) }
        $rows.Add((New-TuiRow))
        $rows.Add((New-TuiText (Tr 'pick.keys') 'DarkYellow'))
        Show-TuiScreen $rows

        switch ([Console]::ReadKey($true).Key) {
            'UpArrow'   { if ($cur -gt 0) { $cur-- }; $err = '' }
            'DownArrow' { if ($cur -lt $opts.Count - 1) { $cur++ }; $err = '' }
            'Escape'    { return $null }
            'Enter' {
                $o = $opts[$cur]
                if (-not $o.Custom) { return @{ Path = $o.Path; Note = $o.Note } }
                Set-TuiCursor $true
                Clear-Host
                Write-Host ''
                Write-Host (Tr 'pick.prompt') -ForegroundColor Cyan
                $ans = (Read-Host (Tr 'pick.prompt.label')).Trim().Trim('"')
                Set-TuiCursor $false
                Reset-TuiScreen
                if (-not $ans) { continue }
                $drive = $null; try { $drive = [IO.Path]::GetPathRoot($ans) } catch {}
                if ($drive -and [IO.Path]::IsPathRooted($ans) -and (Test-Path $drive)) { return @{ Path = $ans.TrimEnd('\'); Note = (Tr 'pick.typed') } }
                $err = Tr 'pick.bad' $ans
            }
        }
    }
}

# Готовит корневую папку установки. Возвращает путь или '' (ставить по умолчанию).
function Initialize-InstallRoot {
    param($Spec)
    $cands = @($Spec | ForEach-Object { [string]$_ } | Where-Object { $_ })
    # Из меню папка спрашивается заранее (Show-InstallRootPicker в Setup.ps1); здесь — только то, что в конфиге.
    if ($cands.Count -eq 0) { return '' }

    $r = Resolve-InstallRoot -Spec $cands
    if (-not $r) { Write-Log (Tr 'root.none') 'WARN'; return '' }

    $Root = $r.Path
    if (-not (Test-Path $Root)) {
        if (Test-DryRun) { Write-Log "mkdir $Root" 'DRY' }
        else { New-Item -ItemType Directory -Path $Root -Force | Out-Null }
    }
    Write-Log (Tr 'root.set' $Root $r.Note)
    Set-WingetInstallRoot -Root $Root
    return $Root
}

# Настройки winget: куда класть portable-пакеты и пакеты с обязательной папкой
function Set-WingetInstallRoot {
    param([string]$Root)
    $path     = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\LocalState\settings.json'
    $portable = Join-Path $Root '_portable'
    if (Test-DryRun) { Write-Log "winget settings: installBehavior → $Root, portable → $portable" 'DRY'; return }
    try {
        $obj = $null
        if (Test-Path $path) {
            $raw   = Get-Content -Path $path -Raw -Encoding UTF8
            $clean = ($raw -split "`r?`n" | Where-Object { -not $_.TrimStart().StartsWith('//') }) -join "`n"
            if ($clean.Trim()) { $obj = $clean | ConvertFrom-Json }
        }
        if (-not $obj) { $obj = [pscustomobject]@{ '$schema' = 'https://aka.ms/winget-settings.schema.json' } }
        $ib = Get-Cfg $obj 'installBehavior'
        if (-not $ib) { $ib = [pscustomobject]@{}; $obj | Add-Member -NotePropertyName 'installBehavior' -NotePropertyValue $ib -Force }
        $ib | Add-Member -NotePropertyName 'defaultInstallRoot'         -NotePropertyValue $Root     -Force
        $ib | Add-Member -NotePropertyName 'portablePackageUserRoot'    -NotePropertyValue $portable -Force
        $ib | Add-Member -NotePropertyName 'portablePackageMachineRoot' -NotePropertyValue $portable -Force
        $dir = Split-Path -Parent $path
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        [IO.File]::WriteAllText($path, ($obj | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
        Write-Log (Tr 'root.portable' $portable) 'OK'
    } catch { Write-Log (Tr 'root.wingetfail' $_.Exception.Message) 'WARN' }
}

# Папка для конкретной программы: location (абсолютный) > folder (внутри root) > имя программы
function Get-AppInstallLocation {
    param($Item, [string]$Name, [string]$Id, [string]$Root)
    if (-not $Root) { return '' }
    if (Get-Cfg $Item 'noLocation' $false) { return '' }
    $abs = [string](Get-Cfg $Item 'location' '')
    if ($abs) { return [Environment]::ExpandEnvironmentVariables($abs) }
    $folder = [string](Get-Cfg $Item 'folder' '')
    if ($folder) { return (Join-Path $Root $folder) }
    return (Join-Path $Root (Get-SafeFolderName -Name $Name -Fallback $Id))
}

# ---------- winget ----------

function Install-WingetApps {
    param([object[]]$Apps, [string]$Source = 'winget', [string]$InstallRoot = '')
    if ($Apps.Count -eq 0) { return }
    Write-Host ''
    Write-Log (Tr 'w.header' $Apps.Count) 'STEP'

    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Write-Log (Tr 'w.missing') 'ERROR'; return }

    # Источник пакетов. По умолчанию только 'winget': источник msstore на свежей Windows часто
    # падает с ошибкой сертификата (0x8A15005E) и валит вместе с собой каждую установку.
    $srcArgs = if ($Source) { @('--source', $Source) } else { @() }
    Invoke-Step (Tr 'w.update') {
        $upd = @('source', 'update'); if ($Source) { $upd += @('--name', $Source) }
        Invoke-External 'winget' $upd | Out-Null
    }

    $ok = 0; $skip = 0; $fail = 0
    foreach ($a in $Apps) {
        $item  = $a.App; $name = $a.Name
        $id    = Get-LocText (Get-Cfg $item 'winget')
        $extra = @(([string](Get-Cfg $item 'args' '')) -split '\s+' | Where-Object { $_ })
        if (-not $id) { continue }

        if (-not (Test-DryRun) -and (Test-WingetInstalled $id $srcArgs)) {
            Write-Log (Tr 'w.already' $name) 'OK'; $skip++; continue
        }

        $loc = Get-AppInstallLocation -Item $item -Name $name -Id $id -Root $InstallRoot
        $locArgs = if ($loc) { @('--location', $loc) } else { @() }

        Write-Log (Tr 'w.installing' $name $id) 'STEP'
        $wargs = @('install', '--id', $id, '-e', '--silent', '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity') + $srcArgs + $locArgs + $extra
        $code = Invoke-External 'winget' $wargs
        switch ($code) {
            0 {
                if ($loc -and -not (Test-DryRun)) {
                    if (Test-Path $loc) { Write-Log (Tr 'w.in' $name $loc) 'OK' } else { Write-Log (Tr 'w.indefault' $name) 'OK' }
                } else { Write-Log (Tr 'w.ok' $name) 'OK' }
                Write-AppNote $item
                $ok++
            }
            -1978335189 { Write-Log (Tr 'w.uptodate' $name) 'OK'; $skip++ }   # 0x8A15002B
            -1978335135 { Write-Log (Tr 'w.already' $name) 'OK'; $skip++ }    # 0x8A150061
            -1978335138 { Write-Log (Tr 'w.cert' $name) 'ERROR'; $fail++ }    # 0x8A15005E PINNED_CERTIFICATE_MISMATCH
            default     { Write-Log (Tr 'w.fail' $name $code ($code -band 0xFFFFFFFF)) 'ERROR'; $fail++ }
        }
    }
    Write-Log (Tr 'w.summary' $ok $skip $fail) $(if ($fail) { 'WARN' } else { 'OK' })
}

# ---------- Загрузки: последний релиз GitHub и прямые ссылки ----------

# {desktop} / {downloads} / {root} и переменные окружения в пути
function Expand-PathTokens {
    param([string]$Path, [string]$InstallRoot = '')
    $root = if ($InstallRoot) { $InstallRoot } elseif ($env:ProgramFiles) { $env:ProgramFiles } else { 'C:\Program Files' }
    $p = $Path.Replace('{desktop}', [Environment]::GetFolderPath('Desktop'))
    $p = $p.Replace('{downloads}', (Join-Path $env:USERPROFILE 'Downloads'))
    $p = $p.Replace('{root}', $root)
    return [Environment]::ExpandEnvironmentVariables($p)
}

# Имя архива без расширения: name-1.2.3.tar.gz → name-1.2.3
function Get-ArchiveBaseName {
    param([string]$FileName)
    return ($FileName -replace '(?i)\.(tar\.gz|tar\.xz|tar\.bz2|tgz|zip|rar|7z|tar)$', '')
}

# Чем распаковывать не-zip архивы, по порядку: UnRAR (WinRAR) → 7-Zip → встроенный tar.exe
function Get-ArchiveTools {
    $tools = New-Object System.Collections.Generic.List[object]
    $dirs  = @()
    $ap = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\WinRAR.exe' -ErrorAction SilentlyContinue
    if ($ap -and $ap.Path) { $dirs += $ap.Path }
    $dirs += "$env:ProgramFiles\WinRAR", "${env:ProgramFiles(x86)}\WinRAR"
    if ($Global:WDP_InstallRoot) { $dirs += (Join-Path $Global:WDP_InstallRoot 'WinRAR') }
    $unrar = $dirs | ForEach-Object { Join-Path $_ 'UnRAR.exe' } | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($unrar) { $tools.Add(@{ Name = 'WinRAR'; Exe = $unrar; Args = { param($a, $d) @('x', '-y', '-idq', $a, "$d\") } }) }

    $dirs = @()
    $sz = Get-ItemProperty 'HKLM:\SOFTWARE\7-Zip' -ErrorAction SilentlyContinue
    if ($sz -and $sz.Path) { $dirs += $sz.Path }
    $dirs += "$env:ProgramFiles\7-Zip", "${env:ProgramFiles(x86)}\7-Zip"
    if ($Global:WDP_InstallRoot) { $dirs += (Join-Path $Global:WDP_InstallRoot '7-Zip') }
    $7z = $dirs | ForEach-Object { Join-Path $_ '7z.exe' } | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($7z) { $tools.Add(@{ Name = '7-Zip'; Exe = $7z; Args = { param($a, $d) @('x', '-y', "-o$d", $a) } }) }

    $tar = Join-Path $env:SystemRoot 'System32\tar.exe'
    if (Test-Path $tar) { $tools.Add(@{ Name = (Tr 'u.tar'); Exe = $tar; Args = { param($a, $d) @('-xf', $a, '-C', $d) } }) }
    return $tools
}

# Распаковывает архив в $Dest. Если внутри одна папка — она и становится $Dest (без двойной вложенности).
function Expand-AnyArchive {
    param([string]$Archive, [string]$Dest)
    $stage = "$Dest.__unpack"
    $done = $false

    if ($Archive -match '(?i)\.zip$') {
        try {
            if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
            Expand-Archive -Path $Archive -DestinationPath $stage -Force -ErrorAction Stop
            $done = $true
        } catch { Write-Log "Expand-Archive: $($_.Exception.Message)" 'WARN' }
    }
    if (-not $done) {
        foreach ($t in (Get-ArchiveTools)) {
            if (Test-Path $stage) { Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue }
            New-Item -ItemType Directory -Path $stage -Force | Out-Null
            $targs = & $t.Args $Archive $stage
            & $t.Exe @targs 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0 -and (Get-ChildItem $stage -Force | Select-Object -First 1)) {
                Write-Log (Tr 'u.via' $t.Name)
                $done = $true; break
            }
            Write-Log (Tr 'u.next' $t.Name $LASTEXITCODE) 'WARN'
        }
    }
    if (-not $done) { Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue; return $false }

    $items = @(Get-ChildItem $stage -Force)
    if ($items.Count -eq 1 -and $items[0].PSIsContainer) {
        Move-Item -Path $items[0].FullName -Destination $Dest
        Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
    } else {
        Rename-Item -Path $stage -NewName (Split-Path -Leaf $Dest)
    }
    return $true
}

# Скачивает файл и при необходимости распаковывает.
# Возвращает @{ Ok; Path; Fresh }: Path — распакованная папка или скачанный файл,
# Fresh = $false, если всё уже было на диске (тогда ничего не качается).
function Save-AppFile {
    param([string]$Name, [string]$Url, [string]$FileName, [string]$Dest, [string]$Target,
          [bool]$Extract, [bool]$Keep, [string]$Info)
    $file = Join-Path $Dest $FileName
    if (-not $Target) { $Target = Join-Path $Dest (Get-ArchiveBaseName $FileName) }
    Write-Log (Tr 'd.info' $Name $Info $Dest)

    $have = if ($Extract) { $Target } else { $file }
    if (Test-Path $have) { Write-Log (Tr 'd.have' $Name $have) 'OK'; return @{ Ok = $true; Path = $have; Fresh = $false } }

    if (Test-DryRun) {
        Write-Log "download $Url → $file" 'DRY'
        if ($Extract) { Write-Log "extract → $Target" 'DRY' }
        return @{ Ok = $true; Path = $have; Fresh = $true }
    }
    try {
        if (-not (Test-Path $Dest)) { New-Item -ItemType Directory -Path $Dest -Force | Out-Null }
        Invoke-WebRequest -Uri $Url -OutFile $file -Headers @{ 'User-Agent' = 'WindowsDoProgram' } -UseBasicParsing -ErrorAction Stop
    } catch {
        Remove-Item $file -Force -ErrorAction SilentlyContinue   # недокачанный файл не должен считаться готовым
        Write-Log (Tr 'd.fail' $Name $_.Exception.Message) 'ERROR'; return @{ Ok = $false }
    }
    Write-Log (Tr 'd.ok' $file) 'OK'

    if ($Extract) {
        if (Expand-AnyArchive -Archive $file -Dest $Target) {
            Write-Log (Tr 'd.extracted' $Name $Target) 'OK'
            if (-not $Keep) { Remove-Item $file -Force -ErrorAction SilentlyContinue }
        } else { Write-Log (Tr 'd.extractfail' $Name $file) 'WARN'; return @{ Ok = $false } }
    }
    return @{ Ok = $true; Path = $have; Fresh = $true }
}

# Уже установлено? detect — часть названия в «Установка и удаление программ» или путь к файлу
function Test-AppDetected {
    param([string]$Detect)
    if (-not $Detect) { return $false }
    if ($Detect -match '[\\/]') { return (Test-Path ([Environment]::ExpandEnvironmentVariables($Detect))) }
    return (Test-ProgramInstalled $Detect)
}

# Запускает скачанный установщик. $Run: $true — сам скачанный файл; маска ("*.exe") — файл в распакованной папке.
# Без args установщик открывается обычным окном, скрипт ждёт, пока его закроют.
function Invoke-DownloadedInstaller {
    param([string]$Name, [string]$Path, $Run, [string]$RunArgs)
    $exe = $Path
    if ($Run -is [string] -and (Test-DryRun) -and -not (Test-Path $Path)) { $exe = Join-Path $Path $Run }
    elseif ($Run -is [string] -and (Test-Path $Path -PathType Container)) {
        $exe = Get-ChildItem -Path $Path -Filter $Run -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
        if (-not $exe) { Write-Log (Tr 'r.notfound' $Name $Path $Run) 'ERROR'; return $false }
    }
    $iargs = @($RunArgs -split '\s+' | Where-Object { $_ })
    $isMsi = $exe -like '*.msi'
    if ($isMsi) {
        $iargs = @('/i', ('"{0}"' -f $exe)) + $iargs
        $exe = Join-Path $env:SystemRoot 'System32\msiexec.exe'
    }
    if (Test-DryRun) { Write-Log "run  $exe $($iargs -join ' ')" 'DRY'; return $true }
    Write-Log (Tr 'r.run' $Name) 'STEP'
    Write-Log "run  $exe $($iargs -join ' ')"
    $p = if ($iargs.Count) { Start-Process -FilePath $exe -ArgumentList $iargs -Wait -PassThru } else { Start-Process -FilePath $exe -Wait -PassThru }
    if ($p.ExitCode -eq 0 -or ($isMsi -and $p.ExitCode -in 1641, 3010)) { Write-Log (Tr 'w.ok' $Name) 'OK'; return $true }
    Write-Log (Tr 'l.code' $Name $p.ExitCode) 'WARN'
    return $false
}

function Install-Downloads {
    param([object[]]$Apps, [string]$InstallRoot = '')
    if ($Apps.Count -eq 0) { return }

    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $oldProgress = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'   # без этого Invoke-WebRequest в PS 5.1 качает в разы медленнее
    $headers = @{ 'User-Agent' = 'WindowsDoProgram'; 'Accept' = 'application/vnd.github+json' }

    Write-Host ''
    Write-Log (Tr 'd.header' $Apps.Count) 'STEP'
    foreach ($a in $Apps) {
        $name = $a.Name
        $spec = Get-Cfg $a.App $a.Source
        $run     = Get-Cfg $spec 'run' $false
        $dest    = Expand-PathTokens ([string](Get-Cfg $spec 'dest' $(if ($run) { '{downloads}' } else { '{desktop}' }))) $InstallRoot
        $extract = [bool](Get-Cfg $spec 'extract' $true)
        $keep    = [bool](Get-Cfg $spec 'keepArchive' $false)
        $folder  = [string](Get-Cfg $spec 'folder' '')
        $target  = if ($folder) { Join-Path $dest $folder } else { '' }

        $detect = [string](Get-Cfg $spec 'detect' '')
        if (-not (Test-DryRun) -and (Test-AppDetected $detect)) { Write-Log (Tr 'w.already' $name) 'OK'; continue }

        if ($a.Source -eq 'github') {
            $repo = [string](Get-Cfg $spec 'repo' '')
            $mask = [string](Get-Cfg $spec 'asset' '*')
            if (-not $repo) { Write-Log (Tr 'd.norepo' $name) 'WARN'; continue }
            try {
                $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -UseBasicParsing -ErrorAction Stop
            } catch { Write-Log (Tr 'd.relfail' $name $repo $_.Exception.Message) 'ERROR'; continue }
            $asset = @($rel.assets | Where-Object { $_.name -like $mask }) | Select-Object -First 1
            if (-not $asset) {
                Write-Log (Tr 'd.noasset' $name $rel.tag_name $mask (($rel.assets | ForEach-Object { $_.name }) -join ', ')) 'ERROR'
                continue
            }
            $info = "{0} {1} ({2} MB)" -f $rel.tag_name, $asset.name, [math]::Round($asset.size / 1MB, 1)
            $r = Save-AppFile -Name $name -Url $asset.browser_download_url -FileName $asset.name -Dest $dest -Target $target -Extract $extract -Keep $keep -Info $info
        } else {
            $url = [string](Get-Cfg $spec 'url' '')
            if (-not $url) { Write-Log (Tr 'd.nourl' $name) 'WARN'; continue }
            $fileName = [Uri]::UnescapeDataString(([Uri]$url).Segments[-1])
            $r = Save-AppFile -Name $name -Url $url -FileName $fileName -Dest $dest -Target $target -Extract $extract -Keep $keep -Info $fileName
        }
        if (-not $r.Ok) { continue }

        if ($run) {
            $ok = Invoke-DownloadedInstaller -Name $name -Path $r.Path -Run $run -RunArgs ([string](Get-Cfg $spec 'args' ''))
            if ($ok) {
                Write-AppNote $a.App
                if ((Get-Cfg $spec 'cleanup' $false) -and -not (Test-DryRun)) {
                    Remove-Item $r.Path -Recurse -Force -ErrorAction SilentlyContinue
                    Write-Log (Tr 'r.cleanup' $r.Path)
                }
            }
        } elseif ($r.Fresh) { Write-AppNote $a.App }
    }
    $ProgressPreference = $oldProgress
}

# ---------- Установщики с диска (resources\installers) ----------

function Install-LocalApps {
    param([object[]]$Apps, [string]$InstallRoot = '')
    if ($Apps.Count -eq 0) { return }
    $root = if ($Global:WDP_Root) { $Global:WDP_Root } else { (Get-Location).Path }

    Write-Host ''
    Write-Log (Tr 'l.header' $Apps.Count) 'STEP'
    foreach ($a in $Apps) {
        $name   = $a.Name
        $spec   = Get-Cfg $a.App 'local'
        $rel    = [string](Get-Cfg $spec 'path' '')
        $detect = [string](Get-Cfg $spec 'detect' '')
        if (-not $rel) { Write-Log (Tr 'l.nopath' $name) 'WARN'; continue }

        # {root} в args → папка установки; без заданной папки такие аргументы убираются
        $iargs = @(([string](Get-Cfg $spec 'args' '')) -split '\s+' | Where-Object { $_ })
        if ($InstallRoot) { $iargs = @($iargs | ForEach-Object { $_.Replace('{root}', $InstallRoot) }) }
        else              { $iargs = @($iargs | Where-Object { $_ -notlike '*{root}*' }) }

        $path = if ([IO.Path]::IsPathRooted($rel)) { $rel } else { Join-Path $root $rel }
        if (-not (Test-Path $path)) { Write-Log (Tr 'l.notfound' $name $path) 'ERROR'; continue }

        if ($detect) {
            $installed = if ($detect -match '[\\/]') { Test-Path ([Environment]::ExpandEnvironmentVariables($detect)) }
                         else { Test-ProgramInstalled $detect }
            if ($installed) { Write-Log (Tr 'w.already' $name) 'OK'; continue }
        }

        Write-Log (Tr 'l.installing' $name) 'STEP'
        if ($path -like '*.msi') { $code = Invoke-External 'msiexec.exe' (@('/i', "`"$path`"", '/qn', '/norestart') + $iargs) }
        else {
            if (Test-DryRun) { Write-Log "run  $path $($iargs -join ' ')" 'DRY'; $code = 0 }
            else {
                Write-Log "run  $path $($iargs -join ' ')"
                $p = if ($iargs.Count) { Start-Process -FilePath $path -ArgumentList $iargs -Wait -PassThru } else { Start-Process -FilePath $path -Wait -PassThru }
                $code = $p.ExitCode
            }
        }
        if ($code -eq 0) { Write-Log (Tr 'w.ok' $name) 'OK'; Write-AppNote $a.App } else { Write-Log (Tr 'l.code' $name $code) 'WARN' }
    }
}

# ---------- Вручную ----------

function Show-ManualSteps {
    param([object[]]$Apps, [bool]$OpenLinks)
    if ($Apps.Count -eq 0) { return }

    Write-Host ''
    Write-Log (Tr 'm.header' $Apps.Count) 'STEP'
    $i = 1
    foreach ($a in $Apps) {
        $url  = [string](Get-Cfg $a.App 'manual' '')
        $note = Get-LocText (Get-Cfg $a.App 'note')
        Write-Host ("   {0}. {1}" -f $i, $a.Name) -ForegroundColor White
        if ($note) { Write-Host ("      {0}" -f $note) -ForegroundColor Gray }
        if ($url)  { Write-Host ("      {0}" -f $url)  -ForegroundColor DarkCyan }
        if ($Global:WDP_LogFile) { Add-Content -Path $Global:WDP_LogFile -Value ("MANUAL: {0} | {1} | {2}" -f $a.Name, $note, $url) -Encoding UTF8 }
        $i++
    }
    if ($OpenLinks) {
        $urls = @($Apps | ForEach-Object { [string](Get-Cfg $_.App 'manual' '') } | Where-Object { $_ })
        if (Test-DryRun) { Write-Log "open $($urls.Count) links" 'DRY' }
        elseif ($urls.Count) {
            Write-Log (Tr 'm.open' $urls.Count)
            foreach ($u in $urls) { Start-Process $u; Start-Sleep -Milliseconds 400 }
        }
    }
}

# ---------- Модуль ----------

# «Обновить все программы»: список обновлений winget, затем — по согласию — winget upgrade --all
function Invoke-UpgradeAll {
    param($Config)
    $src = [string](Get-Cfg (Get-Cfg $Config 'apps') 'source' 'winget')
    $srcArgs = if ($src) { @('--source', $src) } else { @() }
    Clear-Host
    Write-Host (NL '  Обновление программ (winget)' '  Updating apps (winget)') -ForegroundColor Cyan
    Write-Host ''
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Write-Host (Tr 'w.missing') -ForegroundColor Red; return }
    Write-Host (NL '  Ищу обновления...' '  Looking for updates...') -ForegroundColor DarkGray
    & winget upgrade @srcArgs --accept-source-agreements --disable-interactivity
    Write-Host ''
    if (Test-DryRun) { Write-Host (NL '  Тестовый прогон: только список, ничего не обновляется.' '  Dry run: list only, nothing is updated.') -ForegroundColor Magenta; return }
    $k = Read-NetKey (NL '  Обновить всё из списка? Открытые программы на время закроются. [Y/n]: ' '  Update everything listed? Open apps close for a moment. [Y/n]: ') @('Y', 'N')
    if ($k -ne 'Y') { return }
    Write-Host ''
    & winget upgrade --all @srcArgs --silent --accept-source-agreements --accept-package-agreements --disable-interactivity
    $code = $LASTEXITCODE
    Write-Host ''
    if ($code -eq 0) { Write-Host (NL '  Готово.' '  Done.') -ForegroundColor Green }
    else { Write-Host ((NL '  winget закончил с кодом {0}: часть программ могла не обновиться (например, обновляется сама или установщик отказал). Список выше.' '  winget exited with {0}: some apps may not have updated (e.g. they update themselves or the installer refused). See the list above.') -f $code) -ForegroundColor Yellow }
}

function Invoke-AppsModule {
    param($Config)
    $cfg = Get-Cfg $Config 'apps'
    if (-not (Get-Cfg $cfg 'enabled' $true)) { Write-Log (Tr 'apps.disabled') 'WARN'; return }

    $apps = @(Get-SelectedApps $cfg)
    if ($apps.Count -eq 0) { Write-Log (Tr 'apps.none') 'WARN'; return }
    $by = @{}; foreach ($s in $script:AppSources) { $by[$s] = @($apps | Where-Object { $_.Source -eq $s }) }
    $parts = @($script:AppSources | Where-Object { $by[$_].Count } | ForEach-Object { "$_ $($by[$_].Count)" })
    Write-Log (Tr 'apps.total' $apps.Count ($parts -join ', '))

    $installRoot = Initialize-InstallRoot -Spec (Get-Cfg $cfg 'installRoot' '')
    $Global:WDP_InstallRoot = $installRoot

    # Порядок: winget (там WinRAR) → загрузки (.rar распаковывается WinRAR'ом) → с диска → вручную
    Install-WingetApps -Apps $by['winget'] -Source ([string](Get-Cfg $cfg 'source' 'winget')) -InstallRoot $installRoot
    Install-Downloads  -Apps @($by['github'] + $by['download']) -InstallRoot $installRoot
    Install-LocalApps  -Apps $by['local'] -InstallRoot $installRoot
    Show-ManualSteps   -Apps $by['manual'] -OpenLinks ([bool](Get-Cfg $cfg 'openManualLinks' $true))
}
