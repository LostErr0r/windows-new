# ============================================================
#  System.ps1 — питание и системные параметры
# ============================================================

# powercfg с предупреждением в лог, если команда не прошла
function Invoke-PowerCfg {
    param([string[]]$Arguments)
    $code = Invoke-External 'powercfg' $Arguments
    if ($code -ne 0) { Write-Log "powercfg $($Arguments -join ' ') — код $code" 'WARN' }
}

# Копия скрытой схемы «Максимальная производительность» под постоянным GUID:
# саму скрытую схему (e9a42b02-...) включить нельзя, а копия без GUID получала бы случайный.
$script:UltimateBase = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
$script:UltimateCopy = '5a1e7d2c-9b3f-4c8e-a1d4-7e2f6c0b9a51'

# DNS с шифрованием (DoH) на всех физических адаптерах (Wi-Fi, Ethernet; VPN и виртуальные не трогаем)
$script:DnsProviders = @{
    google     = @{ Servers = @('8.8.8.8', '8.8.4.4', '2001:4860:4860::8888', '2001:4860:4860::8844')
                    Template = 'https://dns.google/dns-query' }
    cloudflare = @{ Servers = @('1.1.1.1', '1.0.0.1', '2606:4700:4700::1111', '2606:4700:4700::1001')
                    Template = 'https://cloudflare-dns.com/dns-query' }
}

function Set-DnsWithDoh {
    param([string]$Provider)
    $p = $script:DnsProviders[$Provider.ToLower()]
    if (-not $p) { Write-Log "Неизвестный DNS '$Provider' (допустимо: google, cloudflare)" 'WARN'; return }
    $adapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)
    if ($adapters.Count -eq 0) { Write-Log 'Физические сетевые адаптеры не найдены' 'WARN'; return }
    if (Test-DryRun) {
        Write-Log "DoH $($p.Template) для $($p.Servers -join ', ')" 'DRY'
        foreach ($a in $adapters) { Write-Log "dns  $($a.Name) = $($p.Servers -join ', ')" 'DRY' }
        return
    }
    # 1. DoH: шифровать запросы к этим серверам автоматически. Если DoH недоступен — обычный DNS,
    #    чтобы интернет не пропал (AllowFallbackToUdp).
    foreach ($ip in $p.Servers) {
        try {
            if (Get-DnsClientDohServerAddress -ServerAddress $ip -ErrorAction SilentlyContinue) {
                Set-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $p.Template -AutoUpgrade $true -AllowFallbackToUdp $true -ErrorAction Stop | Out-Null
            } else {
                Add-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $p.Template -AutoUpgrade $true -AllowFallbackToUdp $true -ErrorAction Stop | Out-Null
            }
        } catch { Write-Log "DoH для $ip не настроен: $($_.Exception.Message)" 'WARN' }
    }
    # 2. Адреса DNS на адаптерах
    foreach ($a in $adapters) {
        try {
            Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $p.Servers -ErrorAction Stop
            Write-Log "DNS $($a.Name): $($p.Servers -join ', ')" 'OK'
        } catch { Write-Log "DNS $($a.Name): $($_.Exception.Message)" 'WARN' }
    }
    Clear-DnsClientCache -ErrorAction SilentlyContinue
}

function Invoke-SystemModule {
    param($Config)
    $cfg = Get-Cfg $Config 'system'
    if (-not (Get-Cfg $cfg 'enabled' $true)) { Write-Log 'Модуль system выключен в конфиге' 'WARN'; return }

    # ---------- Питание ----------
    $plan = [string](Get-Cfg $cfg 'powerPlan' '')
    if ($plan) {
        Invoke-Step "План питания: $plan" {
            switch ($plan.ToLower()) {
                'balanced' { Invoke-PowerCfg @('/setactive','381b4222-f694-41f0-9685-ff5bb260df2e') }
                'high'     { Invoke-PowerCfg @('/setactive','8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c') }
                'ultimate' {
                    # Схема «Максимальная производительность» скрыта — один раз копируем её под своим GUID
                    $out = & powercfg /list 2>$null
                    if (-not ($out -match $script:UltimateCopy)) {
                        Invoke-PowerCfg @('/duplicatescheme', $script:UltimateBase, $script:UltimateCopy)
                    }
                    Invoke-PowerCfg @('/setactive', $script:UltimateCopy)
                }
                default    { Write-Log "Неизвестный план питания '$plan' (допустимо: balanced, high, ultimate)" 'WARN' }
            }
        }
    }

    $mon = Get-Cfg $cfg 'monitorTimeoutMinutesAC' -1
    if ($mon -ge 0) { Invoke-Step "Отключение экрана (сеть): $mon мин" { Invoke-PowerCfg @('/change','monitor-timeout-ac',"$mon") } }
    $slp = Get-Cfg $cfg 'sleepTimeoutMinutesAC' -1
    if ($slp -ge 0) { Invoke-Step "Переход в сон (сеть): $slp мин"   { Invoke-PowerCfg @('/change','standby-timeout-ac',"$slp") } }

    if (Get-Cfg $cfg 'disableHibernation' $false) {
        Invoke-Step 'Отключение гибернации' { Invoke-PowerCfg @('/hibernate','off') }
    }
    if (Get-Cfg $cfg 'disableFastStartup' $false) {
        Invoke-Step 'Отключение быстрого запуска' {
            Set-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0
        }
    }

    # ---------- Системные параметры ----------
    if (Get-Cfg $cfg 'enableLongPaths' $true) {
        Invoke-Step 'Длинные пути (>260 символов)' {
            Set-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'LongPathsEnabled' 1
        }
    }
    if (Get-Cfg $cfg 'enableClipboardHistory' $true) {
        Invoke-Step 'История буфера обмена (Win+V)' {
            Set-RegValue 'HKCU:\Software\Microsoft\Clipboard' 'EnableClipboardHistory' 1
        }
    }
    if (Get-Cfg $cfg 'disableStickyKeysShortcut' $true) {
        Invoke-Step 'Отключение залипания клавиш по горячей клавише' {
            Set-RegValue 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '506' 'String'
            Set-RegValue 'HKCU:\Control Panel\Accessibility\ToggleKeys' 'Flags' '58' 'String'
            Set-RegValue 'HKCU:\Control Panel\Accessibility\Keyboard Response' 'Flags' '122' 'String'
        }
    }
    $dns = [string](Get-Cfg $cfg 'dns' '')
    if ($dns) { Invoke-Step "DNS: $dns (DoH)" { Set-DnsWithDoh -Provider $dns } }

    if (Get-Cfg $cfg 'verboseLogonStatus' $false) {
        Invoke-Step 'Подробные сообщения при входе' {
            Set-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'VerboseStatus' 1
        }
    }
    if (Get-Cfg $cfg 'excludeDriversFromWindowsUpdate' $false) {
        Invoke-Step 'Исключить драйверы из Windows Update' {
            Set-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' 1
        }
    }
    if (Get-Cfg $cfg 'developerMode' $false) {
        Invoke-Step 'Режим разработчика' {
            Set-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' 'AllowDevelopmentWithoutDevLicense' 1
        }
    }
}
