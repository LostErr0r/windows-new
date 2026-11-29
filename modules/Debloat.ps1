# ============================================================
#  Debloat.ps1 — удаление встроенных приложений
# ============================================================

function Remove-AppxSafe {
    param([Parameter(Mandatory)][string]$Name)

    try {
        $installed   = @(Get-AppxPackage -AllUsers -Name $Name -ErrorAction Stop)
        $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -like $Name })
    } catch {
        Write-Log "$Name — не удалось получить список пакетов (нужны права администратора?): $($_.Exception.Message.Trim())" 'ERROR'
        return
    }

    if ($installed.Count -eq 0 -and $provisioned.Count -eq 0) {
        Write-Log "$Name — не установлено, пропуск"
        return
    }
    if (Test-DryRun) { Write-Log "appx remove $Name (установлено: $($installed.Count), provisioned: $($provisioned.Count))" 'DRY'; return }

    foreach ($p in $installed) {
        try {
            Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop
            Write-Log "$($p.Name) удалён для всех пользователей" 'OK'
        } catch { Write-Log "$($p.Name) — не удалось удалить: $($_.Exception.Message)" 'WARN' }
    }
    foreach ($p in $provisioned) {
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null
            Write-Log "$($p.DisplayName) удалён из образа (не будет ставиться новым пользователям)" 'OK'
        } catch { Write-Log "$($p.DisplayName) — не удалось удалить provisioned: $($_.Exception.Message)" 'WARN' }
    }
}

# Обычная (не из Store) программа: ищем в «Программах и компонентах» по имени (регулярное выражение)
# и запускаем её деинсталлятор в тихом режиме
function Remove-Win32Safe {
    param([Parameter(Mandatory)][string]$Pattern)
    $roots = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
             'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
             'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $found = @($roots | ForEach-Object { Get-ItemProperty $_ -ErrorAction SilentlyContinue } |
               Where-Object { $_.DisplayName -and $_.DisplayName -match $Pattern -and ($_.QuietUninstallString -or $_.UninstallString) })
    if ($found.Count -eq 0) { Write-Log "В «Программах и компонентах» нет ничего похожего на $Pattern — пропуск"; return }

    foreach ($p in $found) {
        $name = $p.DisplayName
        $cmd  = if ($p.QuietUninstallString) { [string]$p.QuietUninstallString } else { [string]$p.UninstallString }
        if ($cmd -match '(?i)msiexec') {
            $guid = [regex]::Match($cmd, '\{[0-9A-Fa-f-]{36}\}').Value
            if (-not $guid) { Write-Log "$name — не удалось разобрать команду удаления: $cmd" 'WARN'; continue }
            $exe = 'msiexec.exe'; $argList = @('/x', $guid, '/qn', '/norestart')
        } else {
            $m = [regex]::Match($cmd, '^\s*"([^"]+)"\s*(.*)$')
            if (-not $m.Success) { $m = [regex]::Match($cmd, '^\s*(.+?\.exe)\s*(.*)$') }
            if (-not $m.Success) { Write-Log "$name — не удалось разобрать команду удаления: $cmd" 'WARN'; continue }
            $exe = $m.Groups[1].Value
            $argList = @($m.Groups[2].Value -split '\s+' | Where-Object { $_ })
            # NSIS (в т.ч. Electron-программы) удаляется тихо с ключом /S
            if (-not $p.QuietUninstallString -and $argList -notcontains '/S') { $argList += '/S' }
        }
        if (Test-DryRun) { Write-Log "uninstall ${name}: $exe $($argList -join ' ')" 'DRY'; continue }

        $dir = [string]$p.InstallLocation
        if ($dir) {
            Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like "$($dir.TrimEnd('\'))\*" } |
                Stop-Process -Force -ErrorAction SilentlyContinue
        }
        try {
            $proc = Start-Process -FilePath $exe -ArgumentList $argList -Wait -PassThru -ErrorAction Stop
            Write-Log "$name — деинсталлятор завершился с кодом $($proc.ExitCode)" $(if ($proc.ExitCode -eq 0) { 'OK' } else { 'WARN' })
        } catch { Write-Log "$name — не удалось запустить деинсталлятор: $($_.Exception.Message)" 'WARN'; continue }
        # NSIS-деинсталлятор копирует себя во временную папку и работает ещё немного после выхода
        Start-Sleep -Seconds 3
        if ($dir -and (Test-Path -LiteralPath $dir)) { Remove-PathSafe $dir }
    }
}

