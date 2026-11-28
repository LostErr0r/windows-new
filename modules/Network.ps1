# ============================================================
#  Network.ps1 — диагностика сети: пинг, скачки, потери.
#  1) только диагностика (ничего не меняет)  2) исправления по одному, с согласия
#  3) повторный замер и таблица «до и после». Изменения можно откатить.
# ============================================================

# Вывод на экран и в отчёт
$script:NetReport = $null
function Out-Net {
    param([string]$Text = '', [string]$Color = 'Gray')
    Write-Host $Text -ForegroundColor $Color
    if ($null -ne $script:NetReport) { $script:NetReport.Add($Text) }
}

# Клавиша из списка ($Keys[0] — по Enter). Русская раскладка: Н=Y, Т=N, Й=Q, В=D, Г=U, К=R, С=C.
function Read-NetKey {
    param([string]$Prompt, [string[]]$Keys)
    Write-Host $Prompt -ForegroundColor Yellow -NoNewline
    $ru = @{ 'Н' = 'Y'; 'Т' = 'N'; 'Й' = 'Q'; 'В' = 'D'; 'Г' = 'U'; 'К' = 'R'; 'С' = 'C' }
    while ($true) {
        $k = [Console]::ReadKey($true)
        if ($k.Key -eq 'Enter')  { $c = $Keys[0] }
        elseif ($k.Key -eq 'Escape') { $c = 'ESC' }
        else {
            $c = ([string]$k.KeyChar).ToUpper()
            if ($ru.ContainsKey($c)) { $c = $ru[$c] }
        }
        if ($c -eq 'ESC' -or $Keys -contains $c) { Write-Host " $c"; return $c }
    }
}

# ---------- Что за сеть ----------

function Test-NetWifi { param($A) return ($A.NdisPhysicalMedium -eq 9 -or $A.InterfaceDescription -match 'Wi-?Fi|Wireless|WLAN|802\.11') }

function Get-NetContext {
    $ctx = @{ Adapter = $null; Gateway = $null; IsWifi = $false; VpnName = $null }
    $phys = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)
    $ctx.Physical = $phys
    foreach ($a in ($phys | Where-Object { $_.Status -eq 'Up' })) {
        $ip = Get-NetIPConfiguration -InterfaceIndex $a.ifIndex -ErrorAction SilentlyContinue
        if ($ip -and $ip.IPv4DefaultGateway) { $ctx.Adapter = $a; $ctx.Gateway = [string]@($ip.IPv4DefaultGateway)[0].NextHop; break }
    }
    if ($ctx.Adapter) { $ctx.IsWifi = Test-NetWifi $ctx.Adapter }
    # Весь трафик через VPN: маршрут по умолчанию (или 0.0.0.0/1) идёт не через физический адаптер
    $routes = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0', '0.0.0.0/1' -ErrorAction SilentlyContinue |
                Sort-Object { $_.RouteMetric + $_.InterfaceMetric })
    $physIdx = @($phys | ForEach-Object { $_.ifIndex })
    $vpn = $routes | Where-Object { $physIdx -notcontains $_.ifIndex } | Select-Object -First 1
    if ($vpn) {
        $best = $routes | Select-Object -First 1
        if ($best.ifIndex -eq $vpn.ifIndex -or $vpn.DestinationPrefix -eq '0.0.0.0/1') { $ctx.VpnName = [string]$vpn.InterfaceAlias }
    }
    return $ctx
}

# Вывод консольной программы через файл: так не важно, в какой кодировке она пишет (UTF-8 или OEM)
function Invoke-NativeText {
    param([string]$CommandLine)
    $tmp = [IO.Path]::GetTempFileName()
    try {
        & cmd.exe /d /c "$CommandLine > `"$tmp`" 2>&1" | Out-Null
        $bytes = [IO.File]::ReadAllBytes($tmp)
        try { $text = (New-Object Text.UTF8Encoding($false, $true)).GetString($bytes) }
        catch { $text = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage).GetString($bytes) }
        return @($text -split "`r?`n")
    } finally { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
}

# Сигнал, канал, диапазон Wi-Fi. На Windows 11 netsh требует разрешения на геолокацию — тогда $null.
function Get-WifiInfo {
    $info = @{}
    foreach ($l in (Invoke-NativeText 'netsh wlan show interfaces')) {
        if ($l -notmatch '^\s*(.+?)\s+:\s(.*)$') { continue }
        $k = $Matches[1].Trim(); $v = $Matches[2].Trim()
        switch -Regex ($k) {
            '^SSID$'                             { $info.Ssid = $v }
            '^(Signal|Сигнал)$'                  { $info.Signal = [int]($v -replace '\D', '') }
            '^(Channel|Канал)$'                  { $info.Channel = [int]($v -replace '\D', '') }
            '^(Band|Диапазон)$'                  { $info.Band = $v }
            '^(Radio type|Тип радио)'            { $info.Radio = $v }
            '^(Receive rate|Скорость при[её]ма)' { $info.Rx = $v }
        }
    }
    if ($null -eq $info.Signal) { return $null }
    if (-not $info.Band -and $info.Channel) { $info.Band = if ($info.Channel -le 14) { '2.4 GHz' } else { '5 GHz' } }
    return $info
}

# ---------- Замеры ----------

function Get-LatencyStats {
    param($Samples)
    $all = @($Samples); $ok = @($all | Where-Object { $_ -ge 0 })
    $st = [ordered]@{ Sent = $all.Count; Lost = $all.Count - $ok.Count; Loss = 0.0; Median = $null; P95 = $null; Max = $null; Jitter = $null; Spikes = 0 }
    if ($all.Count) { $st.Loss = [math]::Round(100.0 * $st.Lost / $all.Count, 1) }
    if ($ok.Count -eq 0) { return $st }
    $s = @($ok | Sort-Object)
    $st.Max    = $s[-1]
    $st.Median = $s[[int][math]::Floor(($s.Count - 1) / 2)]
    $st.P95    = $s[[int][math]::Min($s.Count - 1, [math]::Ceiling(0.95 * $s.Count) - 1)]
    $d = 0; for ($i = 1; $i -lt $ok.Count; $i++) { $d += [math]::Abs($ok[$i] - $ok[$i - 1]) }
    $st.Jitter = if ($ok.Count -gt 1) { [math]::Round($d / ($ok.Count - 1), 1) } else { 0 }
    # скачок — пинг больше вдвое и минимум на 30 мс выше обычного
    $thr = [math]::Max($st.Median * 2, $st.Median + 30)
    $st.Spikes = @($ok | Where-Object { $_ -gt $thr }).Count
    return $st
}

# Пинг до целей раз в $IntervalMs, $Seconds секунд. Заодно — сколько трафика прошло через адаптер.
function Measure-NetLatency {
    param($Targets, [int]$Seconds, [string]$Label, $Adapter, [int]$IntervalMs = 500)
    $ping = New-Object System.Net.NetworkInformation.Ping
    $samples = @{}; foreach ($k in @($Targets.Keys)) { $samples[$k] = New-Object System.Collections.Generic.List[int] }
    $nic = $null
    if ($Adapter) { $nic = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() | Where-Object { $_.Id -eq $Adapter.InterfaceGuid } | Select-Object -First 1 }
    $b0 = 0; if ($nic) { $s = $nic.GetIPStatistics(); $b0 = $s.BytesReceived + $s.BytesSent }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $Seconds) {
        $tick = $sw.ElapsedMilliseconds
        foreach ($k in @($Targets.Keys)) {
            $ip = $Targets[$k]; if (-not $ip) { continue }
            try { $r = $ping.Send($ip, 1000); $samples[$k].Add($(if ($r.Status -eq 'Success') { [int]$r.RoundtripTime } else { -1 })) }
            catch { $samples[$k].Add(-1) }
        }
        Write-Host ("`r  {0}: {1,3} / {2} {3} " -f $Label, [int]$sw.Elapsed.TotalSeconds, $Seconds, (NL 'с' 's')) -NoNewline -ForegroundColor DarkGray
        $wait = $IntervalMs - ($sw.ElapsedMilliseconds - $tick)
        if ($wait -gt 0) { Start-Sleep -Milliseconds $wait }
    }
    Write-Host ''
    $res = @{ Mbps = 0.0 }
    if ($nic) { $s = $nic.GetIPStatistics(); $res.Mbps = [math]::Round((($s.BytesReceived + $s.BytesSent) - $b0) * 8 / 1e6 / [math]::Max(1, $sw.Elapsed.TotalSeconds), 2) }
    foreach ($k in @($Targets.Keys)) { if ($Targets[$k]) { $res[$k] = Get-LatencyStats $samples[$k] } }
    return $res
}

