# ============================================================
#  Backup.ps1 — резервная копия перед переустановкой Windows и восстановление после.
#  Сохраняет на другой диск (не C:): драйверы, профили Wi-Fi, настройки программ, сохранения игр.
#  Что именно — в config.json, раздел "backup".
# ============================================================

# %APPDATA% и т.п. + {documents} — папка «Документы» (может быть перенесена на другой диск или в OneDrive)
# + {programs} — папка установки программ из config.json (apps.installRoot), например D:\Programs
$script:BackupProgramsRoot = $null
function Expand-BackupPath {
    param([string]$Path)
    $docs = [Environment]::GetFolderPath('MyDocuments')
    $p = $Path.Replace('{documents}', $docs)
    if ($p.Contains('{programs}')) {
        if (-not $script:BackupProgramsRoot) { return '' }
        $p = $p.Replace('{programs}', $script:BackupProgramsRoot)
    }
    return [Environment]::ExpandEnvironmentVariables($p).TrimEnd('\')
}

# Папка установки программ — как её выбрал бы раздел «Установка программ» (без вопросов)
function Initialize-BackupPrograms {
    param($Config)
    $spec = @(Get-Cfg (Get-Cfg $Config 'apps') 'installRoot' @())
    $r = $null
    if ($spec.Count) { $r = Resolve-InstallRoot -Spec $spec 6>$null }
    $script:BackupProgramsRoot = if ($r -and $r.Path) { [string]$r.Path } else { $null }
}

# Размер папки без исключённых подпапок (по имени, как robocopy /XD) и без ссылок-перенаправлений
function Get-DirSize {
    param([string]$Path, [string[]]$Exclude = @())
    $sum = [long]0
    $stack = New-Object System.Collections.Stack
    $stack.Push($Path)
    while ($stack.Count) {
        $d = $stack.Pop()
        try { foreach ($f in [IO.Directory]::EnumerateFiles($d)) { try { $sum += (New-Object IO.FileInfo $f).Length } catch {} } } catch {}
        try {
            foreach ($s in [IO.Directory]::EnumerateDirectories($d)) {
                $leaf = [IO.Path]::GetFileName($s)
                $skip = $false
                foreach ($x in $Exclude) { if ($leaf -like $x) { $skip = $true; break } }
                try { if ([IO.File]::GetAttributes($s) -band [IO.FileAttributes]::ReparsePoint) { $skip = $true } } catch { $skip = $true }
                if (-not $skip) { $stack.Push($s) }
            }
        } catch {}
    }
    return $sum
}

function Format-Size {
    param([double]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N1} {1}' -f ($Bytes / 1GB), (NL 'ГБ' 'GB')) }
    if ($Bytes -ge 1MB) { return ('{0:N0} {1}' -f ($Bytes / 1MB), (NL 'МБ' 'MB')) }
    return ('{0:N0} {1}' -f ($Bytes / 1KB), (NL 'КБ' 'KB'))
}

function Get-SafeName { param([string]$Name) return (($Name -replace '[\\/:*?"<>|]', '_').Trim()) }

# Копирование папки robocopy: быстро, с повтором, без ссылок-перенаправлений. $true — успех.
function Copy-BackupDir {
    param([string]$Src, [string]$Dst, [string[]]$Exclude = @(), [string[]]$ExcludeFiles = @())
    if (Test-DryRun) { Write-Log "copy $Src → $Dst" 'DRY'; return $true }
    $a = @($Src.TrimEnd('\'), $Dst.TrimEnd('\'), '/E', '/COPY:DAT', '/DCOPY:T', '/R:1', '/W:1', '/MT:8', '/XJ', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
    if (@($Exclude).Count) { $a += '/XD'; $a += @($Exclude) }
    if (@($ExcludeFiles).Count) { $a += '/XF'; $a += @($ExcludeFiles) }
    & robocopy.exe @a | Out-Null
    $code = $LASTEXITCODE
    if ($code -ge 8) { Write-Log ((NL 'Копирование {0} → {1}: ошибка robocopy {2}' 'Copy {0} → {1}: robocopy error {2}') -f $Src, $Dst, $code) 'ERROR'; return $false }
    Write-Log "$Src → $Dst" 'OK'
    return $true
}

# Программа открыта — предложить закрыть (иначе часть файлов занята)
function Close-BackupProcess {
    param([string]$Process, [string]$Title)
    if (-not $Process) { return }
    $p = @(Get-Process -Name $Process -ErrorAction SilentlyContinue)
    if ($p.Count -eq 0) { return }
    $k = Read-NetKey ((NL '  {0} открыт. Закрыть его, чтобы скопировать всё целиком? [Y/n]: ' '  {0} is open. Close it so everything copies cleanly? [Y/n]: ') -f $Title) @('Y', 'N')
    if ($k -eq 'Y' -and -not (Test-DryRun)) { $p | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2 }
}

# ---------- Куда сохранять ----------

function Resolve-BackupRoot {
    param($Spec)
    $sys = $env:SystemDrive
    foreach ($c in @($Spec | ForEach-Object { [string]$_ } | Where-Object { $_ })) {
        if ($c -ieq 'auto') {
            $d = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue |
                 Where-Object { $_.DeviceID -ne $sys } | Sort-Object FreeSpace -Descending | Select-Object -First 1
            if ($d) { return (Join-Path "$($d.DeviceID)\" 'WDP-Backup') }
            continue
        }
        $p = Expand-BackupPath $c
        $drv = [IO.Path]::GetPathRoot($p)
        if ($drv -and (Test-Path $drv) -and $drv.TrimEnd('\') -ine $sys) { return $p }
    }
    return $null
}

# Все копии, которые удалось найти: папки из config.json и X:\WDP-Backup на каждом диске (включая флешки)
function Find-Backups {
    param($Spec)
    $roots = New-Object System.Collections.Generic.List[string]
    foreach ($c in @($Spec | ForEach-Object { [string]$_ } | Where-Object { $_ -and $_ -ine 'auto' })) { $roots.Add((Expand-BackupPath $c)) }
    foreach ($d in @(Get-CimInstance Win32_LogicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DriveType -in 2, 3 })) { $roots.Add((Join-Path "$($d.DeviceID)\" 'WDP-Backup')) }
    $found = @()
    foreach ($r in ($roots | Select-Object -Unique)) {
        if (-not (Test-Path $r)) { continue }
        foreach ($dir in @(Get-ChildItem $r -Directory -ErrorAction SilentlyContinue)) {
            $m = Join-Path $dir.FullName 'backup.json'
            if (Test-Path $m) {
                try { $j = Get-Content $m -Raw -Encoding UTF8 | ConvertFrom-Json; $found += [pscustomobject]@{ Dir = $dir.FullName; Manifest = $j } } catch {}
            }
        }
    }
    return @($found | Sort-Object { [string]$_.Manifest.created } -Descending)
}

# ---------- Что сохранять ----------

# Чей это драйвер видеокарты: 'nvidia', 'amd' или $null (не видеокарта).
# NVIDIA — всё от NVIDIA: видео, звук по HDMI, USB-C, виртуальный звук.
# AMD — видео и то, что ставится вместе с Adrenalin: звук по HDMI (atihdw*), компоненты amdwin-*, OpenCL (amdocl*),
# uwppair*. Остальное от AMD — драйверы чипсета (amdpsp, amdgpio2, amdi2c, smbusamd, amdppkg...), их не трогаем.
function Get-GpuVendor {
    param([string]$Provider, [string]$Class, [string]$InfName)
    if ($Provider -match 'NVIDIA') { return 'nvidia' }
    if ($Provider -match 'Advanced Micro Devices|^AMD\b|ATI Technologies') {
        if ($Class -eq 'Display' -or $InfName -match '^(atihdw|amdwin-|amdocl|uwppair)') { return 'amd' }
    }
    return $null
}

# Вид устройства для драйвера (ключ группы в списке)
function Get-DriverCategory {
    param([string]$Provider, [string]$Class, [string]$InfName, [string[]]$Devices)
    $v = Get-GpuVendor $Provider $Class $InfName
    if ($v) { return "gpu:$v" }
    $all = ((@($Devices) + $InfName) -join ' ')
    if ($all -match 'VMware|VMnet|VMCI|vmx86|vm(usb|net|ci|mouse|audio)|TAP-Windows|tap0901|WireGuard|Wintun|sing-tun|VirtualBox|VBox|Hyper-V') { return 'virtual' }
    if ($Provider -match 'Nefarius') { return 'input' }
    switch ($Class) {
        'Net'       { return 'net' }
        'Bluetooth' { return 'bt' }
        'Display'   { return 'display' }
        { $_ -in 'MEDIA', 'AudioProcessingObject', 'AudioEndpoint' } { return 'audio' }
        { $_ -in 'USB', 'HIDClass', 'Keyboard', 'Mouse', 'XnaComposite', 'XboxComposite', 'Biometric', 'USBDevice' } { return 'input' }
        { $_ -in 'SCSIAdapter', 'HDC', 'DiskDrive' } { return 'storage' }
        { $_ -in 'SoftwareComponent' } { if ($all -match 'Audio') { return 'audio' } else { return 'system' } }
        { $_ -in 'System', 'SecurityDevices', 'SoftwareDevice', 'Firmware', 'Processor', 'Extension' } { return 'system' }
    }
    return 'other'
}

$script:DriverCategories = [ordered]@{
    'net'        = @{ Ru = 'Сеть (Wi-Fi, Ethernet)';            En = 'Network (Wi-Fi, Ethernet)' }
    'bt'         = @{ Ru = 'Bluetooth';                          En = 'Bluetooth' }
    'audio'      = @{ Ru = 'Звук';                               En = 'Audio' }
    'system'     = @{ Ru = 'Чипсет и системные устройства';      En = 'Chipset and system devices' }
    'input'      = @{ Ru = 'USB, геймпады и устройства ввода';   En = 'USB, gamepads and input' }
    'storage'    = @{ Ru = 'Накопители и контроллеры';           En = 'Storage and controllers' }
    'display'    = @{ Ru = 'Видео (встроенное)';                 En = 'Graphics (integrated)' }
    'gpu:nvidia' = @{ Ru = 'Видеокарта NVIDIA';                  En = 'NVIDIA graphics'; Off = $true; App = 'NVIDIA App' }
    'gpu:amd'    = @{ Ru = 'Видеокарта AMD';                     En = 'AMD graphics'; Off = $true; App = 'AMD Software: Adrenalin' }
    'virtual'    = @{ Ru = 'Виртуальные адаптеры (VPN, VMware)'; En = 'Virtual adapters (VPN, VMware)'; Off = $true }
    'other'      = @{ Ru = 'Прочее';                             En = 'Other' }
}

# Сторонние драйверы по видам устройств. Возвращает список @{ Key; Title; Off; Folders; Devices; Count; Size; App }
# или $null, если список драйверов не прочитать (нужны права администратора).
function Get-DriverInventory {
    try { $all = @(Get-WindowsDriver -Online -ErrorAction Stop) } catch { return $null }
    # какие устройства работают на каком драйвере (oemNN.inf → названия)
    $dev = @{}
    foreach ($x in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { $_.InfName -like 'oem*.inf' -and $_.DeviceName })) {
        $k = ([string]$x.InfName).ToLower()
        if (-not $dev[$k]) { $dev[$k] = New-Object System.Collections.Generic.List[string] }
        if (-not $dev[$k].Contains([string]$x.DeviceName)) { $dev[$k].Add([string]$x.DeviceName) }
    }
    $repo = Join-Path $env:SystemRoot 'System32\DriverStore\FileRepository'
    $groups = @{}
    foreach ($d in $all) {
        $orig = [string]$d.OriginalFileName
        $inf = [IO.Path]::GetFileName($orig)
        $names = @(); if ($dev[([string]$d.Driver).ToLower()]) { $names = @($dev[([string]$d.Driver).ToLower()]) }
        $cat = Get-DriverCategory ([string]$d.ProviderName) ([string]$d.ClassName) $inf $names
        if (-not $groups[$cat]) { $groups[$cat] = @{ Folders = @(); Devices = (New-Object System.Collections.Generic.List[string]); Spare = (New-Object System.Collections.Generic.List[string]) } }
        $g = $groups[$cat]
        $g.Folders += (Split-Path (Split-Path $orig -Parent) -Leaf)
        if ($names.Count) { foreach ($n in $names) { if (-not $g.Devices.Contains($n)) { $g.Devices.Add($n) } } }
        elseif (-not $g.Spare.Contains($inf)) { $g.Spare.Add($inf) }   # драйвер без подключённого устройства (старая версия, отключённое железо)
    }
    $out = @()
    foreach ($key in $script:DriverCategories.Keys) {
        $g = $groups[$key]; if (-not $g) { continue }
        $c = $script:DriverCategories[$key]
        $size = [long]0; foreach ($f in $g.Folders) { $pth = Join-Path $repo $f; if (Test-Path $pth) { $size += Get-DirSize $pth } }
        $out += @{ Key = $key; Title = (NL $c.Ru $c.En); Off = [bool]$c.Off; App = $c.App; Folders = @($g.Folders)
                   Devices = @($g.Devices); Spare = @($g.Spare); Count = @($g.Folders).Count; Size = $size }
    }
    return $out
}

function Get-BackupParts {
    param($Bk)
    $parts = New-Object System.Collections.Generic.List[object]
    $sys  = NL 'Система' 'System'
    $apps = NL 'Настройки программ' 'App settings'
    $sav  = NL 'Сохранения игр' 'Game saves'
    $drvGroup = NL 'Драйверы (только сторонние — встроенные в Windows появятся сами)' 'Drivers (third-party only — Windows inbox ones come back by themselves)'
    $inv = Get-DriverInventory
    if ($null -eq $inv) {
        # список драйверов не прочитать — одним пунктом, как есть
        $parts.Add(@{ Id = 'drivers'; Type = 'drivers'; Group = $drvGroup; Title = (NL 'Все драйверы' 'All drivers')
                      Note = (NL 'Все сторонние драйверы: после переустановки железо заработает без интернета. 1–5 минут.' 'All third-party drivers: hardware works after reinstall without internet. 1–5 minutes.') })
    } else {
        foreach ($c in $inv) {
            $shown = @($c.Devices | Select-Object -First 3)
            $more = @($c.Devices).Count - $shown.Count + @($c.Spare).Count
            $what = ($shown -join ', ') + $(if ($more -gt 0) { (NL ' и ещё {0}' ' and {0} more') -f $more } else { '' })
            if (-not $shown.Count) { $what = (@($c.Spare | Select-Object -First 3) -join ', ') }
            $title = '{0}: {1} — {2} {3}' -f $c.Title, $what, $c.Count, (NL 'шт.' 'pcs')
            $note = (NL 'Устройства: ' 'Devices: ') + $(if (@($c.Devices).Count) { @($c.Devices) -join ', ' } else { '—' })
            if (@($c.Spare).Count) { $note += (NL '. Без подключённого устройства (старые версии или отключённое железо): ' '. No device attached (old versions or unplugged hardware): ') + (@($c.Spare) -join ', ') }
            if ($c.App) { $note = (NL "Снято: после переустановки поставите свежий драйвер через $($c.App). Отметьте, чтобы изображение было нормальным сразу, без интернета. " "Unticked: install a fresh driver via $($c.App) after reinstalling. Tick it for a proper picture right away, offline. ") + $note }
            elseif ($c.Key -eq 'virtual') { $note = (NL 'Снято: VPN и VMware при установке поставят эти драйверы сами. ' 'Unticked: VPN apps and VMware install these drivers themselves. ') + $note }
            $parts.Add(@{ Id = "drv:$($c.Key)"; Type = 'drvcat'; Group = $drvGroup; Default = (-not $c.Off); Title = $title; Size = $c.Size
                          Note = $note; Key = $c.Key; Cat = $c.Title; Folders = $c.Folders })
        }
    }
    $parts.Add(@{ Id = 'wifi'; Type = 'wifi'; Group = $sys; Title = (NL 'Профили Wi-Fi с паролями' 'Wi-Fi profiles with passwords')
                  Note = (NL 'Сети и пароли от них. Внимание: пароли в копии лежат открытым текстом — не отдавайте эту папку чужим.' 'Networks and their passwords. Note: passwords are stored as plain text — do not share this folder.') })
    foreach ($a in @(Get-Cfg $Bk 'apps' @())) {
        $name = [string](Get-Cfg $a 'name' '?')
        $paths = @(Get-Cfg $a 'paths' @())
        $ex = @(Get-Cfg $a 'exclude' @())
        $exf = @(Get-Cfg $a 'excludeFiles' @())
        $exist = @($paths | Where-Object { $x = Expand-BackupPath $_; $x -and (Test-Path $x) })
        if ($exist.Count -eq 0) { continue }
        $size = 0; foreach ($p in $exist) { $size += Get-DirSize (Expand-BackupPath $p) $ex }
        $parts.Add(@{ Id = "app:$name"; Type = 'app'; Group = $apps; Title = $name; Size = $size
                      Paths = $exist; Exclude = $ex; ExcludeFiles = $exf; Process = [string](Get-Cfg $a 'process' ''); Service = [string](Get-Cfg $a 'service' '')
                      Registry = @(Get-Cfg $a 'registry' @()); Note = (Get-LocText (Get-Cfg $a 'note' '')) })
    }
    $sex = @(Get-Cfg $Bk 'savesExclude' @())
    $i = 0
    foreach ($s in @(Get-Cfg $Bk 'saves' @())) {
        $i++
        $full = Expand-BackupPath ([string]$s)
        if (-not (Test-Path $full)) { continue }
        $size = Get-DirSize $full $sex
        if ($size -eq 0) { continue }
        $parts.Add(@{ Id = "saves:$i"; Type = 'dir'; Group = $sav; Title = $full; Size = $size; Path = [string]$s; Exclude = $sex
                      Note = (NL "Папка $full. Игры Steam, Epic и EA обычно хранят сохранения и в облаке — эта копия на случай, если облака нет." `
                                 "Folder $full. Steam, Epic and EA games usually keep saves in the cloud too — this copy is for games that don't.") })
    }
    return $parts
}

# Галочки по частям; возвращает выбранные (Esc в списке — то же, что Enter, поэтому потом спрашиваем «Начать?»)
function Select-BackupParts {
    param($Parts, [string]$Title)
    $items = @(foreach ($p in $Parts) {
        $label = if ($p.Size) { "$($p.Title)  ($(Format-Size $p.Size))" } else { $p.Title }
        $on = if ($p.ContainsKey('Default')) { [bool]$p.Default } else { $true }
        New-CfgItem -Label $label -Note ([string]$p.Note) -Group $p.Group -Kind 'bool' -Path @('backup', $p.Id) -Value $on -On $on
    })
    Show-Checklist -Title $Title -Items $items
    Reset-TuiScreen; Set-TuiCursor $true; Clear-Host
    $sel = @(); for ($i = 0; $i -lt $items.Count; $i++) { if ($items[$i].On) { $sel += $Parts[$i] } }
    return $sel
}

# ---------- Сделать копию ----------

function Invoke-BackupCreate {
    param($Config)
    $bk = Get-Cfg $Config 'backup'
    Initialize-BackupPrograms $Config
    $spec = @(Get-Cfg $bk 'folder' @('auto'))
    $root = Resolve-BackupRoot $spec
    Clear-Host
    Write-Host (NL '  Резервная копия перед переустановкой' '  Backup before reinstalling') -ForegroundColor Cyan
    Write-Host ''
    while ($true) {
        if ($root) {
            Write-Host ((NL '  Копия будет в: {0}' '  Backup goes to: {0}') -f $root) -ForegroundColor White
            $k = Read-NetKey (NL '  [Enter] да   [C] другая папка   [Esc] назад: ' '  [Enter] yes   [C] another folder   [Esc] back: ') @('Y', 'C')
            if ($k -eq 'ESC') { return }
            if ($k -eq 'Y') { break }
        } else {
            Write-Host ((NL '  Нет второго диска, кроме {0}. Его сотрёт переустановка — укажите флешку или внешний диск.' '  There is no drive other than {0}. Reinstalling wipes it — choose a USB stick or external drive.') -f $env:SystemDrive) -ForegroundColor Yellow
        }
        $ans = (Read-Host (NL '  Папка для копии (например E:\WDP-Backup), пусто — назад' '  Backup folder (e.g. E:\WDP-Backup), empty — back')).Trim().Trim('"')
        if (-not $ans) { return }
        $drv = $null; try { $drv = [IO.Path]::GetPathRoot($ans) } catch {}
        if (-not $drv -or -not (Test-Path $drv)) { Write-Host (NL '  Такого диска нет.' '  No such drive.') -ForegroundColor Red; continue }
        if ($drv.TrimEnd('\') -ieq $env:SystemDrive) { Write-Host ((NL '  Диск {0} сотрёт переустановка — выберите другой.' '  Drive {0} gets wiped by the reinstall — choose another.') -f $env:SystemDrive) -ForegroundColor Red; continue }
        $root = $ans.TrimEnd('\')
    }

    Write-Host (NL '  Считаю размеры...' '  Measuring sizes...') -ForegroundColor DarkGray
    $parts = @(Get-BackupParts $bk)
    $sel = @(Select-BackupParts -Parts $parts -Title (NL 'Что сохранить' 'What to back up'))
    if ($sel.Count -eq 0) { Write-Host (NL '  Ничего не выбрано.' '  Nothing selected.') -ForegroundColor DarkGray; return }

    $need = [long]0; foreach ($p in $sel) { if ($p.Size) { $need += $p.Size } }
    if ($sel | Where-Object { $_.Type -eq 'drivers' }) { $need += 1GB }   # без списка драйверов размер не измерить — запас
    $free = $null
    try { $free = (Get-PSDrive -Name ([IO.Path]::GetPathRoot($root).Substring(0, 1)) -ErrorAction Stop).Free } catch {}
    Write-Host ((NL '  Выбрано: {0}, примерно {1}.' '  Selected: {0}, about {1}.') -f $sel.Count, (Format-Size $need))
    if ($null -ne $free -and $free -lt $need) { Write-Host ((NL '  На диске свободно только {0} — может не хватить места.' '  Only {0} free on the drive — may not be enough.') -f (Format-Size $free)) -ForegroundColor Yellow }
    if ((Read-NetKey (NL '  Начать? [Y/n]: ' '  Start? [Y/n]: ') @('Y', 'N')) -ne 'Y') { return }
    # Виды драйверов — один шаг «Драйверы»: сохраняются все, потом убираются неотмеченные виды
    $drvSel  = @($sel | Where-Object { $_.Type -eq 'drvcat' })
    $drvSkip = @($parts | Where-Object { $_.Type -eq 'drvcat' -and -not ($sel -contains $_) })
    if ($drvSel.Count) {
        $step = @{ Id = 'drivers'; Type = 'drivers'; Title = ((NL 'Драйверы: ' 'Drivers: ') + (($drvSel | ForEach-Object { $_.Cat }) -join ', ')); Cats = $drvSel; Skip = $drvSkip }
        $sel = @($step) + @($sel | Where-Object { $_.Type -ne 'drvcat' })   # драйверы в списке первые — и шаг первый
    }

    $dir = Join-Path $root (Get-Date -Format 'yyyy-MM-dd_HH-mm')
    if (-not (Test-DryRun)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $manifest = [ordered]@{ created = (Get-Date).ToString('s'); computer = $env:COMPUTERNAME; user = $env:USERNAME
                            windows = [string](Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption; parts = @() }
    $results = @()
    foreach ($p in $sel) {
        Write-Host ''
        Write-Log $p.Title 'STEP'
        $ok = $true
        $rec = [ordered]@{ id = $p.Id; type = $p.Type; title = $p.Title }
        try {
            switch ($p.Type) {
                'drivers' {
                    $d = Join-Path $dir 'Drivers'; $rec.dir = 'Drivers'
                    $skip = @($p.Skip)
                    if ($p.Cats) { $rec.categories = @(foreach ($c in $p.Cats) { [ordered]@{ key = $c.Key; title = $c.Cat; folders = @($c.Folders) } }) }
                    if (Test-DryRun) {
                        Write-Log "Export-WindowsDriver -Online -Destination $d" 'DRY'
                        foreach ($g in $skip) { foreach ($f in $g.Folders) { Write-Log "skip $f" 'DRY' } }
                    }
                    else {
                        New-Item -ItemType Directory -Path $d -Force | Out-Null
                        Write-Host (NL '  Сохраняю драйверы, это несколько минут...' '  Exporting drivers, this takes a few minutes...') -ForegroundColor DarkGray
                        Export-WindowsDriver -Online -Destination $d -ErrorAction Stop | Out-Null
                        # Export-WindowsDriver не умеет исключать — неотмеченные виды убираем после
                        $removed = 0
                        foreach ($g in $skip) { foreach ($f in $g.Folders) { $x = Join-Path $d $f; if (Test-Path $x) { Remove-Item $x -Recurse -Force -ErrorAction SilentlyContinue; $removed++ } } }
                        if ($removed) { Write-Log ((NL 'Не сохранены по выбору: {0} шт. ({1})' 'Left out by choice: {0} ({1})') -f $removed, (($skip | ForEach-Object { $_.Cat }) -join ', ')) 'OK' }
                        Write-Log ((NL 'Драйверов сохранено: {0}' 'Drivers exported: {0}') -f @(Get-ChildItem $d -Directory).Count) 'OK'
                    }
                }
                'wifi' {
                    $d = Join-Path $dir 'WiFi'; $rec.dir = 'WiFi'
                    if (-not (Test-DryRun)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
                    Invoke-External 'netsh' @('wlan', 'export', 'profile', 'key=clear', "folder=$d") | Out-Null
                    if (-not (Test-DryRun)) {
                        $n = @(Get-ChildItem $d -Filter '*.xml' -ErrorAction SilentlyContinue).Count
                        if ($n) { Write-Log ((NL 'Профилей Wi-Fi: {0}' 'Wi-Fi profiles: {0}') -f $n) 'OK' } else { Write-Log (NL 'Профили Wi-Fi не найдены' 'No Wi-Fi profiles found') 'WARN' }
                    }
                }
                'app' {
                    Close-BackupProcess $p.Process $p.Title
                    $base = Join-Path 'Apps' (Get-SafeName $p.Title); $rec.dir = $base
                    $rec.paths = @(); $rec.exclude = @($p.Exclude); $rec.excludeFiles = @($p.ExcludeFiles); $rec.process = $p.Process; $rec.service = $p.Service; $rec.registry = @()
                    $i = 0
                    foreach ($src in $p.Paths) {
                        $i++
                        if (-not (Copy-BackupDir (Expand-BackupPath $src) (Join-Path $dir "$base\$i") $p.Exclude $p.ExcludeFiles)) { $ok = $false }
                        $rec.paths += @{ path = [string]$src; dir = "$base\$i" }
                    }
                    $j = 0
                    foreach ($key in $p.Registry) {
                        $j++
                        $file = Join-Path $dir "$base\registry_$j.reg"
                        $code = Invoke-External 'reg' @('export', [string]$key, $file, '/y')
                        if ($code -eq 0) { $rec.registry += @{ key = [string]$key; file = "$base\registry_$j.reg" } }
                        else { Write-Log ((NL 'Ветка реестра {0} не сохранена (код {1})' 'Registry key {0} not exported (code {1})') -f $key, $code) 'WARN' }
                    }
                }
                'dir' {
                    $d = "Saves\$($p.Id -replace '\D', '')_$(Get-SafeName ([IO.Path]::GetFileName((Expand-BackupPath $p.Path))))"
                    $rec.dir = $d; $rec.path = $p.Path; $rec.exclude = @($p.Exclude)
                    if (-not (Copy-BackupDir (Expand-BackupPath $p.Path) (Join-Path $dir $d) $p.Exclude)) { $ok = $false }
                }
            }
        } catch { Write-Log "$($p.Title): $($_.Exception.Message)" 'ERROR'; $ok = $false }
        $manifest.parts += $rec
        $results += @{ Title = $p.Title; Ok = $ok }
    }

    if (-not (Test-DryRun)) {
        [IO.File]::WriteAllText((Join-Path $dir 'backup.json'), ($manifest | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding $false))
    }
    Show-BackupResults $results
    Write-Host ''
    if (Test-DryRun) { Write-Host (NL '  Тестовый прогон: ничего не скопировано.' '  Dry run: nothing was copied.') -ForegroundColor Magenta }
    else {
        Write-Host ((NL '  Копия: {0} ({1})' '  Backup: {0} ({1})') -f $dir, (Format-Size (Get-DirSize $dir))) -ForegroundColor White
        Write-Host (NL '  После переустановки: поставьте программы, затем в меню «Резервная копия» → «Восстановить».' '  After reinstalling: install your apps, then Backup → Restore in the menu.') -ForegroundColor Gray
        Write-Host (NL '  Если при установке Windows будете форматировать и этот диск — сначала перенесите папку на флешку.' '  If you will also format this drive during setup, move the folder to a USB stick first.') -ForegroundColor Yellow
    }
}

function Show-BackupResults {
    param($Results)
    Write-Host ''
    Write-Host (NL '  Итог' '  Summary') -ForegroundColor White
    foreach ($r in $Results) {
        if ($r.Ok) { Write-Host "  + $($r.Title)" -ForegroundColor Green } else { Write-Host "  x $($r.Title)" -ForegroundColor Red }
    }
    if ($Results | Where-Object { -not $_.Ok }) { Write-Host ((NL '  Подробности ошибок — в логе: {0}' '  Error details are in the log: {0}') -f $Global:WDP_LogFile) -ForegroundColor DarkGray }
}

# ---------- Восстановить ----------

function Invoke-BackupRestore {
    param($Config)
    $bk = Get-Cfg $Config 'backup'
    Initialize-BackupPrograms $Config
    Clear-Host
    Write-Host (NL '  Восстановление из резервной копии' '  Restore from backup') -ForegroundColor Cyan
    Write-Host ''
    Write-Host (NL '  Ищу копии на всех дисках...' '  Looking for backups on all drives...') -ForegroundColor DarkGray
    $list = @(Find-Backups @(Get-Cfg $bk 'folder' @('auto')))
    if ($list.Count -eq 0) { Write-Host (NL '  Копий не найдено (ищу папку WDP-Backup в корне каждого диска и папки из config.json).' '  No backups found (looking for WDP-Backup at the root of every drive and the folders in config.json).') -ForegroundColor Yellow; return }

    $show = @($list | Select-Object -First 9)
    for ($i = 0; $i -lt $show.Count; $i++) {
        $m = $show[$i].Manifest
        Write-Host ("  [{0}] {1}   {2}, {3}   {4}" -f ($i + 1), ([datetime]$m.created).ToString('dd.MM.yyyy HH:mm'), $m.computer, $m.user, $show[$i].Dir) -ForegroundColor $(if ($i -eq 0) { 'White' } else { 'Gray' })
    }
    $keys = @(1..$show.Count | ForEach-Object { "$_" })
    $k = Read-NetKey (NL '  Какую восстановить? [Enter] — самую новую, [Esc] — назад: ' '  Which one? [Enter] — the newest, [Esc] — back: ') $keys
    if ($k -eq 'ESC') { return }
    $b = $show[[int]$k - 1]
    $dir = $b.Dir

    $parts = @(foreach ($r in @($b.Manifest.parts)) {
        # драйверы, сохранённые по видам, — тоже по видам
        if ($r.type -eq 'drivers' -and $r.categories) {
            foreach ($c in @($r.categories)) {
                @{ Id = "drv:$($c.key)"; Type = 'drvcat'; Title = ('{0} — {1} {2}' -f $c.title, @($c.folders).Count, (NL 'шт.' 'pcs')); Group = (NL 'Драйверы' 'Drivers'); Rec = $r; Folders = @($c.folders)
                   Note = (NL 'Ставит драйверы этого вида из копии. После — перезагрузка.' 'Installs the drivers of this kind from the backup. Reboot afterwards.') }
            }
            continue
        }
        $grp = switch ($r.type) { 'app' { NL 'Настройки программ' 'App settings' } 'dir' { NL 'Сохранения игр' 'Game saves' } 'drivers' { NL 'Драйверы' 'Drivers' } default { NL 'Система' 'System' } }
        $note = switch ($r.type) {
            'drivers' { NL 'Ставит драйверы из копии. Занимает несколько минут; после — перезагрузка.' 'Installs the drivers from the backup. Takes a few minutes; reboot afterwards.' }
            'wifi'    { NL 'Добавляет сети Wi-Fi с паролями — подключится само.' 'Adds Wi-Fi networks with passwords — connects by itself.' }
            'app'     { NL 'Сначала поставьте саму программу. Её текущие настройки заменятся сохранёнными.' 'Install the app first. Its current settings are replaced by the saved ones.' }
            default   { (NL 'Вернуть в {0}' 'Restore to {0}') -f (Expand-BackupPath ([string]$r.path)) }
        }
        @{ Id = $r.id; Type = $r.type; Title = $r.title; Group = $grp; Note = $note; Rec = $r }
    })
    $sel = @(Select-BackupParts -Parts $parts -Title (NL 'Что восстановить' 'What to restore'))
    if ($sel.Count -eq 0) { Write-Host (NL '  Ничего не выбрано.' '  Nothing selected.') -ForegroundColor DarkGray; return }
    if ($sel | Where-Object { $_.Type -eq 'app' }) {
        Write-Host (NL '  Настройки программ ложатся поверх установленных программ — поставьте их до восстановления.' '  App settings go on top of installed apps — install them before restoring.') -ForegroundColor Yellow
    }
    if ((Read-NetKey ((NL '  Восстановить {0} шт.? [Y/n]: ' '  Restore {0} items? [Y/n]: ') -f $sel.Count) @('Y', 'N')) -ne 'Y') { return }

    $results = @()
    $driversDone = $false
    foreach ($p in $sel) {
        $r = $p.Rec
        Write-Host ''
        Write-Log $p.Title 'STEP'
        $ok = $true
        try {
            $t = if ($p.Type -eq 'drvcat') { 'drvcat' } else { $r.type }
            switch ($t) {
                'drvcat' {
                    Write-Host (NL '  Ставлю драйверы...' '  Installing drivers...') -ForegroundColor DarkGray
                    $bad = 0
                    foreach ($f in @($p.Folders)) {
                        $fd = Join-Path $dir "$($r.dir)\$f"
                        if (-not (Test-DryRun) -and -not (Test-Path $fd)) { continue }
                        $code = Invoke-External 'pnputil' @('/add-driver', (Join-Path $fd '*.inf'), '/install')
                        if ($code -notin 0, 3010, 259) { $bad++ }
                    }
                    if ($bad) { Write-Log ((NL '{0}: не встало {1} — обычно это драйверы для отсутствующего железа' '{0}: {1} did not install — usually ones for missing hardware') -f $p.Title, $bad) 'WARN' }
                    $driversDone = $true
                }
                'wifi' {
                    foreach ($x in @(Get-ChildItem (Join-Path $dir $r.dir) -Filter '*.xml' -ErrorAction SilentlyContinue)) {
                        $code = Invoke-External 'netsh' @('wlan', 'add', 'profile', "filename=$($x.FullName)", 'user=all')
                        if ($code -ne 0) { Write-Log "Wi-Fi $($x.BaseName): $code" 'WARN' }
                    }
                }
                'drivers' {
                    Write-Host (NL '  Ставлю драйверы, это несколько минут...' '  Installing drivers, this takes a few minutes...') -ForegroundColor DarkGray
                    $code = Invoke-External 'pnputil' @('/add-driver', (Join-Path $dir "$($r.dir)\*.inf"), '/subdirs', '/install')
                    # pnputil: 0 — готово, 3010 — нужна перезагрузка, 259 — нечего ставить (всё уже стоит)
                    if ($code -notin 0, 3010, 259) { Write-Log ((NL 'pnputil закончил с кодом {0}: часть драйверов не встала (обычно это драйверы для отсутствующего железа)' 'pnputil exited with {0}: some drivers did not install (usually ones for missing hardware)') -f $code) 'WARN' }
                    $driversDone = $true
                }
                'app' {
                    Close-BackupProcess ([string]$r.process) $p.Title
                    if ($r.service -and -not (Test-DryRun)) { Stop-Service -Name $r.service -Force -ErrorAction SilentlyContinue }
                    foreach ($x in @($r.paths)) {
                        $to = Expand-BackupPath ([string]$x.path)
                        if (-not $to) { Write-Log ((NL '{0}: не знаю, куда вернуть ({1}) — не найден диск для программ из config.json' '{0}: no target for {1} — the apps drive from config.json was not found') -f $p.Title, $x.path) 'ERROR'; $ok = $false; continue }
                        if (-not (Copy-BackupDir (Join-Path $dir $x.dir) $to @())) { $ok = $false }
                    }
                    foreach ($g in @($r.registry)) {
                        if (-not $g) { continue }
                        $code = Invoke-External 'reg' @('import', (Join-Path $dir $g.file))
                        if ($code -ne 0) { Write-Log ((NL 'Ветка реестра {0} не восстановлена (код {1})' 'Registry key {0} not imported (code {1})') -f $g.key, $code) 'WARN'; $ok = $false }
                    }
                    if ($r.service -and -not (Test-DryRun)) { Start-Service -Name $r.service -ErrorAction SilentlyContinue }
                }
                'dir' {
                    if (-not (Copy-BackupDir (Join-Path $dir $r.dir) (Expand-BackupPath ([string]$r.path)) @())) { $ok = $false }
                }
            }
        } catch { Write-Log "$($p.Title): $($_.Exception.Message)" 'ERROR'; $ok = $false }
        $results += @{ Title = $p.Title; Ok = $ok }
    }
    Show-BackupResults $results
    if ($driversDone) { Write-Host ''; Write-Host (NL '  Перезагрузите компьютер, чтобы драйверы заработали.' '  Reboot to finish installing the drivers.') -ForegroundColor Yellow }
}

# ---------- Точка входа из меню ----------

function Invoke-BackupMenu {
    param($Config)
    Clear-Host
    Write-Host (NL '  Резервная копия и восстановление' '  Backup and restore') -ForegroundColor Cyan
    Write-Host ''
    Write-Host (NL '  [B] Сделать копию — перед переустановкой Windows' '  [B] Back up — before reinstalling Windows') -ForegroundColor White
    Write-Host (NL '  [R] Восстановить — после переустановки и установки программ' '  [R] Restore — after reinstalling and installing your apps') -ForegroundColor White
    Write-Host ''
    $ru = @{ 'И' = 'B'; 'К' = 'R' }
    Write-Host (NL '  Выбор ([Esc] — назад): ' '  Choice ([Esc] — back): ') -ForegroundColor Yellow -NoNewline
    while ($true) {
        $k = [Console]::ReadKey($true)
        if ($k.Key -eq 'Escape') { return }
        $c = ([string]$k.KeyChar).ToUpper(); if ($ru.ContainsKey($c)) { $c = $ru[$c] }
        if ($c -eq 'B') { Invoke-BackupCreate -Config $Config; return }
        if ($c -eq 'R') { Invoke-BackupRestore -Config $Config; return }
    }
}
