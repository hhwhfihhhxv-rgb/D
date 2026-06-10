# ============================================================
#  Cornner FiveM PvP Legit Performance Pack
#  สำหรับ Windows 10/11 | AMD Ryzen 7 9800X3D | RTX 5070 Ti
#  Version 1.0  |  Safe & Reversible
# ============================================================
#  วิธีรัน:
#    คลิกขวาที่ไฟล์ > "Run with PowerShell"  (แนะนำ Run as Admin)
#    หรือใน PowerShell Admin: .\Cornner_FiveM_PvP_Pack.ps1
#
#  วิธีกู้คืน:
#    เลือก [5] Restore จาก backup หรือดูไฟล์ที่
#    C:\ProgramData\CornnerPvP\backup_<timestamp>\restore_log.txt
# ============================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = "Continue"

# ─── Global paths ───────────────────────────────────────────
$script:BackupRoot  = "C:\ProgramData\CornnerPvP"
$script:SessionStamp = (Get-Date -Format "yyyyMMdd_HHmmss")
$script:BackupDir   = Join-Path $BackupRoot "backup_$($script:SessionStamp)"
$script:LogFile     = Join-Path $script:BackupDir "session_log.txt"
$script:RestoreLog  = Join-Path $script:BackupDir "restore_log.txt"
$script:IsAdmin     = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")

# ─── Colour helpers ─────────────────────────────────────────
function Write-Info  { param($m) Write-Host "  [INFO] $m"  -ForegroundColor Cyan }
function Write-OK    { param($m) Write-Host "  [ OK ] $m"  -ForegroundColor Green }
function Write-Warn  { param($m) Write-Host "  [WARN] $m"  -ForegroundColor Yellow }
function Write-Err   { param($m) Write-Host "  [ERR ] $m"  -ForegroundColor Red }
function Write-Step  { param($m) Write-Host "`n  >>> $m" -ForegroundColor Magenta }
function Write-Title { param($m)
    Write-Host ""
    Write-Host ("  " + ("─" * 60)) -ForegroundColor DarkCyan
    Write-Host "  $m" -ForegroundColor White
    Write-Host ("  " + ("─" * 60)) -ForegroundColor DarkCyan
}

# ─── Logging ────────────────────────────────────────────────
function Log { param($msg)
    $ts = Get-Date -Format "HH:mm:ss"
    $line = "[$ts] $msg"
    try {
        if (-not (Test-Path $script:BackupDir)) { $null = New-Item -Path $script:BackupDir -ItemType Directory -Force }
        Add-Content -Path $script:LogFile -Value $line -Encoding UTF8
    } catch {}
}

function RestoreEntry { param($key, $before, $after, $restoreCmd)
    $entry = "[RESTORE] KEY=$key | BEFORE=$before | AFTER=$after | CMD=$restoreCmd"
    try {
        if (-not (Test-Path $script:BackupDir)) { $null = New-Item -Path $script:BackupDir -ItemType Directory -Force }
        Add-Content -Path $script:RestoreLog -Value $entry -Encoding UTF8
    } catch {}
}

# ─── Admin check ────────────────────────────────────────────
function Assert-Admin {
    if (-not $script:IsAdmin) {
        Write-Warn "ไม่ได้ Run as Administrator — บางฟีเจอร์จะถูกข้ามไป"
        Write-Warn "Audit ยังทำได้, แต่การแก้ไขต้องการสิทธิ์ Admin"
        return $false
    }
    return $true
}

# ============================================================
#  SECTION 1 — BACKUP
# ============================================================
function Backup-All {
    Write-Step "สร้าง Backup ก่อนแก้ไข"
    $null = New-Item -Path $script:BackupDir -ItemType Directory -Force
    Log "=== SESSION START | Admin=$($script:IsAdmin) ==="

    # 1a. Registry keys ที่จะแตะ
    $regPaths = @(
        "HKCU:\SOFTWARE\Microsoft\GameBar",
        "HKCU:\System\GameConfigStore",
        "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile",
        "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games",
        "HKCU:\Control Panel\Desktop",
        "HKLM:\SYSTEM\CurrentControlSet\Services\TimedOperation",
        "HKLM:\SYSTEM\CurrentControlSet\Control\Power"
    )
    foreach ($rp in $regPaths) {
        try {
            $safe = $rp -replace '[:\\]','_' -replace '[^a-zA-Z0-9_]','_'
            $outFile = Join-Path $script:BackupDir "reg_$safe.reg"
            if (Test-Path $rp) {
                reg export ($rp -replace 'HKCU:','HKEY_CURRENT_USER' -replace 'HKLM:','HKEY_LOCAL_MACHINE') $outFile /y 2>$null
                Write-OK "Backup reg: $rp"
                Log "BACKUP REG: $rp -> $outFile"
            }
        } catch { Write-Warn "ข้าม backup: $rp" }
    }

    # 1b. Power plan ปัจจุบัน
    try {
        $activePlan = powercfg /getactivescheme 2>$null
        Set-Content -Path (Join-Path $script:BackupDir "powerplan_active.txt") -Value $activePlan -Encoding UTF8
        Log "BACKUP POWERPLAN: $activePlan"
        Write-OK "Backup power plan แล้ว"
    } catch { Write-Warn "ไม่สามารถ backup power plan ได้" }

    # 1c. Network adapter settings (readable props)
    try {
        $netInfo = Get-NetAdapter | Select-Object Name, InterfaceDescription, Status, LinkSpeed |
                   Format-Table -AutoSize | Out-String
        Set-Content -Path (Join-Path $script:BackupDir "network_adapters.txt") -Value $netInfo -Encoding UTF8
        Log "BACKUP NETWORK ADAPTERS"
        Write-OK "Backup network adapters แล้ว"
    } catch { Write-Warn "ไม่สามารถ backup network info ได้" }

    Write-OK "Backup เสร็จสิ้น -> $($script:BackupDir)"
    Log "BACKUP COMPLETE"
}