# Время ответа DNS (без кэша), мс
function Measure-DnsTime {
    $t = @()
    foreach ($n in 'www.google.com', 'www.youtube.com', 'www.wikipedia.org', 'www.microsoft.com', 'steamcommunity.com') {
        Clear-DnsClientCache -ErrorAction SilentlyContinue
        $sw = [Diagnostics.Stopwatch]::StartNew()
        try { Resolve-DnsName -Name $n -Type A -DnsOnly -ErrorAction Stop | Out-Null; $t += $sw.ElapsedMilliseconds } catch {}
    }
    if ($t.Count -eq 0) { return $null }
    return [int](($t | Measure-Object -Average).Average)
}

# Пинг под нагрузкой (bufferbloat): качаем большой файл в фоне и меряем пинг одновременно
$script:NetLoadUrls = @('https://speed.cloudflare.com/__down?bytes=2000000000', 'https://proof.ovh.net/files/10Gb.dat')
function Measure-NetLoad {
    param($Targets, [int]$Seconds, $Adapter)
    $job = Start-Job -ArgumentList @($script:NetLoadUrls, ($Seconds + 4)) -ScriptBlock {
        param($urls, $sec)
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Add-Type -AssemblyName System.Net.Http
        $total = [long]0; $used = ''
        $sw = [Diagnostics.Stopwatch]::StartNew()
        foreach ($u in $urls) {
            try {
                $c = New-Object System.Net.Http.HttpClient
                $c.Timeout = [TimeSpan]::FromSeconds($sec + 5)
                $s = $c.GetStreamAsync($u).GetAwaiter().GetResult()
                $buf = New-Object byte[] 65536
                while ($sw.Elapsed.TotalSeconds -lt $sec) { $n = $s.Read($buf, 0, $buf.Length); if ($n -le 0) { break }; $total += $n }
                $s.Dispose(); $c.Dispose()
                if ($total -gt 0) { $used = $u; break }
            } catch {}
        }
        [pscustomobject]@{ Bytes = $total; Seconds = $sw.Elapsed.TotalSeconds; Url = $used }
    }
    Start-Sleep -Seconds 3   # запуск задачи и разгон загрузки
    $res = Measure-NetLatency -Targets $Targets -Seconds $Seconds -Label (NL 'Пинг под нагрузкой' 'Ping under load') -Adapter $Adapter
    $dl = Receive-Job -Job $job -Wait -AutoRemoveJob -ErrorAction SilentlyContinue | Select-Object -Last 1
    $res.DownloadMbps = if ($dl -and $dl.Bytes -gt 0) { [math]::Round($dl.Bytes * 8 / 1e6 / [math]::Max(1, $dl.Seconds), 1) } else { 0 }
    return $res
}