# ---------- OneDrive ----------

function Remove-PathSafe {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    if (Test-DryRun) { Write-Log "delete $Path" 'DRY'; return }
    try {
        Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Stop
        Write-Log "Удалено: $Path" 'OK'
    } catch { Write-Log "Не удалось удалить $Path — $($_.Exception.Message)" 'WARN' }
}

# Служебные файлы, которые не считаются содержимым папки
$script:OneDriveIgnorable = @('desktop.ini', '.849C9593-D756-4E56-8D6E-42412F2A707B')

function Get-OneDriveRealFiles {
    param([string]$Path)
    @(Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue |
      Where-Object { $script:OneDriveIgnorable -notcontains $_.Name })
}

# Папки OneDrive текущего пользователя (личная и рабочие)
function Get-OneDriveRoots {
    $roots = New-Object System.Collections.Generic.List[string]
    foreach ($n in 'OneDrive', 'OneDriveConsumer', 'OneDriveCommercial') {
        $v = (Get-ItemProperty 'HKCU:\Environment' -Name $n -ErrorAction SilentlyContinue).$n
        if ($v) { $roots.Add($v) }
    }
    Get-ChildItem 'HKCU:\Software\Microsoft\OneDrive\Accounts' -ErrorAction SilentlyContinue | ForEach-Object {
        $v = (Get-ItemProperty $_.PSPath -Name UserFolder -ErrorAction SilentlyContinue).UserFolder
        if ($v) { $roots.Add($v) }
    }
    Get-ChildItem -LiteralPath $env:USERPROFILE -Directory -Filter 'OneDrive*' -Force -ErrorAction SilentlyContinue |
        ForEach-Object { $roots.Add($_.FullName) }
    @($roots | ForEach-Object { $_.TrimEnd('\') } | Where-Object { Test-Path -LiteralPath $_ } | Sort-Object -Unique)
}

# Значения «User Shell Folders», которые OneDrive переносит к себе, и их обычные места
$script:KnownFolderDefaults = [ordered]@{
    'Desktop'                                = 'Desktop'
    '{754AC886-DF64-4CBA-86B5-F7FBF4FBCEF5}' = 'Desktop'
    'Personal'                               = 'Documents'
    '{F42EE2D3-909F-4907-8871-4C22FC0BF756}' = 'Documents'
    'My Pictures'                            = 'Pictures'
    '{0DDD015D-B06C-45D5-8C4C-F59713854639}' = 'Pictures'
    'My Music'                               = 'Music'
    '{A0C69A99-21C8-4671-8703-7934162FCF1D}' = 'Music'
    'My Video'                               = 'Videos'
    '{35286A68-3C57-41A1-BBB1-0EAE73D76C95}' = 'Videos'
    '{374DE290-123F-4565-9164-39C4925E467B}' = 'Downloads'
}

# Возвращает «Рабочий стол», «Документы» и т.п. из OneDrive на обычные места и переносит файлы.
# Вызывается только после удаления OneDrive: пока он работает, перенос удалил бы файлы из облака.
function Restore-KnownFoldersFromOneDrive {
    param([string[]]$Roots)
    $usf = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    $sf  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders'
    $moved = $false
    $done  = @{}
    foreach ($name in $script:KnownFolderDefaults.Keys) {
        $raw = (Get-ItemProperty $usf -Name $name -ErrorAction SilentlyContinue).$name
        if (-not $raw) { continue }
        $cur = [Environment]::ExpandEnvironmentVariables($raw).TrimEnd('\')
        $inOneDrive = @($Roots | Where-Object { $cur -like "$_\*" -or $cur -eq $_ }).Count -gt 0
        if (-not $inOneDrive) { continue }

        $leaf   = $script:KnownFolderDefaults[$name]
        $target = Join-Path $env:USERPROFILE $leaf
        Set-RegValue $usf $name "%USERPROFILE%\$leaf" 'ExpandString'
        if ((Get-ItemProperty $sf -Name $name -ErrorAction SilentlyContinue)) { Set-RegValue $sf $name $target 'String' }

        if ($done[$cur]) { continue }   # у одной папки два имени (старое и GUID) — файлы переносим один раз
        $done[$cur] = $true
        if (-not (Test-Path -LiteralPath $cur)) { continue }
        Write-Log "Папка «$leaf» возвращается из OneDrive: $cur → $target"
        if (Test-DryRun) { Write-Log "robocopy move $cur → $target" 'DRY'; continue }
        New-Item -ItemType Directory -Path $target -Force | Out-Null
        # /XO — не заменять более новые файлы, которые уже есть на месте; такие останутся в OneDrive-папке
        $code = Invoke-External 'robocopy.exe' @($cur, $target, '/E', '/MOVE', '/XO', '/XJ', '/COPY:DAT', '/R:1', '/W:1',
                                                 '/XF', 'desktop.ini', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
        if ($code -ge 8) { Write-Log "Папка «$leaf»: robocopy вернул $code, часть файлов осталась в $cur" 'WARN' }
        $moved = $true
    }
    return $moved
}

function Remove-OneDriveSafe {
    param([bool]$RemoveSystemSetup = $false)

    $roots = @(Get-OneDriveRoots)

    # 1. Файлы «только в облаке» после удаления OneDrive не откроются. Если такие есть — ничего не трогаем.
    foreach ($r in $roots) {
        $cloud = @(Get-ChildItem -LiteralPath $r -Recurse -Force -File -ErrorAction SilentlyContinue |
                   Where-Object { ([int64]$_.Attributes -band 0x441000) -ne 0 })   # Offline | RecallOnOpen | RecallOnDataAccess
        if ($cloud.Count -gt 0) {
            Write-Log "OneDrive: в $r есть $($cloud.Count) файл(ов) только в облаке (например, $($cloud[0].FullName)). Удаление отменено: щёлкните папку OneDrive правой кнопкой → «Всегда сохранять на этом устройстве», дождитесь загрузки и запустите снова." 'WARN'
            return
        }
    }

    # 2. Удаление программы
    if (-not (Test-DryRun)) { Stop-Process -Name OneDrive, OneDriveStandaloneUpdater, FileCoAuth -Force -ErrorAction SilentlyContinue }
    $setups = @(
        @(Get-ChildItem "$env:ProgramFiles\Microsoft OneDrive", "${env:ProgramFiles(x86)}\Microsoft OneDrive" -Recurse -Filter OneDriveSetup.exe -ErrorAction SilentlyContinue | ForEach-Object { @{ Exe = $_.FullName; Args = @('/uninstall', '/allusers') } })
        @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\OneDrive" -Recurse -Filter OneDriveSetup.exe -ErrorAction SilentlyContinue | ForEach-Object { @{ Exe = $_.FullName; Args = @('/uninstall') } })
        @("$env:SystemRoot\System32\OneDriveSetup.exe", "$env:SystemRoot\SysWOW64\OneDriveSetup.exe" | Where-Object { Test-Path $_ } | ForEach-Object { @{ Exe = $_; Args = @('/uninstall') } })
    )
    $done = $false
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        $code = Invoke-External 'winget' @('uninstall','--id','Microsoft.OneDrive','-e','--silent','--accept-source-agreements','--disable-interactivity')
        $done = ($code -eq 0)
    }
    if (-not $done -and $setups.Count -gt 0) {
        $s = $setups[0]
        Invoke-External $s.Exe $s.Args | Out-Null
        if (-not (Test-DryRun)) { Start-Sleep -Seconds 3 }
        $done = $true
    }
    $stillThere = (-not (Test-DryRun)) -and (@(Get-ChildItem "$env:ProgramFiles\Microsoft OneDrive", "${env:ProgramFiles(x86)}\Microsoft OneDrive", "$env:LOCALAPPDATA\Microsoft\OneDrive" -Recurse -Filter OneDrive.exe -ErrorAction SilentlyContinue).Count -gt 0)
    if ($stillThere) {
        Write-Log 'OneDrive: удалить программу не удалось, очистка пропущена (иначе он мог бы синхронизировать перенос файлов как удаление)' 'WARN'
        return
    }
    if (-not (Test-DryRun)) { Stop-Process -Name OneDrive -Force -ErrorAction SilentlyContinue }

    # 3. Перенесённые папки — обратно на обычные места
    $moved = Restore-KnownFoldersFromOneDrive -Roots $roots

    # 4. Папка OneDrive — только если в ней ничего не осталось
    foreach ($r in $roots) {
        if (-not (Test-Path -LiteralPath $r)) { continue }
        if (Test-DryRun) { Write-Log "delete $r (если после переноса папок в ней не останется файлов)" 'DRY'; continue }
        $left = @(Get-OneDriveRealFiles $r)
        if ($left.Count -eq 0) { Remove-PathSafe $r }
        else { Write-Log "Папка $r оставлена: в ней $($left.Count) файл(ов). Проверьте и удалите сами." 'WARN' }
    }

    # 5. Остатки программы
    foreach ($p in @("$env:LOCALAPPDATA\Microsoft\OneDrive", "$env:LOCALAPPDATA\OneDrive", "$env:ProgramData\Microsoft OneDrive",
                     "$env:ProgramFiles\Microsoft OneDrive", "${env:ProgramFiles(x86)}\Microsoft OneDrive",
                     "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk",
                     "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk",
                     "$env:SystemDrive\Users\Default\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk")) {
        Remove-PathSafe $p
    }
    foreach ($t in @(Get-ScheduledTask -TaskName 'OneDrive*' -ErrorAction SilentlyContinue)) {
        if (Test-DryRun) { Write-Log "task delete $($t.TaskPath)$($t.TaskName)" 'DRY'; continue }
        try { $t | Unregister-ScheduledTask -Confirm:$false -ErrorAction Stop; Write-Log "Задача $($t.TaskName) удалена" 'OK' }
        catch { Write-Log "Задача $($t.TaskName) — $($_.Exception.Message)" 'WARN' }
    }

    # 6. Реестр
    $clsid = '{018D5C66-4533-4307-9B53-224DE2ED1FE6}'
    Remove-RegKey   'HKCU:\Software\Microsoft\OneDrive'
    Remove-RegKey   "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Desktop\NameSpace\$clsid"
    Remove-RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' 'OneDrive'
    Remove-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' 'OneDrive'
    Remove-RegValue 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' 'OneDrive'
    foreach ($n in 'OneDrive', 'OneDriveConsumer', 'OneDriveCommercial') { Remove-RegValue 'HKCU:\Environment' $n }
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\SyncRootManager' -ErrorAction SilentlyContinue |
        Where-Object { $_.PSChildName -like 'OneDrive!*' } | ForEach-Object { Remove-RegKey $_.PSPath }
    # Значок в Проводнике и окнах «Открыть/Сохранить» (64- и 32-битные программы)
    Set-RegValue "HKCU:\Software\Classes\CLSID\$clsid" 'System.IsPinnedToNameSpaceTree' 0
    Set-RegValue "HKCU:\Software\Classes\Wow6432Node\CLSID\$clsid" 'System.IsPinnedToNameSpaceTree' 0
    Set-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' 'DisableFileSyncNGSC' 1

    # 7. Новые пользователи: из профиля по умолчанию убираем автоустановку OneDrive
    $hive = "$env:SystemDrive\Users\Default\NTUSER.DAT"
    if (Test-Path $hive) {
        if (Test-DryRun) { Write-Log "default profile: reg delete Run\OneDriveSetup" 'DRY' }
        else {
            & reg.exe load 'HKU\WDP_Default' $hive 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) {
                & reg.exe delete 'HKU\WDP_Default\Software\Microsoft\Windows\CurrentVersion\Run' /v OneDriveSetup /f 2>&1 | Out-Null
                if ($LASTEXITCODE -eq 0) { Write-Log 'Профиль по умолчанию: автоустановка OneDrive убрана' 'OK' }
                [gc]::Collect(); Start-Sleep -Milliseconds 300
                & reg.exe unload 'HKU\WDP_Default' 2>&1 | Out-Null
            } else { Write-Log 'Профиль по умолчанию: не удалось открыть NTUSER.DAT' 'WARN' }
        }
    }

    # 8. По желанию: установщик в System32 (принадлежит TrustedInstaller)
    if ($RemoveSystemSetup) {
        foreach ($exe in @("$env:SystemRoot\System32\OneDriveSetup.exe", "$env:SystemRoot\SysWOW64\OneDriveSetup.exe")) {
            if (-not (Test-Path $exe)) { continue }
            Invoke-External 'takeown.exe' @('/f', $exe, '/a') | Out-Null
            Invoke-External 'icacls.exe'  @($exe, '/grant', '*S-1-5-32-544:F') | Out-Null   # Администраторы
            Remove-PathSafe $exe
        }
    }

    if ($moved -and -not (Test-DryRun)) { Restart-Explorer }
    Write-Log 'OneDrive удалён вместе с остатками' 'OK'
}

# Edge удаляется своим установщиком. Вне ЕЭЗ Microsoft это блокирует, поэтому:
# разрешаем удаление ключом EdgeUpdateDev и кладём пустую «заглушку» старого Edge
# (setup.exe проверяет её наличие), затем убираем заглушку. WebView2 не трогаем —
# на нём работают виджеты, новый Outlook, Teams и многие программы.
function Remove-EdgeSafe {
    $edgeRoot = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application"
    $setup = Get-ChildItem -Path $edgeRoot -Filter setup.exe -Recurse -ErrorAction SilentlyContinue |
             Where-Object { $_.DirectoryName -like '*\Installer' } |
             Sort-Object { [version]($_.Directory.Parent.Name -replace '[^\d.]', '') } -Descending -ErrorAction SilentlyContinue |
             Select-Object -First 1
    if (-not $setup) { Write-Log 'Microsoft Edge не найден — пропуск'; return }

    # Не оставляем систему без браузера
    $others = @(
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
        "$env:ProgramFiles\Mozilla Firefox\firefox.exe", "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe",
        "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe", "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe",
        "$env:ProgramFiles\Vivaldi\Application\vivaldi.exe", "$env:LOCALAPPDATA\Vivaldi\Application\vivaldi.exe",
        "$env:LOCALAPPDATA\Programs\Opera\opera.exe", "$env:LOCALAPPDATA\Programs\Opera GX\opera.exe",
        "$env:ProgramFiles\LibreWolf\librewolf.exe", "$env:LOCALAPPDATA\Yandex\YandexBrowser\Application\browser.exe",
        "$env:ProgramFiles\Zen Browser\zen.exe"
    ) | Where-Object { $_ -and (Test-Path $_) }
    if ($others.Count -eq 0 -and -not (Test-DryRun)) {
        Write-Log 'Edge: другой браузер не найден — удаление пропущено, чтобы не остаться без браузера. Установите браузер и запустите снова.' 'WARN'
        return
    }
    if (Test-DryRun) { Write-Log "Edge uninstall ($($setup.FullName))" 'DRY'; return }

    Get-Process -Name msedge, MicrosoftEdgeUpdate -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

    Set-RegValue 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdateDev' 'AllowUninstall' 1
    $stubDir = "$env:SystemRoot\SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe"
    $stub    = Join-Path $stubDir 'MicrosoftEdge.exe'
    $madeStub = $false
    if (-not (Test-Path $stub)) {
        try { New-Item -ItemType Directory -Path $stubDir -Force | Out-Null; New-Item -ItemType File -Path $stub -Force | Out-Null; $madeStub = $true } catch {}
    }

    try {
        Invoke-External $setup.FullName @('--uninstall', '--system-level', '--verbose-logging', '--force-uninstall') | Out-Null
    } finally {
        if ($madeStub) { Remove-Item -Path $stub -Force -ErrorAction SilentlyContinue }
    }

    $left = Get-ChildItem -Path $edgeRoot -Filter msedge.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($left) {
        Write-Log 'Edge: установщик отказался удалять (см. вывод выше). Edge остаётся.' 'WARN'
        return
    }
    # Не даём Windows Update и EdgeUpdate поставить Edge обратно
    Set-RegValue 'HKLM:\SOFTWARE\Microsoft\EdgeUpdate' 'DoNotUpdateToEdgeWithChromium' 1
    Set-RegValue 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate' 'DoNotUpdateToEdgeWithChromium' 1
    Remove-Item -Path "$env:PUBLIC\Desktop\Microsoft Edge.lnk", "$env:USERPROFILE\Desktop\Microsoft Edge.lnk",
                      "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk" -Force -ErrorAction SilentlyContinue
    Write-Log 'Microsoft Edge удалён (WebView2 оставлен)' 'OK'
}

function Invoke-DebloatModule {
    param($Config)
    $cfg = Get-Cfg $Config 'debloat'
    if (-not (Get-Cfg $cfg 'enabled' $true)) { Write-Log 'Модуль debloat выключен в конфиге' 'WARN'; return }

    # apps — рекомендуемые (строки), optionalApps — по желанию ({ id, enabled, uninstall }); берутся включённые.
    # id — имя пакета AppX (можно с * ), uninstall — имя обычной программы в «Программах и компонентах» (регулярное выражение)
    $apps  = New-Object System.Collections.Generic.List[string]
    $win32 = New-Object System.Collections.Generic.List[string]
    foreach ($e in @(Get-Cfg $cfg 'apps' @()) + @(Get-Cfg $cfg 'optionalApps' @())) {
        if ($e -is [string]) { if ($e) { $apps.Add($e) } }
        elseif ($e -and (Get-Cfg $e 'enabled' $true)) {
            $id = [string](Get-Cfg $e 'id' ''); if ($id) { $apps.Add($id) }
            $un = [string](Get-Cfg $e 'uninstall' ''); if ($un) { $win32.Add($un) }
        }
    }
    if ($apps.Count -gt 0) {
        Invoke-Step "Удаление $($apps.Count) встроенных приложений" {
            foreach ($a in $apps) { Remove-AppxSafe -Name $a }
        }
    }
    if ($win32.Count -gt 0) {
        Invoke-Step "Удаление программ ($($win32.Count))" {
            foreach ($w in $win32) { Remove-Win32Safe -Pattern $w }
        }
    }

    if (Get-Cfg $cfg 'removeOneDrive' $false) {
        $sys = [bool](Get-Cfg $cfg 'removeOneDriveSetup' $false)
        Invoke-Step 'Удаление OneDrive' { Remove-OneDriveSafe -RemoveSystemSetup $sys }
    }
    if (Get-Cfg $cfg 'removeEdge' $false) {
        Invoke-Step 'Удаление Microsoft Edge' { Remove-EdgeSafe }
    }
}