# ============================================================
#  SECTION 2 — AUDIT ONLY
# ============================================================
function Invoke-Audit {
    Write-Title "AUDIT MODE — ตรวจสภาพระบบ (ไม่แก้อะไร)"

    # CPU / GPU / RAM / OS
    Write-Step "System Info"
    try {
        $cpu = (Get-CimInstance Win32_Processor).Name
        $gpu = (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name
        $ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
        $os  = (Get-CimInstance Win32_OperatingSystem).Caption
        Write-Info "CPU : $cpu"
        Write-Info "GPU : $gpu"
        Write-Info "RAM : $ram GB"
        Write-Info "OS  : $os"
    } catch { Write-Warn "ดึง system info ไม่ได้บางส่วน" }

    # Power plan
    Write-Step "Power Plan"
    try {
        $plan = powercfg /getactivescheme 2>$null
        Write-Info "Active: $plan"
        $allPlans = powercfg /list 2>$null
        $allPlans | ForEach-Object { Write-Info $_ }
    } catch { Write-Warn "ดึง power plan ไม่ได้" }

    # Game Mode / GameBar / GameDVR
    Write-Step "Game Mode / GameBar / GameDVR"
    try {
        $gm   = (Get-ItemProperty "HKCU:\SOFTWARE\Microsoft\GameBar" -Name "AutoGameModeEnabled" -EA SilentlyContinue).AutoGameModeEnabled
        $gbar = (Get-ItemProperty "HKCU:\SOFTWARE\Microsoft\GameBar" -Name "ShowGameBar" -EA SilentlyContinue).ShowGameBar
        $dvr  = (Get-ItemProperty "HKCU:\System\GameConfigStore" -Name "GameDVR_Enabled" -EA SilentlyContinue).GameDVR_Enabled
        Write-Info "AutoGameMode   : $(if($null -eq $gm){'(ไม่ได้ตั้ง/Default)'}else{$gm})"
        Write-Info "ShowGameBar    : $(if($null -eq $gbar){'(ไม่ได้ตั้ง/Default)'}else{$gbar})"
        Write-Info "GameDVR_Enabled: $(if($null -eq $dvr){'(ไม่ได้ตั้ง/Default)'}else{$dvr})"
    } catch { Write-Warn "ดึง GameBar info ไม่ได้" }

    # HAGS
    Write-Step "Hardware-Accelerated GPU Scheduling (HAGS)"
    try {
        $hags = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" -Name "HwSchMode" -EA SilentlyContinue).HwSchMode
        if ($hags -eq 2) { Write-OK "HAGS: เปิดอยู่ (HwSchMode=2)" }
        elseif ($hags -eq 1) { Write-Warn "HAGS: ปิดอยู่ (HwSchMode=1)" }
        else { Write-Info "HAGS: ไม่ได้ตั้ง (Default)" }
    } catch { Write-Warn "ดึง HAGS ไม่ได้" }

    # USB Selective Suspend
    Write-Step "USB Selective Suspend"
    try {
        $usb = powercfg /query SCHEME_CURRENT 2aa0ec68-8928-4c17-b7c7-f63e4f8f0600 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 2>$null | Select-String "Current AC Power Setting Index"
        if ($usb) { Write-Info "USB Selective Suspend: $usb" }
        else { Write-Info "USB Selective Suspend: ไม่สามารถดึงค่าได้จาก powercfg" }
    } catch { Write-Warn "ดึง USB suspend ไม่ได้" }

    # Network adapters
    Write-Step "Network Adapters"
    try {
        Get-NetAdapter | Where-Object { $_.Status -eq "Up" } | ForEach-Object {
            Write-Info "$($_.Name) | $($_.InterfaceDescription) | $($_.LinkSpeed)"
        }
    } catch { Write-Warn "ดึง network adapter ไม่ได้" }

    # Autotuning
    Write-Step "TCP Autotuning (Receive Window)"
    try {
        $auto = netsh int tcp show global 2>$null | Select-String "Receive Window Auto-Tuning"
        Write-Info "AutoTuning: $auto"
    } catch {}

    # Running processes ที่เกี่ยวข้อง
    Write-Step "Relevant Running Processes"
    $keywords = @("FiveM","GTA","ReShade","NVIDIA","GeForce","nvcontainer","Discord","Steam","EpicGames","RivaTuner","MSI Afterburner","OBS","Razer","Logitech","iCUE","CORSAIR","SteelSeries","HWiNFO","CPU-Z","GPU-Z","TeamViewer","AnyDesk","Dropbox","OneDrive","GoogleDrive","Spotify","Chrome","Edge","Firefox")
    $procs = Get-Process | Where-Object { $name = $_.ProcessName; ($keywords | Where-Object { $name -match $_ }).Count -gt 0 } | Select-Object ProcessName, Id, CPU, WorkingSet
    if ($procs) {
        $procs | ForEach-Object {
            Write-Warn "  $($_.ProcessName.PadRight(25)) PID=$($_.Id)  RAM=$([math]::Round($_.WorkingSet/1MB,1))MB"
        }
    } else { Write-OK "ไม่พบ process น่าสังเกต" }

    Write-OK "Audit เสร็จสิ้น"
}

# ============================================================
#  SECTION 3 — PvP SAFE TUNE
# ============================================================
function Invoke-SafeTune {
    if (-not (Assert-Admin)) { Write-Err "ต้องการสิทธิ์ Admin สำหรับ Safe Tune"; return }
    Write-Title "PvP SAFE TUNE"
    Backup-All

    # 3a. Game Mode
    Write-Step "เปิด Windows Game Mode"
    try {
        $before = (Get-ItemProperty "HKCU:\SOFTWARE\Microsoft\GameBar" -Name "AutoGameModeEnabled" -EA SilentlyContinue).AutoGameModeEnabled
        Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\GameBar" -Name "AutoGameModeEnabled" -Value 1 -Type DWord -Force
        Log "SET AutoGameModeEnabled=1 (before=$before)"
        RestoreEntry "AutoGameModeEnabled" $before 1 "Set-ItemProperty -Path 'HKCU:\SOFTWARE\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value $before -Type DWord -Force"
        Write-OK "Game Mode เปิดแล้ว"
    } catch { Write-Err "เปิด Game Mode ไม่ได้: $_" }

    # 3b. ปิด Xbox Game Bar
    Write-Step "ปิด Xbox Game Bar (Show)"
    try {
        $before = (Get-ItemProperty "HKCU:\SOFTWARE\Microsoft\GameBar" -Name "ShowGameBar" -EA SilentlyContinue).ShowGameBar
        Set-ItemProperty -Path "HKCU:\SOFTWARE\Microsoft\GameBar" -Name "ShowGameBar" -Value 0 -Type DWord -Force
        Log "SET ShowGameBar=0 (before=$before)"
        RestoreEntry "ShowGameBar" $before 0 "Set-ItemProperty -Path 'HKCU:\SOFTWARE\Microsoft\GameBar' -Name 'ShowGameBar' -Value $before -Type DWord -Force"
        Write-OK "Xbox Game Bar ปิดแล้ว"
    } catch { Write-Err "ปิด Game Bar ไม่ได้: $_" }

    # 3c. ปิด GameDVR
    Write-Step "ปิด GameDVR Capture"
    try {
        $paths = @(
            @{ Path = "HKCU:\System\GameConfigStore"; Name = "GameDVR_Enabled"; Val = 0 },
            @{ Path = "HKCU:\System\GameConfigStore"; Name = "GameDVR_FSEBehaviorMode"; Val = 2 },
            @{ Path = "HKCU:\System\GameConfigStore"; Name = "Win32_AutoGameModeDefaultProfile"; Val = $null }
        )
        foreach ($p in $paths) {
            if ($null -eq $p.Val) { continue }
            $before = (Get-ItemProperty $p.Path -Name $p.Name -EA SilentlyContinue).($p.Name)
            Set-ItemProperty -Path $p.Path -Name $p.Name -Value $p.Val -Type DWord -Force
            Log "SET $($p.Name)=$($p.Val) (before=$before)"
            RestoreEntry $p.Name $before $p.Val "Set-ItemProperty -Path '$($p.Path)' -Name '$($p.Name)' -Value $before -Type DWord -Force"
        }
        Write-OK "GameDVR ปิดแล้ว"
    } catch { Write-Err "ปิด GameDVR ไม่ได้: $_" }

    # 3d. Power Plan — High Performance
    Write-Step "ตั้ง Power Plan: High Performance"
    try {
        $hpGuid = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"
        $result  = powercfg /setactive $hpGuid 2>&1
        if ($LASTEXITCODE -eq 0) {
            Log "POWER PLAN SET TO High Performance ($hpGuid)"
            Write-OK "High Performance power plan ตั้งแล้ว"
        } else {
            Write-Warn "High Performance GUID ไม่พบ ลอง Balanced..."
            powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e 2>$null
            Log "POWER PLAN FALLBACK TO Balanced"
            Write-Warn "ตั้ง Balanced แทน (High Performance ไม่มีในระบบ)"
        }
    } catch { Write-Err "ตั้ง power plan ไม่ได้: $_" }

    # 3e. ปิด USB Selective Suspend
    Write-Step "ปิด USB Selective Suspend (ทั้ง AC/DC)"
    try {
        powercfg /setacvalueindex SCHEME_CURRENT 2aa0ec68-8928-4c17-b7c7-f63e4f8f0600 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>$null
        powercfg /setdcvalueindex SCHEME_CURRENT 2aa0ec68-8928-4c17-b7c7-f63e4f8f0600 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>$null
        powercfg /setactive SCHEME_CURRENT 2>$null
        Log "USB Selective Suspend disabled (AC+DC)"
        Write-OK "USB Selective Suspend ปิดแล้ว"
    } catch { Write-Err "ปิด USB suspend ไม่ได้: $_" }

    # 3f. Multimedia SystemProfile — GPU Priority (สำหรับ Games task)
    Write-Step "ปรับ SystemProfile GPU Priority สำหรับ Games"
    try {
        $gamePath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games"
        if (-not (Test-Path $gamePath)) { $null = New-Item -Path $gamePath -Force }
        $beforeGpuPri = (Get-ItemProperty $gamePath -Name "GPU Priority" -EA SilentlyContinue)."GPU Priority"
        $beforePri    = (Get-ItemProperty $gamePath -Name "Priority" -EA SilentlyContinue)."Priority"
        $beforeSched  = (Get-ItemProperty $gamePath -Name "Scheduling Category" -EA SilentlyContinue)."Scheduling Category"
        Set-ItemProperty -Path $gamePath -Name "GPU Priority"         -Value 8  -Type DWord -Force
        Set-ItemProperty -Path $gamePath -Name "Priority"             -Value 6  -Type DWord -Force
        Set-ItemProperty -Path $gamePath -Name "Scheduling Category"  -Value "High" -Type String -Force
        Log "SystemProfile Games: GPU Priority=8, Priority=6, Scheduling=High"
        RestoreEntry "SystemProfile\Tasks\Games\GPU Priority" $beforeGpuPri 8 "Set-ItemProperty ... GPU Priority $beforeGpuPri"
        Write-OK "SystemProfile Games priority ตั้งแล้ว"
    } catch { Write-Err "ตั้ง SystemProfile ไม่ได้: $_" }

    # 3g. HAGS — ให้ผู้ใช้เลือกเอง
    Write-Step "Hardware-Accelerated GPU Scheduling (HAGS)"
    try {
        $hags = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" -Name "HwSchMode" -EA SilentlyContinue).HwSchMode
        $hagsStatus = if ($hags -eq 2) { "เปิดอยู่" } elseif ($hags -eq 1) { "ปิดอยู่" } else { "Default (ไม่ได้ตั้ง)" }
        Write-Info "HAGS ปัจจุบัน: $hagsStatus"
        Write-Info "HAGS มีผลต่าง RTX 5070 Ti ขึ้นกับ driver และ FiveM version"
        Write-Info "แนะนำ: เปิด HAGS ถ้าใช้ driver ล่าสุด + Windows 11"
        Write-Warn ">>> Script ไม่บังคับเปลี่ยน HAGS — ไปตั้งใน Settings > Display > Graphics > Change default graphics settings"
    } catch {}

    Write-OK "Safe Tune เสร็จสิ้น — กรุณา Restart เพื่อให้ค่าทั้งหมดมีผล"
    Log "SAFE TUNE COMPLETE"
}

# ============================================================
#  SECTION 4 — PvP AGGRESSIVE TUNE
# ============================================================
function Invoke-AggressiveTune {
    if (-not (Assert-Admin)) { Write-Err "ต้องการสิทธิ์ Admin สำหรับ Aggressive Tune"; return }
    Write-Title "PvP AGGRESSIVE TUNE"

    # ต้องรัน Safe Tune ก่อน
    Write-Info "Aggressive Tune จะรัน Safe Tune ก่อน..."
    Invoke-SafeTune

    # 4a. แนะนำ Startup ที่กิน resource
    Write-Step "ตรวจ Startup Items"
    try {
        $startups = Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location
        $heavyKeywords = @("Discord","Steam","EpicGames","Spotify","OneDrive","Teams","Zoom","Slack","Dropbox","GoogleDrive","iCloud","Skype","WeChat","Telegram","Origin","Battle.net","Uplay","Razer","Corsair","NZXT","HWiNFO","MSI Afterburner","RivaTuner","CPU-Z","GPU-Z")
        $found = $startups | Where-Object { $item = $_; ($heavyKeywords | Where-Object { $item.Name -match $_ -or $item.Command -match $_ }).Count -gt 0 }
        if ($found) {
            Write-Warn "พบ Startup ที่อาจกินเครื่อง (ไม่ได้ปิดเอง — แนะนำให้ปิดเองใน Task Manager > Startup):"
            $found | ForEach-Object { Write-Warn "  $($_.Name.PadRight(30)) | $($_.Command)" }
        } else { Write-OK "ไม่พบ Startup น่าเป็นห่วง" }
        Log "STARTUP CHECK DONE | Found=$($found.Count)"
    } catch { Write-Warn "ดึง startup info ไม่ได้" }

    # 4b. ปรับ Network Adapter — Power Saving
    Write-Step "ปรับ Network Adapter (ปิด Power Saving)"
    try {
        $adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" -and $_.InterfaceDescription -notmatch "Loopback|Virtual|VMware|VirtualBox|Hyper-V|Bluetooth" }
        foreach ($adapter in $adapters) {
            Write-Info "กำลังปรับ: $($adapter.Name)"
            try {
                # ปิด Green Ethernet / Energy Efficient Ethernet
                $advProps = @("*EEE","*GreenEthernet","*PowerSavingMode","*SelectiveSuspend","*WakeOnMagicPacket","*WakeOnPattern")
                foreach ($prop in $advProps) {
                    try {
                        Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $prop -RegistryValue 0 -EA Stop
                        Log "SET $($adapter.Name) $prop=0"
                        Write-OK "  $prop = Disabled"
                    } catch {}
                }
                # ปิด power management ผ่าน WMI path
                $pnpDev = Get-PnpDevice | Where-Object { $_.FriendlyName -eq $adapter.InterfaceDescription } | Select-Object -First 1
                if ($pnpDev) {
                    $devPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($pnpDev.InstanceId)\Device Parameters\Power Management"
                    # ไม่แตะ Registry ตรงนี้ เพราะ path ซับซ้อน — แค่แนะนำ
                    Write-Info "  แนะนำ: ปิด 'Allow computer to turn off this device to save power' ใน Device Manager"
                }
            } catch {}
        }
    } catch { Write-Warn "ปรับ network adapter ไม่ได้ทั้งหมด" }

    # 4c. Interrupt Moderation Check
    Write-Step "ตรวจ Interrupt Moderation"
    try {
        $adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" -and $_.InterfaceDescription -notmatch "Loopback|Virtual|VMware|VirtualBox|Hyper-V" }
        foreach ($adapter in $adapters) {
            try {
                $im = Get-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword "*InterruptModeration" -EA Stop
                Write-Info "$($adapter.Name) Interrupt Moderation: $($im.RegistryValue)"
                if ($im.RegistryValue -ne 0) {
                    Write-Warn "  แนะนำ: ลอง Disable Interrupt Moderation เพื่อลด latency (อาจเพิ่ม CPU usage นิดหน่อย)"
                    $choice = Read-Host "  ต้องการ Disable Interrupt Moderation สำหรับ $($adapter.Name) หรือไม่? (y/n)"
                    if ($choice -eq "y") {
                        Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword "*InterruptModeration" -RegistryValue 0 -EA SilentlyContinue
                        Log "SET $($adapter.Name) InterruptModeration=0"
                        Write-OK "  Disabled แล้ว"
                    }
                } else { Write-OK "  Interrupt Moderation: ปิดอยู่แล้ว" }
            } catch {}
        }
    } catch {}

    # 4d. RSS (Receive Side Scaling)
    Write-Step "ตรวจ Receive Side Scaling (RSS)"
    try {
        $adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" -and $_.InterfaceDescription -notmatch "Loopback|Virtual|VMware|VirtualBox|Hyper-V" }
        foreach ($adapter in $adapters) {
            try {
                $rss = Get-NetAdapterRss -Name $adapter.Name -EA Stop
                if ($rss.Enabled) { Write-OK "$($adapter.Name) RSS: Enabled (ดี)" }
                else { Write-Warn "$($adapter.Name) RSS: Disabled — แนะนำให้เปิด (Enable-NetAdapterRss -Name '$($adapter.Name)')" }
            } catch {}
        }
    } catch {}

    # 4e. TCP Autotuning — ตรวจแต่ไม่แก้ถาวร
    Write-Step "TCP Autotuning Check (ไม่แก้ถาวร)"
    try {
        $autoRes = netsh int tcp show global 2>$null
        $autoLine = ($autoRes | Select-String "Receive Window Auto-Tuning").ToString().Trim()
        Write-Info "TCP Autotuning: $autoLine"
        if ($autoLine -match "disabled") {
            Write-Warn "TCP Autotuning ถูกปิดอยู่ — อาจลด throughput บน connection เร็ว"
            Write-Warn "แนะนำ: netsh int tcp set global autotuninglevel=normal"
        } else { Write-OK "TCP Autotuning: ปกติ" }
    } catch {}

    # 4f. Network diagnostics — Ping / Packet Loss
    Write-Step "Network Latency & Packet Loss Test"
    $targets = @(
        @{ Host = "192.168.1.1"; Label = "Gateway (ลองก่อน)" },
        @{ Host = "1.1.1.1";     Label = "Cloudflare DNS" },
        @{ Host = "8.8.8.8";     Label = "Google DNS" }
    )
    # หา gateway จริง
    try {
        $gwIp = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" -EA SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
        if ($gwIp) { $targets[0].Host = $gwIp; $targets[0].Label = "Gateway ($gwIp)" }
    } catch {}

    foreach ($t in $targets) {
        Write-Info "`n  ทดสอบ $($t.Label) ($($t.Host)) — 20 packets..."
        try {
            $pingResults = Test-Connection -ComputerName $t.Host -Count 20 -EA SilentlyContinue
            if ($pingResults) {
                $times     = $pingResults | ForEach-Object { $_.ResponseTime }
                $avgMs     = [math]::Round(($times | Measure-Object -Average).Average, 1)
                $minMs     = ($times | Measure-Object -Minimum).Minimum
                $maxMs     = ($times | Measure-Object -Maximum).Maximum
                $lost      = 20 - $pingResults.Count
                $lossColor = if ($lost -eq 0) { "Green" } elseif ($lost -le 2) { "Yellow" } else { "Red" }
                Write-Host "    Avg=${avgMs}ms  Min=${minMs}ms  Max=${maxMs}ms  Loss=$lost/20" -ForegroundColor $lossColor
                Log "PING $($t.Host): avg=$avgMs min=$minMs max=$maxMs loss=$lost/20"
            } else {
                Write-Warn "    ไม่ได้รับ response จาก $($t.Host)"
                Log "PING $($t.Host): NO RESPONSE"
            }
        } catch { Write-Warn "    Test-Connection error: $_" }
    }

    Write-OK "Aggressive Tune เสร็จสิ้น"
    Log "AGGRESSIVE TUNE COMPLETE"
}

# ============================================================
#  SECTION 5 — FiveM Plugin Clean Check
# ============================================================
function Invoke-PluginCheck {
    Write-Title "FiveM Plugin Clean Check"

    $scanPaths = @(
        "$env:LOCALAPPDATA\FiveM\FiveM.app",
        "$env:LOCALAPPDATA\FiveM\FiveM.app\plugins",
        "$env:APPDATA\CitizenFX",
        "C:\Program Files\Epic Games\GTAV",
        "$env:LOCALAPPDATA\FiveM"
    )

    # ไฟล์ที่ต้องระวัง (DLL injection hooks ใน GTA root)
    $hookDlls = @("dxgi.dll","d3d11.dll","dinput8.dll","winmm.dll","version.dll","dsound.dll")

    # Risk patterns
    $highRiskNames  = @("hack","cheat","inject","bypass","aimbot","triggerbot","wallhack","esp","trainer","mod","kiddion","simple","menyoo","unknown")
    $medRiskNames   = @("reshade","enb","enblocal","enbseries","nve","gtavupscaler","shader","hook","proxy")
    $knownSafeFiles = @("readme","license","changelog","credits","config","settings","options","preset","fivem","citizen")
    $knownSafeExts  = @(".txt",".md",".log",".cfg",".xml",".json",".png",".jpg")

    $allResults = @()

    foreach ($scanPath in $scanPaths) {
        if (-not (Test-Path $scanPath)) { continue }
        Write-Step "สแกน: $scanPath"
        try {
            $files = Get-ChildItem -Path $scanPath -Recurse -File -Include "*.dll","*.asi","*.ini","*.exe" -EA SilentlyContinue |
                     Where-Object { $_.Length -gt 0 }
            foreach ($file in $files) {
                $riskLevel  = "Low"
                $riskReason = @()
                $nameLower  = $file.Name.ToLower()
                $ext        = $file.Extension.ToLower()
                $ageHours   = ((Get-Date) - $file.LastWriteTime).TotalHours

                # Hook DLL check
                if ($hookDlls -contains $nameLower) {
                    $riskLevel  = "High"
                    $riskReason += "Hook DLL ใน game path"
                }

                # ASI = High
                if ($ext -eq ".asi") {
                    $riskLevel  = "High"
                    $riskReason += "ASI file (direct game injection)"
                }

                # Known high risk names
                foreach ($kw in $highRiskNames) {
                    if ($nameLower -match $kw) {
                        $riskLevel  = "High"
                        $riskReason += "ชื่อไฟล์น่าสงสัย ($kw)"
                    }
                }

                # Medium risk: ReShade/ENB/Upscaler hook
                if ($riskLevel -ne "High") {
                    foreach ($kw in $medRiskNames) {
                        if ($nameLower -match $kw) {
                            $riskLevel  = "Medium"
                            $riskReason += "Hook/overlay/shader ($kw)"
                        }
                    }
                }

                # อยู่ใน Temp/Downloads/AppData ผิดที่
                $suspiciousPaths = @("temp","tmp","downloads","appdata\local\temp")
                foreach ($sp in $suspiciousPaths) {
                    if ($file.FullName.ToLower() -match $sp -and $ext -eq ".dll") {
                        if ($riskLevel -ne "High") { $riskLevel = "High" }
                        $riskReason += "DLL อยู่ใน path ผิดที่ ($sp)"
                    }
                }

                # ใหม่มาก (< 6 ชั่วโมง) แถมเป็น dll/asi
                if ($ageHours -lt 6 -and ($ext -eq ".dll" -or $ext -eq ".asi")) {
                    if ($riskLevel -eq "Low") { $riskLevel = "Medium" }
                    $riskReason += "ไฟล์ใหม่มาก (< 6h ago)"
                }

                # Signature check
                $sigStatus = "Unknown"
                try {
                    $sig = Get-AuthenticodeSignature -FilePath $file.FullName -EA Stop
                    $sigStatus = $sig.Status.ToString()
                    if ($sig.Status -ne "Valid" -and ($ext -eq ".dll" -or $ext -eq ".asi")) {
                        if ($riskLevel -ne "High") { $riskLevel = "Medium" }
                        $riskReason += "Signature: $sigStatus"
                    }
                } catch { $sigStatus = "Error" }

                # SHA256
                $sha256 = "N/A"
                try {
                    $sha256 = (Get-FileHash -Path $file.FullName -Algorithm SHA256 -EA Stop).Hash
                } catch {}

                # Color
                $color = switch ($riskLevel) {
                    "High"   { "Red" }
                    "Medium" { "Yellow" }
                    default  { "DarkGray" }
                }

                $entry = [PSCustomObject]@{
                    Risk       = $riskLevel
                    File       = $file.Name
                    Path       = $file.FullName
                    Size       = "$([math]::Round($file.Length/1KB,1)) KB"
                    Modified   = $file.LastWriteTime.ToString("yyyy-MM-dd HH:mm")
                    Signature  = $sigStatus
                    SHA256     = $sha256
                    Reason     = ($riskReason -join "; ")
                }
                $allResults += $entry

                if ($riskLevel -ne "Low") {
                    Write-Host ("  [{0,-6}] {1}" -f $riskLevel, $file.Name) -ForegroundColor $color
                    Write-Host ("           {0}" -f $file.FullName) -ForegroundColor DarkGray
                    if ($riskReason) { Write-Host ("           ⚠ {0}" -f ($riskReason -join " | ")) -ForegroundColor $color }
                }
            }
        } catch { Write-Warn "สแกน $scanPath ไม่ได้: $_" }
    }

    # สรุป
    $highCount   = ($allResults | Where-Object { $_.Risk -eq "High" }).Count
    $medCount    = ($allResults | Where-Object { $_.Risk -eq "Medium" }).Count
    Write-Host ""
    Write-Host "  ─── สรุปผลการสแกน ───────────────────────────────" -ForegroundColor DarkCyan
    Write-Host "  High Risk  : $highCount ไฟล์" -ForegroundColor $(if ($highCount -gt 0) {"Red"} else {"Green"})
    Write-Host "  Medium Risk: $medCount ไฟล์" -ForegroundColor $(if ($medCount -gt 0) {"Yellow"} else {"Green"})
    Write-Host "  Total Scan : $($allResults.Count) ไฟล์"
    if ($highCount -gt 0) {
        Write-Err "พบไฟล์ High Risk! ควรตรวจสอบและลบด้วยตัวเองก่อนเล่น FiveM"
    } else {
        Write-OK "ไม่พบไฟล์ High Risk"
    }
    Write-Warn "Script ไม่ลบไฟล์ให้ — กรุณาตรวจสอบ path ด้านบนด้วยตัวเอง"
    Log "PLUGIN CHECK: High=$highCount Medium=$medCount Total=$($allResults.Count)"

    # คืนค่าเพื่อใช้ใน Report
    $script:PluginScanResults = $allResults
}

# ============================================================
#  SECTION 6 — RESTORE
# ============================================================
function Invoke-Restore {
    Write-Title "RESTORE — กู้คืนจาก Backup"

    if (-not (Test-Path $script:BackupRoot)) {
        Write-Err "ไม่พบ backup root: $($script:BackupRoot)"
        return
    }

    # หา backup sessions
    $sessions = Get-ChildItem -Path $script:BackupRoot -Directory | Sort-Object Name -Descending
    if (-not $sessions) { Write-Err "ไม่พบ session backup ใดๆ"; return }

    Write-Info "Session ที่มี:"
    for ($i = 0; $i -lt $sessions.Count; $i++) {
        Write-Host "  [$($i+1)] $($sessions[$i].Name)" -ForegroundColor Cyan
    }
    $choice = Read-Host "`n  เลือก session (1-$($sessions.Count)) หรือ 0=ยกเลิก"
    if ($choice -eq "0" -or [string]::IsNullOrWhiteSpace($choice)) { return }

    $selIdx = [int]$choice - 1
    if ($selIdx -lt 0 -or $selIdx -ge $sessions.Count) { Write-Err "เลือกไม่ถูก"; return }
    $selSession = $sessions[$selIdx]

    Write-Step "กู้คืนจาก: $($selSession.FullName)"

    # Import .reg files
    $regFiles = Get-ChildItem -Path $selSession.FullName -Filter "*.reg" -EA SilentlyContinue
    foreach ($reg in $regFiles) {
        try {
            Write-Info "Import: $($reg.Name)"
            reg import $reg.FullName /y 2>$null
            Write-OK "  Import สำเร็จ: $($reg.Name)"
            Log "RESTORE REG: $($reg.FullName)"
        } catch { Write-Warn "  Import ไม่ได้: $($reg.Name)" }
    }

    # Restore power plan
    $ppFile = Join-Path $selSession.FullName "powerplan_active.txt"
    if (Test-Path $ppFile) {
        try {
            $ppContent = Get-Content $ppFile -Raw
            if ($ppContent -match "([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})") {
                $planGuid = $Matches[1]
                powercfg /setactive $planGuid 2>$null
                Write-OK "กู้คืน Power Plan: $planGuid"
                Log "RESTORE POWERPLAN: $planGuid"
            }
        } catch { Write-Warn "กู้คืน power plan ไม่ได้" }
    }

    Write-OK "Restore เสร็จสิ้น — กรุณา Restart เพื่อให้ค่าทั้งหมดมีผล"
    Log "RESTORE COMPLETE from $($selSession.FullName)"
}

# ============================================================
#  SECTION 7 — EXPORT REPORT
# ============================================================
function Export-Report {
    Write-Title "EXPORT REPORT"
    $reportPath = Join-Path ([Environment]::GetFolderPath("Desktop")) "CornnerPvP_Report_$($script:SessionStamp).txt"
    $lines = @()

    $lines += "============================================================"
    $lines += " Cornner FiveM PvP Legit Performance Pack — Report"
    $lines += " Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    $lines += "============================================================"
    $lines += ""

    # System Info
    $lines += "[SYSTEM INFO]"
    try {
        $cpu  = (Get-CimInstance Win32_Processor).Name
        $gpu  = (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name
        $ram  = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
        $os   = (Get-CimInstance Win32_OperatingSystem).Caption
        $arch = (Get-CimInstance Win32_OperatingSystem).OSArchitecture
        $lines += "CPU : $cpu"
        $lines += "GPU : $gpu"
        $lines += "RAM : $ram GB"
        $lines += "OS  : $os ($arch)"
    } catch { $lines += "ERROR: ดึง system info ไม่ได้" }
    $lines += ""

    # Power Plan
    $lines += "[POWER PLAN]"
    try {
        $lines += (powercfg /getactivescheme 2>$null)
    } catch {}
    $lines += ""

    # Network Config
    $lines += "[NETWORK CONFIG]"
    try {
        Get-NetAdapter | Where-Object { $_.Status -eq "Up" } | ForEach-Object {
            $lines += "  $($_.Name) | $($_.InterfaceDescription) | $($_.LinkSpeed) | MAC=$($_.MacAddress)"
        }
        $lines += ""
        $lines += "TCP Global:"
        (netsh int tcp show global 2>$null) | ForEach-Object { $lines += "  $_" }
    } catch {}
    $lines += ""

    # Ping / Packet Loss
    $lines += "[NETWORK LATENCY TEST]"
    $targets = @("1.1.1.1","8.8.8.8")
    try {
        $gwIp = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" -EA SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
        if ($gwIp) { $targets = @($gwIp) + $targets }
    } catch {}
    foreach ($t in $targets) {
        try {
            $pings = Test-Connection -ComputerName $t -Count 20 -EA SilentlyContinue
            if ($pings) {
                $times = $pings | ForEach-Object { $_.ResponseTime }
                $avg   = [math]::Round(($times | Measure-Object -Average).Average, 1)
                $min   = ($times | Measure-Object -Minimum).Minimum
                $max   = ($times | Measure-Object -Maximum).Maximum
                $loss  = 20 - $pings.Count
                $lines += "  $t : avg=${avg}ms min=${min}ms max=${max}ms loss=$loss/20"
            } else {
                $lines += "  $t : NO RESPONSE"
            }
        } catch { $lines += "  $t : ERROR" }
    }
    $lines += ""

    # Relevant Processes
    $lines += "[RELEVANT RUNNING PROCESSES]"
    $keywords = @("FiveM","GTA","ReShade","NVIDIA","nvcontainer","Discord","Steam","Epic","RivaTuner","Afterburner","OBS","iCUE","HWiNFO","Spotify","Teams","Zoom","Slack")
    try {
        $procs = Get-Process | Where-Object { $pn = $_.ProcessName; ($keywords | Where-Object { $pn -match $_ }).Count -gt 0 }
        $procs | ForEach-Object {
            $lines += "  $($_.ProcessName.PadRight(30)) PID=$($_.Id)  RAM=$([math]::Round($_.WorkingSet/1MB,1))MB"
        }
    } catch {}
    $lines += ""

    # Plugin Scan
    $lines += "[PLUGIN / HOOK SCAN RESULTS]"
    if ($script:PluginScanResults -and $script:PluginScanResults.Count -gt 0) {
        $script:PluginScanResults | Where-Object { $_.Risk -ne "Low" } | ForEach-Object {
            $lines += "  [$($_.Risk.PadRight(6))] $($_.File)"
            $lines += "           Path    : $($_.Path)"
            $lines += "           Size    : $($_.Size)"
            $lines += "           Modified: $($_.Modified)"
            $lines += "           Sig     : $($_.Signature)"
            $lines += "           SHA256  : $($_.SHA256)"
            if ($_.Reason) { $lines += "           Reason  : $($_.Reason)" }
            $lines += ""
        }
    } else {
        $lines += "  (ยังไม่ได้รัน Plugin Check หรือไม่พบไฟล์น่าสนใจ)"
    }
    $lines += ""

    # สรุป
    $lines += "============================================================"
    $lines += " สรุป — ควรทำอะไรต่อ"
    $lines += "============================================================"
    $lines += ""
    $lines += "  ✔ ตรวจสอบ HAGS ใน Settings > Display > Graphics > Change default graphics settings"
    $lines += "    → แนะนำ: เปิด ถ้าใช้ NVIDIA driver ล่าสุด + Win 11/Win 10 21H1+"
    $lines += ""
    $lines += "  ✔ ใน NVIDIA Control Panel:"
    $lines += "    → Low Latency Mode = Ultra"
    $lines += "    → Power Management = Maximum Performance"
    $lines += "    → VSync = Off (ปิดใน GTA V ด้วย)"
    $lines += "    → Texture Filtering = Performance"
    $lines += ""
    $lines += "  ✔ ใน FiveM / GTA V:"
    $lines += "    → Frame Scale = 1.0 (หรือต่ำกว่า ถ้าต้องการ fps สูง)"
    $lines += "    → ปิด MSAA, ลด Shadow Distance, ปิด Reflection ถ้า fps ยังไม่ถึง 144+"
    $lines += ""
    $lines += "  ✔ Startup Items ที่ควรปิด (Task Manager > Startup):"
    $lines += "    → Discord autostart, Spotify, OneDrive, Teams (ถ้าไม่ใช้)"
    $lines += ""
    if ($script:PluginScanResults) {
        $h = ($script:PluginScanResults | Where-Object { $_.Risk -eq "High" }).Count
        if ($h -gt 0) {
            $lines += "  ⚠ พบไฟล์ HIGH RISK $h ไฟล์ — ตรวจสอบและลบด้วยตัวเองก่อนเล่น!"
        }
    }
    $lines += ""
    $lines += "  ✔ Backup อยู่ที่: $($script:BackupDir)"
    $lines += "  ✔ ถ้าเกิดปัญหา: รัน Script > เลือก [5] Restore"
    $lines += ""
    $lines += "============================================================"

    try {
        Set-Content -Path $reportPath -Value ($lines -join "`n") -Encoding UTF8
        Write-OK "Export Report -> $reportPath"
        Log "REPORT EXPORTED: $reportPath"
        Start-Process notepad.exe $reportPath
    } catch { Write-Err "Export report ไม่ได้: $_" }
}

# ============================================================
#  MAIN MENU
# ============================================================
function Show-Banner {
    Clear-Host
    Write-Host ""
    Write-Host "  ╔══════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "  ║   Cornner FiveM PvP Legit Performance Pack  v1.0        ║" -ForegroundColor Cyan
    Write-Host "  ║   AMD Ryzen 7 9800X3D | RTX 5070 Ti | Win 10/11         ║" -ForegroundColor DarkCyan
    Write-Host "  ╚══════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""
    if ($script:IsAdmin) {
        Write-Host "  Status: " -NoNewline; Write-Host "Run as Administrator ✔" -ForegroundColor Green
    } else {
        Write-Host "  Status: " -NoNewline; Write-Host "NOT Admin — Audit OK, Tune ต้องการ Admin" -ForegroundColor Yellow
    }
    Write-Host ""
    Write-Host "  [1] Audit Only          — ตรวจสภาพระบบ ไม่แก้อะไร" -ForegroundColor White
    Write-Host "  [2] PvP Safe Tune       — ปรับแบบปลอดภัย (ต้องการ Admin)" -ForegroundColor Green
    Write-Host "  [3] PvP Aggressive Tune — ปรับเข้ม + ตรวจ network (ต้องการ Admin)" -ForegroundColor Yellow
    Write-Host "  [4] FiveM Plugin Check  — ตรวจ hook/plugin/DLL เสี่ยง" -ForegroundColor Magenta
    Write-Host "  [5] Restore             — กู้คืนจาก backup" -ForegroundColor DarkYellow
    Write-Host "  [6] Export Report       — บันทึก report ลง Desktop" -ForegroundColor Cyan
    Write-Host "  [0] Exit" -ForegroundColor DarkGray
    Write-Host ""
}

# Init
$script:PluginScanResults = @()

do {
    Show-Banner
    $input = Read-Host "  เลือก"
    switch ($input.Trim()) {
        "1" { Invoke-Audit }
        "2" { Invoke-SafeTune }
        "3" { Invoke-AggressiveTune }
        "4" { Invoke-PluginCheck }
        "5" { Invoke-Restore }
        "6" { Export-Report }
        "0" { break }
        default { Write-Warn "เลือกไม่ถูก" }
    }
    if ($input.Trim() -ne "0") {
        Write-Host ""
        Write-Host "  กด Enter เพื่อกลับเมนูหลัก..." -ForegroundColor DarkGray
        $null = Read-Host
    }
} while ($input.Trim() -ne "0")

Write-Host ""
Write-Host "  ขอบคุณที่ใช้ Cornner PvP Pack — Good luck!" -ForegroundColor Cyan
Write-Host ""