function Format-NetStats {
    param([string]$Name, $St)
    if ($null -eq $St) { return '' }
    if ($null -eq $St.Median) { return (NL "  {0}: нет ответа (потери 100%)" "  {0}: no reply (100% loss)") -f $Name }
    return (NL "  {0}: обычно {1} мс, 95% — до {2} мс, максимум {3} мс, джиттер {4} мс, потери {5}%, скачков {6}" `
               "  {0}: typical {1} ms, 95% under {2} ms, max {3} ms, jitter {4} ms, loss {5}%, spikes {6}") -f `
        $Name, $St.Median, $St.P95, $St.Max, $St.Jitter, $St.Loss, $St.Spikes
}

# ---------- Исправления (каждое возвращает запись для отката) ----------

$script:WifiPsSub = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'   # Параметры адаптера беспроводной сети
$script:WifiPsSet = '12bbebe6-58d6-4636-95bb-3217ef867c1a'   # Режим энергосбережения

# Режим энергосбережения Wi-Fi в текущей схеме питания (от сети): 0 = макс. производительность … 3 = макс. экономия
function Get-WifiPowerSaving {
    $hex = @(Invoke-NativeText "powercfg /q SCHEME_CURRENT $script:WifiPsSub $script:WifiPsSet" |
             ForEach-Object { if ($_ -match '0x([0-9a-fA-F]{8})\s*$') { $Matches[1] } })
    if ($hex.Count -lt 2) { return $null }
    return [Convert]::ToInt32($hex[-2], 16)
}

function Set-WifiPowerSaving {
    param([int]$Value)
    Invoke-External 'powercfg' @('/setacvalueindex', 'SCHEME_CURRENT', $script:WifiPsSub, $script:WifiPsSet, "$Value") | Out-Null
    Invoke-External 'powercfg' @('/setactive', 'SCHEME_CURRENT') | Out-Null
}

# Настройки энергосбережения в свойствах сетевой карты (Realtek, Intel и др.)
$script:NetEnergyKeywords = @('*EEE', 'EEE', 'AdvancedEEE', 'EEELinkAdvertisement', 'EnableGreenEthernet', 'GreenEthernet',
                              'PowerSavingMode', 'ULPMode', 'SavePowerNowEnabled', 'ReduceSpeedOnPowerDown', '*SelectiveSuspend')

function Get-NetEnergyProps {
    param($Adapter)
    $out = @()
    foreach ($p in @(Get-NetAdapterAdvancedProperty -Name $Adapter.Name -ErrorAction SilentlyContinue)) {
        if ($script:NetEnergyKeywords -notcontains $p.RegistryKeyword) { continue }
        $cur = [string]@($p.RegistryValue)[0]
        $valid = @($p.ValidRegistryValues)
        if ($cur -ne '0' -and $valid -contains '0') { $out += [pscustomobject]@{ Name = $p.DisplayName; Keyword = $p.RegistryKeyword; Old = $cur; New = '0' } }
    }
    return $out
}

# Свойство по названию: перевести в значение, чьё отображаемое имя подходит под $Want
function Get-NetPropChange {
    param($Adapter, [string]$NameRegex, [string]$WantRegex)
    $p = Get-NetAdapterAdvancedProperty -Name $Adapter.Name -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match $NameRegex } | Select-Object -First 1
    if (-not $p -or [string]$p.DisplayValue -match $WantRegex) { return $null }
    $names = @($p.ValidDisplayValues); $vals = @($p.ValidRegistryValues)
    for ($i = 0; $i -lt $names.Count; $i++) {
        if ($names[$i] -match $WantRegex) {
            return [pscustomobject]@{ Name = $p.DisplayName; Keyword = $p.RegistryKeyword; Old = [string]@($p.RegistryValue)[0]
                                      New = [string]$vals[$i]; OldText = [string]$p.DisplayValue; NewText = [string]$names[$i] }
        }
    }
    return $null
}

function Set-NetAdvProps {
    param([string]$AdapterName, $Changes, [switch]$Undo)
    foreach ($c in $Changes) {
        $v = if ($Undo) { $c.Old } else { $c.New }
        if (Test-DryRun) { Write-Log "netadapter $AdapterName : $($c.Keyword) = $v" 'DRY'; continue }
        Set-NetAdapterAdvancedProperty -Name $AdapterName -RegistryKeyword $c.Keyword -RegistryValue $v -NoRestart -ErrorAction Stop
    }
    if (-not (Test-DryRun)) { Restart-NetAdapter -Name $AdapterName -Confirm:$false -ErrorAction SilentlyContinue }
}

# Адреса DNS на физических адаптерах — чтобы вернуть как было
function Get-NetDnsState {
    $list = @()
    foreach ($a in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)) {
        $static = [string](Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($a.InterfaceGuid)" -Name NameServer -ErrorAction SilentlyContinue).NameServer
        $srv = @(Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ErrorAction SilentlyContinue | ForEach-Object { $_.ServerAddresses }) | Where-Object { $_ }
        $list += @{ Index = $a.ifIndex; Name = $a.Name; Static = [bool]$static; Servers = @($srv) }
    }
    return $list
}

$script:TorrentProcs = @('qbittorrent', 'utweb', 'utorrent', 'bittorrent', 'transmission-qt', 'deluge', 'tixati', 'biglybt', 'motrix')

# ---------- Поиск причин ----------
# Находка: @{ Sev = 3 (сильно) | 2 | 1 | 0 (к сведению); Title; Detail; Action (что сделаю); Fix = @{ Kind; ... } }
# Fix — данные, а не код: выполняет Invoke-NetFix (блоки-замыкания не видят функций Setup.ps1).

function Get-NetFindings {
    param($Ctx, $Base, $Load, $DnsMs, $Wifi)
    $f = New-Object System.Collections.Generic.List[object]
    $gw = $Base.gw; $inet = $Base.inet

    # VPN
    if ($Ctx.VpnName) {
        $f.Add(@{ Sev = 2; Title = (NL "Включён VPN/прокси ($($Ctx.VpnName))" "VPN/proxy is on ($($Ctx.VpnName))")
                  Detail = (NL 'Весь интернет идёт через туннель: пинг выше и скачет сильнее, чем напрямую. Для игр выключайте VPN или добавьте игру в исключения. Многие VPN ещё и отвечают на пинг сами — тогда замер до интернета ничего не говорит.' `
                               'All traffic goes through the tunnel: ping is higher and jumpier than direct. Turn the VPN off for games or exclude the game. Many VPNs also answer pings themselves — then the internet test means nothing.') })
    }

    # Wi-Fi
    if ($Ctx.IsWifi) {
        $hasCable = @($Ctx.Physical | Where-Object { -not (Test-NetWifi $_) }).Count -gt 0
        $f.Add(@{ Sev = $(if ($gw -and ($gw.Spikes -gt 0 -or $gw.Loss -gt 0)) { 3 } else { 1 })
                  Title = (NL 'Подключение по Wi-Fi' 'Connected over Wi-Fi')
                  Detail = $(if ($hasCable) { NL 'Wi-Fi сам по себе даёт скачки (помехи, соседские сети, фоновый поиск сетей Windows примерно раз в минуту). У вас есть порт Ethernet — кабель до роутера уберёт большую часть скачков.' `
                                                 'Wi-Fi itself causes spikes (interference, neighbours, Windows scanning for networks about once a minute). You have an Ethernet port — a cable to the router removes most spikes.' }
                             else { NL 'Wi-Fi сам по себе даёт скачки (помехи, соседские сети, фоновый поиск сетей Windows примерно раз в минуту). Кабель стабильнее.' `
                                       'Wi-Fi itself causes spikes (interference, neighbours, Windows scanning about once a minute). A cable is more stable.' }) })
        if ($Wifi) {
            if ($Wifi.Signal -lt 60) {
                $f.Add(@{ Sev = 3; Title = (NL "Слабый сигнал Wi-Fi: $($Wifi.Signal)%" "Weak Wi-Fi signal: $($Wifi.Signal)%")
                          Detail = (NL 'Ниже 60% пакеты теряются и переотправляются — отсюда скачки. Поставьте роутер ближе или без стен между ним и ПК, поднимите антенну адаптера.' `
                                       'Below 60% packets get lost and resent — hence spikes. Move the router closer or out from behind walls; raise the adapter antenna.') })
            } elseif ($Wifi.Signal -lt 75) {
                $f.Add(@{ Sev = 1; Title = (NL "Сигнал Wi-Fi средний: $($Wifi.Signal)%" "Wi-Fi signal is fair: $($Wifi.Signal)%")
                          Detail = (NL 'Терпимо, но ближе к роутеру будет стабильнее.' 'Usable, but closer to the router is more stable.') })
            }
            if ([string]$Wifi.Band -match '2[.,]4') {
                $f.Add(@{ Sev = 2; Title = (NL 'Wi-Fi в диапазоне 2.4 ГГц' 'Wi-Fi on the 2.4 GHz band')
                          Detail = (NL "Канал $($Wifi.Channel). На 2.4 ГГц больше помех от соседей и техники. Подключитесь к 5 ГГц сети роутера (часто с «5G» в названии)." `
                                       "Channel $($Wifi.Channel). 2.4 GHz has more interference. Connect to the router's 5 GHz network (often named with '5G').") })
            }
        } else {
            $f.Add(@{ Sev = 0; Title = (NL 'Сигнал Wi-Fi не прочитан' 'Wi-Fi signal not read')
                      Detail = (NL 'Windows 11 показывает сигнал и канал только при разрешённой геолокации (Параметры → Конфиденциальность → Расположение).' `
                                   'Windows 11 shows signal and channel only when location is allowed (Settings → Privacy → Location).') })
        }

        # энергосбережение Wi-Fi в схеме питания
        $ps = Get-WifiPowerSaving
        if ($null -ne $ps -and $ps -gt 0) {
            $f.Add(@{ Sev = 2; Title = (NL 'Энергосбережение Wi-Fi включено' 'Wi-Fi power saving is on')
                      Detail = (NL 'Адаптер засыпает между пакетами и просыпается с задержкой — типичная причина скачков на Wi-Fi.' `
                                   'The adapter dozes between packets and wakes up late — a classic cause of Wi-Fi spikes.')
                      Action = (NL 'Поставить «Максимальная производительность» для Wi-Fi в текущей схеме питания (от сети).' 'Set Wi-Fi to Maximum Performance in the current power plan (on AC).')
                      Fix    = @{ Kind = 'wifips' } })
        }

        # агрессивность роуминга и предпочитаемый диапазон в свойствах адаптера
        $a = $Ctx.Adapter
        $roam = Get-NetPropChange -Adapter $a -NameRegex 'Roam|Роуминг' -WantRegex 'Lowest|Самый низкий|Наименьш|Минимальн'
        if ($roam) {
            $f.Add(@{ Sev = 2; Title = (NL "Роуминг Wi-Fi: «$($roam.OldText)»" "Wi-Fi roaming: '$($roam.OldText)'")
                      Detail = (NL 'Адаптер то и дело ищет точку доступа получше — во время поиска пинг прыгает.' 'The adapter keeps scanning for a better access point — ping jumps while it scans.')
                      Action = (NL "Поставить «$($roam.NewText)». Wi-Fi переподключится на несколько секунд." "Set '$($roam.NewText)'. Wi-Fi reconnects for a few seconds.")
                      Fix    = @{ Kind = 'adv'; Adapter = $a.Name; Changes = @($roam) } })
        }
        $band = Get-NetPropChange -Adapter $a -NameRegex 'Prefer.*Band|Предпочит.*диапазон' -WantRegex '5\s?G|5\s?ГГц|5\s?GHz'
        if ($band) {
            $f.Add(@{ Sev = 1; Title = (NL "Предпочитаемый диапазон: «$($band.OldText)»" "Preferred band: '$($band.OldText)'")
                      Detail = (NL 'Адаптер может цепляться к 2.4 ГГц, где больше помех.' 'The adapter may stick to 2.4 GHz, which has more interference.')
                      Action = (NL "Поставить «$($band.NewText)». Wi-Fi переподключится." "Set '$($band.NewText)'. Wi-Fi reconnects.")
                      Fix    = @{ Kind = 'adv'; Adapter = $a.Name; Changes = @($band) } })
        }
    }

    # энергосбережение в свойствах сетевых карт (для кабеля — Green Ethernet, EEE)
    foreach ($ad in $Ctx.Physical) {
        $ch = @(Get-NetEnergyProps $ad)
        if ($ch.Count -eq 0) { continue }
        $active = $Ctx.Adapter -and $ad.ifIndex -eq $Ctx.Adapter.ifIndex
        $names = ($ch | ForEach-Object { $_.Name }) -join ', '
        $adName = $ad.Name
        $f.Add(@{ Sev = $(if ($active) { 2 } else { 1 })
                  Title = (NL "Энергосбережение сетевой карты «$adName»" "Power saving on adapter '$adName'")
                  Detail = $(if ($active) { NL "Включено: $names. Карта экономит энергию в паузах и просыпается с задержкой." "On: $names. The card saves power between packets and wakes up late." }
                             else { NL "Включено: $names. Сейчас карта не используется — пригодится, когда подключите кабель." "On: $names. The card is not in use now — useful once you plug in a cable." })
                  Action = (NL "Выключить: $names. Карта перезапустится на несколько секунд." "Turn off: $names. The card restarts for a few seconds.")
                  Fix    = @{ Kind = 'adv'; Adapter = $adName; Changes = $ch } })
    }

    # торренты и фоновая загрузка
    $tor = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $script:TorrentProcs -contains $_.ProcessName.ToLower() })
    if ($tor.Count -gt 0) {
        $tn = ($tor | ForEach-Object { $_.ProcessName } | Select-Object -Unique) -join ', '
        $f.Add(@{ Sev = 2; Title = (NL "Запущен торрент-клиент: $tn" "Torrent client running: $tn")
                  Detail = (NL 'Раздача и загрузка забивают канал, особенно отдача — пинг растёт у всех в доме.' 'Seeding and downloading fill the line, upload especially — ping rises for everyone at home.')
                  Action = (NL "Закрыть $tn. Загрузки остановятся, при следующем запуске продолжатся." "Close $tn. Downloads stop and resume next time you open it.")
                  Fix    = @{ Kind = 'kill'; Names = @($tor | ForEach-Object { $_.ProcessName } | Select-Object -Unique) } })
    }
    if ($Base.Mbps -gt 2) {
        $top = @(Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue | Group-Object OwningProcess | Sort-Object Count -Descending |
                 Select-Object -First 5 | ForEach-Object { $p = Get-Process -Id ([int]$_.Name) -ErrorAction SilentlyContinue; if ($p) { $p.ProcessName } }) -join ', '
        $f.Add(@{ Sev = 2; Title = (NL "Во время замера шёл фоновый трафик: $($Base.Mbps) Мбит/с" "Background traffic during the test: $($Base.Mbps) Mbit/s")
                  Detail = (NL "Что-то качает или отдаёт в фоне (обновления, лаунчеры, облако). Больше всего соединений у: $top." `
                               "Something is downloading or uploading in the background (updates, launchers, cloud). Most connections: $top.") })
    }

    # Оптимизация доставки — раздача обновлений
    $doKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'
    $doVal = (Get-ItemProperty $doKey -Name DODownloadMode -ErrorAction SilentlyContinue).DODownloadMode
    if ($doVal -ne 0 -and $doVal -ne 99 -and $doVal -ne 100) {
        $f.Add(@{ Sev = 1; Title = (NL 'Windows может раздавать обновления другим ПК' 'Windows may share updates with other PCs')
                  Detail = (NL 'Оптимизация доставки отдаёт скачанные обновления через ваш канал — во время раздачи растёт пинг.' 'Delivery Optimization uploads updates through your line — ping rises while it does.')
                  Action = (NL 'Качать обновления только с серверов Microsoft, ничего не раздавать.' 'Download updates from Microsoft only, share nothing.')
                  Fix    = @{ Kind = 'reg'; Path = $doKey; Name = 'DODownloadMode'; Value = 0 } })
    }

    # TCP: автонастройка окна приёма
    $tcp = Get-NetTCPSetting -SettingName Internet -ErrorAction SilentlyContinue
    if ($tcp -and $tcp.AutoTuningLevelLocal -and [string]$tcp.AutoTuningLevelLocal -ne 'Normal') {
        $lvl = [string]$tcp.AutoTuningLevelLocal
        $f.Add(@{ Sev = 1; Title = (NL "Автонастройка TCP: $lvl" "TCP auto-tuning: $lvl")
                  Detail = (NL 'Нестандартное значение (обычно от «твикеров»): скорость загрузки ограничена, загрузки идут рывками.' 'A non-default value (usually from tweakers): downloads are capped and bursty.')
                  Action = (NL 'Вернуть стандартное значение Normal.' 'Restore the default, Normal.')
                  Fix    = @{ Kind = 'tcp'; Old = $lvl.ToLower() } })
    }

    # DNS
    if ($null -ne $DnsMs -and $DnsMs -gt 80) {
        $f.Add(@{ Sev = 1; Title = (NL "DNS отвечает медленно: $DnsMs мс" "DNS is slow: $DnsMs ms")
                  Detail = (NL 'Пинг в играх от DNS не зависит, но сайты и подключение к серверам начинаются с задержкой.' 'Game ping does not depend on DNS, but sites and server connections start late.')
                  Action = (NL 'Поставить DNS Google 8.8.8.8 с шифрованием (DoH) на Wi-Fi и Ethernet.' 'Set Google DNS 8.8.8.8 with encryption (DoH) on Wi-Fi and Ethernet.')
                  Fix    = @{ Kind = 'dns' } })
    }

    # Нагрузка (bufferbloat)
    if ($Load -and $Load.inet -and $inet -and $null -ne $Load.inet.Median -and $null -ne $inet.Median) {
        $grow = $Load.inet.Median - $inet.Median
        if ($grow -gt 30) {
            $f.Add(@{ Sev = $(if ($grow -gt 100) { 3 } else { 2 })
                      Title = (NL "Пинг под нагрузкой растёт на $grow мс (bufferbloat)" "Ping under load grows by $grow ms (bufferbloat)")
                      Detail = (NL 'Когда кто-то качает (вы, родные, обновления), роутер копит очередь пакетов и игра ждёт. С компьютера это не лечится: включите в роутере QoS / SQM / «Умную очередь» или ограничьте скорость торрентов на 80–90% от тарифа.' `
                                   'When someone downloads (you, family, updates), the router queues packets and the game waits. Not fixable from the PC: enable QoS / SQM / Smart Queue on the router or cap torrent speed at 80–90% of your plan.') })
        }
    }

    return @($f | Sort-Object { -$_.Sev })
}

# Выполнить исправление. Возвращает запись для отката (или $null, если откатывать нечего).
function Invoke-NetFix {
    param($Fix)
    switch ($Fix.Kind) {
        'wifips' { $old = Get-WifiPowerSaving; Set-WifiPowerSaving 0; return @{ Type = 'wifips'; Old = $old } }
        'adv'    { Set-NetAdvProps -AdapterName $Fix.Adapter -Changes $Fix.Changes; return @{ Type = 'adv'; Adapter = $Fix.Adapter; Changes = @($Fix.Changes) } }
        'kill'   {
            foreach ($n in $Fix.Names) {
                if (Test-DryRun) { Write-Log "stop process $n" 'DRY' } else { Stop-Process -Name $n -Force -ErrorAction SilentlyContinue }
            }
            return $null
        }
        'reg'    {
            $old = (Get-ItemProperty $Fix.Path -Name $Fix.Name -ErrorAction SilentlyContinue).($Fix.Name)
            Set-RegValue $Fix.Path $Fix.Name $Fix.Value
            return @{ Type = 'reg'; Path = $Fix.Path; Name = $Fix.Name; Old = $old }
        }
        'tcp'    { Invoke-External 'netsh' @('int', 'tcp', 'set', 'global', 'autotuninglevel=normal') | Out-Null; return @{ Type = 'tcp'; Old = $Fix.Old } }
        'dns'    { $old = Get-NetDnsState; Set-DnsWithDoh -Provider 'google'; return @{ Type = 'dns'; Old = $old } }
    }
}

# Где проблема: до роутера (дом, Wi-Fi) или дальше (провайдер, маршрут)
function Get-NetVerdict {
    param($Base, [switch]$InetUnreliable)
    $gw = $Base.gw; $inet = $Base.inet
    $gwBad   = $gw -and ($gw.Loss -gt 0 -or $gw.Spikes -gt 2 -or ($gw.P95 -gt 30))
    $inetBad = (-not $InetUnreliable) -and $inet -and ($inet.Loss -gt 1 -or $inet.Spikes -gt 2 -or ($inet.Jitter -gt 10))
    if ($gwBad)   { return @{ Color = 'Red';    Text = (NL 'Скачки и потери уже до роутера — проблема дома: Wi-Fi, сетевая карта или сам роутер.' 'Spikes and loss already happen before the router — the problem is at home: Wi-Fi, the network card or the router.') } }
    if ($inetBad) { return @{ Color = 'Yellow'; Text = (NL 'До роутера всё ровно, скачки дальше — у провайдера, на маршруте или в VPN.' 'Clean up to the router, spikes further out — at the ISP, along the route or in the VPN.') } }
    if ($InetUnreliable) { return @{ Color = 'Yellow'; Text = (NL 'До роутера всё ровно. Про интернет судить нельзя: замер шёл через VPN.' 'Clean up to the router. The internet part cannot be judged: the test went through the VPN.') } }
    return @{ Color = 'Green'; Text = (NL 'Во время замера сеть была стабильной. Если скачки бывают время от времени, повторите замер в момент, когда они есть.' 'The network was stable during the test. If spikes come and go, repeat the test while they happen.') }
}

# ---------- «До и после» ----------

function Show-NetCompare {
    param($Before, $After, $DnsBefore, $DnsAfter, $LoadBefore, $LoadAfter)
    Out-Net ''
    Out-Net (NL '  Сравнение «до и после» (меньше — лучше)' '  Before and after (lower is better)') 'Cyan'
    Out-Net ('  {0,-34} {1,10} {2,10}' -f '', (NL 'до' 'before'), (NL 'после' 'after')) 'DarkGray'
    $rows = @()
    foreach ($t in @(@('gw', (NL 'Роутер' 'Router')), @('inet', (NL 'Интернет' 'Internet')))) {
        $b = $Before[$t[0]]; $a = $After[$t[0]]
        if (-not $b -or -not $a) { continue }
        $pre = "$($t[1]): "
        $rows += , @(($pre + (NL 'обычный пинг, мс' 'typical ping, ms')), $b.Median, $a.Median)
        $rows += , @(($pre + (NL '95% пингов до, мс' '95% of pings under, ms')), $b.P95, $a.P95)
        $rows += , @(($pre + (NL 'максимум, мс' 'max, ms')), $b.Max, $a.Max)
        $rows += , @(($pre + (NL 'джиттер, мс' 'jitter, ms')), $b.Jitter, $a.Jitter)
        $rows += , @(($pre + (NL 'потери, %' 'loss, %')), $b.Loss, $a.Loss)
        $rows += , @(($pre + (NL 'скачков' 'spikes')), $b.Spikes, $a.Spikes)
    }
    if ($null -ne $DnsBefore -and $null -ne $DnsAfter) { $rows += , @((NL 'DNS, мс' 'DNS, ms'), $DnsBefore, $DnsAfter) }
    if ($LoadBefore -and $LoadAfter -and $LoadBefore.inet -and $LoadAfter.inet) {
        $rows += , @((NL 'Пинг под нагрузкой, мс' 'Ping under load, ms'), $LoadBefore.inet.Median, $LoadAfter.inet.Median)
    }
    foreach ($r in $rows) {
        $b = $r[1]; $a = $r[2]
        $col = 'Gray'
        if ($null -ne $b -and $null -ne $a) {
            $d = [double]$a - [double]$b; $base = [math]::Max(1.0, [math]::Abs([double]$b))
            if ($d / $base -le -0.1 -and $d -le -1) { $col = 'Green' } elseif ($d / $base -ge 0.1 -and $d -ge 1) { $col = 'Red' }
        }
        Out-Net ('  {0,-34} {1,10} {2,10}' -f $r[0], $(if ($null -eq $b) { '—' } else { $b }), $(if ($null -eq $a) { '—' } else { $a })) $col
    }
    Out-Net (NL '  Зелёное — стало лучше, красное — хуже. Wi-Fi меняется от минуты к минуте: если разница маленькая, повторите замер.' `
                '  Green — better, red — worse. Wi-Fi varies minute to minute: if the difference is small, run the test again.') 'DarkGray'
}

# ---------- Откат ----------

function Undo-NetworkFixes {
    param([string]$File)
    # ConvertFrom-Json в PowerShell 5.1 отдаёт массив одним объектом — разворачиваем
    $json = Get-Content $File -Raw -Encoding UTF8 | ConvertFrom-Json
    $recs = @($json | ForEach-Object { $_ })
    [array]::Reverse($recs)
    foreach ($r in $recs) {
        try {
            switch ($r.Type) {
                'wifips' { if ($null -ne $r.Old) { Set-WifiPowerSaving ([int]$r.Old) } }
                'adv'    { Set-NetAdvProps -AdapterName $r.Adapter -Changes @($r.Changes) -Undo }
                'reg'    { if ($null -eq $r.Old) { Remove-RegValue $r.Path $r.Name } else { Set-RegValue $r.Path $r.Name ([int]$r.Old) } }
                'tcp'    { Invoke-External 'netsh' @('int', 'tcp', 'set', 'global', "autotuninglevel=$($r.Old)") | Out-Null }
                'dns'    {
                    foreach ($d in @($r.Old)) {
                        if (Test-DryRun) { Write-Log "dns  $($d.Name) ← $(if ($d.Static) { @($d.Servers) -join ', ' } else { 'DHCP' })" 'DRY'; continue }
                        if ($d.Static) { Set-DnsClientServerAddress -InterfaceIndex $d.Index -ServerAddresses @($d.Servers) -ErrorAction SilentlyContinue }
                        else { Set-DnsClientServerAddress -InterfaceIndex $d.Index -ResetServerAddresses -ErrorAction SilentlyContinue }
                    }
                }
            }
            Write-Log "$(NL 'Откат' 'Undo'): $($r.Type)" 'OK'
        } catch { Write-Log "$(NL 'Откат' 'Undo') $($r.Type): $($_.Exception.Message)" 'WARN' }
    }
    if (-not (Test-DryRun)) { Rename-Item $File ($File -replace '\.json$', '.undone.json') -ErrorAction SilentlyContinue }
}

# Ждём, пока сеть вернётся после перезапуска адаптера
function Wait-NetBack {
    param([string]$Gateway, [int]$Seconds = 40)
    if (-not $Gateway) { Start-Sleep -Seconds 5; return }
    $ping = New-Object System.Net.NetworkInformation.Ping
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Start-Sleep -Seconds 3
    while ($sw.Elapsed.TotalSeconds -lt $Seconds) {
        try { if ($ping.Send($Gateway, 1000).Status -eq 'Success') { Start-Sleep -Seconds 3; return } } catch {}
        Start-Sleep -Seconds 1
    }
}

# ---------- Точка входа ----------

function Invoke-NetworkCheck {
    param($Config)
    $nc      = Get-Cfg $Config 'netcheck'
    $seconds = [int](Get-Cfg $nc 'seconds' 60)
    $target  = [string](Get-Cfg $nc 'target' '8.8.8.8')
    $logs    = Join-Path $Global:WDP_Root 'logs'
    if (-not (Test-Path $logs)) { New-Item -ItemType Directory -Path $logs -Force | Out-Null }
    $stamp   = Get-Date -Format 'yyyyMMdd_HHmmss'
    $script:NetReport = New-Object System.Collections.Generic.List[string]

    Clear-Host
    Out-Net (NL '  Диагностика сети: пинг, скачки, потери' '  Network diagnostics: ping, spikes, loss') 'Cyan'
    Out-Net ''

    # Прошлые исправления можно откатить
    $last = Get-ChildItem $logs -Filter 'network_undo_*.json' -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '\.undone\.' } |
            Sort-Object Name | Select-Object -Last 1
    if ($last) {
        Out-Net ((NL '  Есть исправления сети от {0}.' '  There are network fixes from {0}.') -f $last.LastWriteTime.ToString('dd.MM.yyyy HH:mm')) 'Gray'
        $k = Read-NetKey (NL '  [D] новая диагностика   [U] откатить те исправления   [Esc] назад: ' '  [D] new diagnostics   [U] undo those fixes   [Esc] back: ') @('D', 'U')
        if ($k -eq 'ESC') { return }
        if ($k -eq 'U') { Undo-NetworkFixes $last.FullName; Out-Net (NL '  Готово: настройки возвращены.' '  Done: settings restored.') 'Green'; return }
        Out-Net ''
    }

    # ===== 1. Диагностика =====
    Out-Net (NL '  1. Диагностика — ничего не меняется' '  1. Diagnostics — nothing is changed') 'White'
    $ctx = Get-NetContext
    if (-not $ctx.Adapter) { Out-Net (NL '  Нет активного подключения к сети.' '  No active network connection.') 'Red'; return }
    # VPN искажает замер (часть VPN отвечает на пинг сама) — просим выключить на время замера
    while ($ctx.VpnName) {
        Out-Net ((NL '  Включён VPN ({0}). Через него замер до интернета не настоящий — выключите VPN на время проверки.' `
                     '  VPN is on ({0}). Through it the internet test is not real — turn the VPN off for the check.') -f $ctx.VpnName) 'Yellow'
        $k = Read-NetKey (NL '  [R] выключил, проверить снова   [C] продолжить с VPN   [Esc] назад: ' '  [R] turned it off, check again   [C] continue with VPN   [Esc] back: ') @('R', 'C')
        if ($k -eq 'ESC') { return }
        if ($k -eq 'C') { break }
        $ctx = Get-NetContext
    }
    $a = $ctx.Adapter
    Out-Net ((NL '  Подключение: {0} — {1}, {2}' '  Connection: {0} — {1}, {2}') -f $a.Name, $a.InterfaceDescription, $a.LinkSpeed)
    $wifi = $null
    if ($ctx.IsWifi) {
        $wifi = Get-WifiInfo
        if ($wifi) { Out-Net ((NL '  Wi-Fi: «{0}», сигнал {1}%, {2}, канал {3}, {4}' '  Wi-Fi: "{0}", signal {1}%, {2}, channel {3}, {4}') -f $wifi.Ssid, $wifi.Signal, $wifi.Band, $wifi.Channel, $wifi.Radio) }
    }
    Out-Net ((NL '  Роутер: {0}   Интернет: {1}' '  Router: {0}   Internet: {1}') -f $ctx.Gateway, $target)
    if ($ctx.VpnName) { Out-Net ((NL '  Внимание: включён VPN ({0}) — замер до интернета идёт через него.' '  Note: VPN is on ({0}) — the internet test goes through it.') -f $ctx.VpnName) 'Yellow' }
    Out-Net ''

    $doLoad = (Read-NetKey (NL '  Проверить пинг под нагрузкой? Скачает ~15 секунд трафика (100–200 МБ на быстром тарифе). [Y/n]: ' `
                               '  Test ping under load? Downloads ~15 seconds of traffic (100–200 MB on a fast plan). [Y/n]: ') @('Y', 'N')) -eq 'Y'
    $targets = [ordered]@{ gw = $ctx.Gateway; inet = $target }
    Out-Net ((NL '  Замер {0} с. Пока идёт замер, ничего не качайте и не запускайте игры.' '  Measuring for {0} s. Do not download or play while it runs.') -f $seconds) 'DarkGray'
    $before = Measure-NetLatency -Targets $targets -Seconds $seconds -Label (NL 'Замер' 'Measuring') -Adapter $a
    $dnsBefore = Measure-DnsTime
    $loadBefore = $null
    if ($doLoad) { $loadBefore = Measure-NetLoad -Targets $targets -Seconds 15 -Adapter $a }

    Out-Net ''
    Out-Net (NL '  Результат' '  Results') 'White'
    Out-Net (Format-NetStats (NL 'Роутер  ' 'Router  ') $before.gw)
    Out-Net (Format-NetStats (NL 'Интернет' 'Internet') $before.inet)
    if ($null -ne $dnsBefore) { Out-Net ((NL '  DNS: {0} мс на запрос' '  DNS: {0} ms per lookup') -f $dnsBefore) }
    if ($loadBefore) {
        if ($loadBefore.DownloadMbps -gt 0) {
            Out-Net ((NL '  Под нагрузкой ({0} Мбит/с): интернет обычно {1} мс, максимум {2} мс' '  Under load ({0} Mbit/s): internet typical {1} ms, max {2} ms') -f $loadBefore.DownloadMbps, $loadBefore.inet.Median, $loadBefore.inet.Max)
        } else { Out-Net (NL '  Пинг под нагрузкой: не удалось скачать тестовый файл — пропущено.' '  Ping under load: could not download the test file — skipped.') 'DarkGray'; $loadBefore = $null }
    }
    $inetFake = $ctx.VpnName -and $before.inet -and $before.gw -and $null -ne $before.inet.Median -and $before.inet.Median -le $before.gw.Median
    if ($inetFake) { Out-Net (NL '  Пинг до интернета меньше, чем до роутера, — на него отвечает VPN, эти цифры не настоящие.' '  Internet ping is lower than router ping — the VPN answers it, these numbers are not real.') 'Yellow' }
    $v = Get-NetVerdict $before -InetUnreliable:([bool]$ctx.VpnName)
    Out-Net ''
    Out-Net ('  ' + $v.Text) $v.Color

    $findings = @(Get-NetFindings -Ctx $ctx -Base $before -Load $loadBefore -DnsMs $dnsBefore -Wifi $wifi)
    Out-Net ''
    Out-Net (NL '  Что может вызывать скачки' '  What may cause spikes') 'White'
    if ($findings.Count -eq 0) { Out-Net (NL '  Ничего подозрительного не найдено.' '  Nothing suspicious found.') 'Green' }
    $sevName = @{ 3 = (NL 'сильно' 'major'); 2 = (NL 'заметно' 'notable'); 1 = (NL 'слабо' 'minor'); 0 = (NL 'к сведению' 'info') }
    $sevCol  = @{ 3 = 'Red'; 2 = 'Yellow'; 1 = 'Gray'; 0 = 'DarkGray' }
    $i = 0
    foreach ($x in $findings) {
        $i++
        Out-Net ("  {0}. [{1}] {2}{3}" -f $i, $sevName[[int]$x.Sev], $x.Title, $(if ($x.Fix) { (NL '  — можно исправить' '  — fixable') } else { '' })) $sevCol[[int]$x.Sev]
        Out-Net ("     $($x.Detail)") 'DarkGray'
    }

    # ===== 2. Исправления по одному =====
    $fixes = @($findings | Where-Object { $_.Fix })
    $undo = New-Object System.Collections.Generic.List[object]
    $applied = @()
    if ($fixes.Count -gt 0) {
        Out-Net ''
        $go = Read-NetKey ((NL '  2. Исправления: {0} шт., предложу по одному. Начать? [Y/n]: ' '  2. Fixes: {0}, offered one by one. Start? [Y/n]: ') -f $fixes.Count) @('Y', 'N')
        if ($go -eq 'Y') {
            $n = 0
            foreach ($x in $fixes) {
                $n++
                Out-Net ''
                Out-Net ("  ({0}/{1}) {2}" -f $n, $fixes.Count, $x.Title) 'White'
                Out-Net ("     $($x.Detail)") 'DarkGray'
                Out-Net ("     $(NL 'Что сделаю' 'What I will do'): $($x.Action)") 'Gray'
                $k = Read-NetKey (NL '     [Y] применить   [N] пропустить   [Q] хватит: ' '     [Y] apply   [N] skip   [Q] stop: ') @('Y', 'N', 'Q')
                if ($k -eq 'Q' -or $k -eq 'ESC') { break }
                if ($k -ne 'Y') { continue }
                try {
                    $rec = Invoke-NetFix $x.Fix
                    if ($rec) { $undo.Add($rec) }
                    $applied += $x.Title
                    Out-Net (NL '     Применено.' '     Applied.') 'Green'
                } catch { Out-Net ("     $(NL 'Не получилось' 'Failed'): $($_.Exception.Message)") 'Red' }
            }
        }
    }

    # ===== 3. Замер «после» =====
    if ($applied.Count -gt 0) {
        if ($undo.Count -gt 0 -and -not (Test-DryRun)) {
            $undoFile = Join-Path $logs "network_undo_$stamp.json"
            [IO.File]::WriteAllText($undoFile, (ConvertTo-Json @($undo.ToArray()) -Depth 6), (New-Object Text.UTF8Encoding $false))
        }
        Out-Net ''
        if (Test-DryRun) {
            Out-Net (NL '  Тестовый прогон: ничего не изменено, замер «после» пропущен.' '  Dry run: nothing changed, the "after" test is skipped.') 'Magenta'
        } else {
            Out-Net (NL '  3. Замер «после»' '  3. The "after" test') 'White'
            Out-Net (NL '  Жду, пока сеть переподключится...' '  Waiting for the network to come back...') 'DarkGray'
            Wait-NetBack -Gateway $ctx.Gateway
            $after = Measure-NetLatency -Targets $targets -Seconds $seconds -Label (NL 'Замер' 'Measuring') -Adapter $a
            $dnsAfter = Measure-DnsTime
            $loadAfter = $null
            if ($loadBefore) { $loadAfter = Measure-NetLoad -Targets $targets -Seconds 15 -Adapter $a; if ($loadAfter.DownloadMbps -le 0) { $loadAfter = $null } }
            Show-NetCompare -Before $before -After $after -DnsBefore $dnsBefore -DnsAfter $dnsAfter -LoadBefore $loadBefore -LoadAfter $loadAfter
            if ($undo.Count -gt 0) { Out-Net (NL '  Вернуть как было: снова откройте «Диагностику сети» и нажмите U.' '  To revert: open Network diagnostics again and press U.') 'DarkGray' }
        }
    } elseif ($fixes.Count -gt 0) {
        Out-Net ''
        Out-Net (NL '  Ничего не применено — замер «после» не нужен.' '  Nothing applied — no "after" test needed.') 'DarkGray'
    }

    $reportFile = Join-Path $logs "network_$stamp.txt"
    try { [IO.File]::WriteAllLines($reportFile, $script:NetReport, (New-Object Text.UTF8Encoding $true)) } catch {}
    Write-Host ''
    Write-Host ((NL '  Отчёт: {0}' '  Report: {0}') -f $reportFile) -ForegroundColor DarkGray
    $script:NetReport = $null
}
