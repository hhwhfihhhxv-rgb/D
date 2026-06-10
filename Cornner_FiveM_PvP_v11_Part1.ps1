# ============================================================
#  Cornner FiveM PvP Legit Performance Pack
#  Version: v1.1 SAFE PRO
#  Target : AMD Ryzen 7 9800X3D | RTX 5070 Ti | Win 10 Pro 22H2
#  Purpose: FiveM/GTA V PvP — Legit, Safe, Reversible
# ============================================================
#  PART 1/3 — Core Infrastructure, Helpers, Backup, Audit
# ============================================================

#Requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = "Continue"

# ─── Safety Self-Check: ห้ามมีคำสั่งต้องห้ามใน script ─────
# (ยกเว้น string ใน blocklist สำหรับตรวจเท่านั้น)
$BANNED_CMDS = @(
    "bcdedit","disabledynamictick","useplatformtick","tscsyncpolicy",
    "Add-MpPreference","Set-MpPreference","Remove-MpPreference",
    "DisableRealtimeMonitoring","Invoke-WebRequest","Invoke-RestMethod",
    "Stop-Service","schtasks /create","netsh int ip reset","netsh winsock reset"
)

# ─── Global Config ─────────────────────────────────────────
$script:Version       = "v1.1 SAFE PRO"
$script:BackupRoot    = "C:\ProgramData\CornnerPvP"
$script:SessionStamp  = (Get-Date -Format "yyyyMMdd_HHmmss")
$script:BackupDir     = Join-Path $script:BackupRoot "backup_$($script:SessionStamp)"
$script:LogFile       = Join-Path $script:BackupDir "session_log.txt"
$script:RestoreLog    = Join-Path $script:BackupDir "restore_log.txt"
$script:ChangeLog     = [System.Collections.Generic.List[object]]::new()
$script:IsAdmin       = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")
$script:PluginScanResults   = @()
$script:DryRunMode    = $false
$script:NewPlanGuid   = $null
$script:OriginalPlanGuid = $null

# ─── Colour Output Helpers ──────────────────────────────────
function Write-Info   { param($m) Write-Host "  [INFO] $m" -ForegroundColor Cyan }
function Write-OK     { param($m) Write-Host "  [ OK ] $m" -ForegroundColor Green }
function Write-Warn   { param($m) Write-Host "  [WARN] $m" -ForegroundColor Yellow }
function Write-Err    { param($m) Write-Host "  [ERR ] $m" -ForegroundColor Red }
function Write-Step   { param($m) Write-Host "`n  >>> $m" -ForegroundColor Magenta }
function Write-DryRun { param($m) Write-Host "  [DRY ] $m" -ForegroundColor DarkYellow }
function Write-Title  {
    param($m)
    Write-Host ""
    Write-Host ("  " + ([string][char]0x2500 * 62)) -ForegroundColor DarkCyan
    Write-Host "  $m" -ForegroundColor White
    Write-Host ("  " + ([string][char]0x2500 * 62)) -ForegroundColor DarkCyan
}

# ─── Logging ───────────────────────────────────────────────
function Ensure-BackupDir {
    if (-not (Test-Path $script:BackupDir)) {
        $null = New-Item -Path $script:BackupDir -ItemType Directory -Force -EA SilentlyContinue
    }
}

function Log {
    param([string]$msg, [string]$Level = "INFO")
    $ts   = Get-Date -Format "HH:mm:ss"
    $line = "[$ts][$Level] $msg"
    try {
        Ensure-BackupDir
        Add-Content -Path $script:LogFile -Value $line -Encoding UTF8 -EA SilentlyContinue
    } catch {}
    # Echo errors/warns to console log only
}

function Add-ChangeLog {
    param(
        [string]$Category,
        [string]$SettingName,
        [string]$Before,
        [string]$After,
        [bool]$Applied = $false,
        [string]$RestoreCmd = "",
        [bool]$RestoreAvailable = $false
    )
    $entry = [PSCustomObject]@{
        Category         = $Category
        SettingName      = $SettingName
        Before           = $Before
        After            = $After
        Applied          = $Applied
        RestoreCmd       = $RestoreCmd
        RestoreAvailable = $RestoreAvailable
        Timestamp        = (Get-Date -Format "HH:mm:ss")
    }
    $script:ChangeLog.Add($entry)
}

# ─── Registry Helpers (PS 5.1 safe) ────────────────────────
function Get-RegValue {
    param([string]$Path, [string]$Name, $Default = $null)
    try {
        if (-not (Test-Path $Path)) { return $Default }
        $prop = Get-ItemProperty -Path $Path -Name $Name -EA Stop
        # PS 5.1 safe dynamic property access
        $val = $prop.PSObject.Properties[$Name]
        if ($null -ne $val) { return $val.Value }
        return $Default
    } catch { return $Default }
}

function Set-RegValueSafe {
    param(
        [string]$Path,
        [string]$Name,
        $Value,
        [string]$Type = "DWord",
        [bool]$DryRun = $false
    )
    try {
        if ($DryRun) {
            $current = Get-RegValue -Path $Path -Name $Name -Default "(not set)"
            Write-DryRun "Would set: $Path\$Name = $Value  (current: $current)"
            return $true
        }
        if (-not (Test-Path $Path)) {
            $null = New-Item -Path $Path -Force -EA Stop
        }
        Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force -EA Stop
        Log "SET REG: $Path\$Name = $Value"
        return $true
    } catch {
        Log "FAIL REG: $Path\$Name | $_" "ERROR"
        Write-Warn "ตั้งค่า registry ไม่ได้: $Path\$Name"
        return $false
    }
}

# ─── Admin Guard ───────────────────────────────────────────
function Assert-Admin {
    if (-not $script:IsAdmin) {
        Write-Err "ต้องการสิทธิ์ Administrator สำหรับฟีเจอร์นี้"
        Write-Warn "รัน script ใหม่โดย 'Run as Administrator'"
        return $false
    }
    return $true
}

# ─── Confirmation Gate ─────────────────────────────────────
function Confirm-Action {
    param([string]$RequiredWord, [string]$Prompt)
    Write-Host ""
    Write-Host "  $Prompt" -ForegroundColor Yellow
    Write-Host "  พิมพ์ '$RequiredWord' เพื่อยืนยัน หรือกด Enter เพื่อยกเลิก:" -ForegroundColor Yellow
    $ans = Read-Host "  "
    return ($ans.Trim() -eq $RequiredWord)
}

# ============================================================
#  SAFETY SELF-SCANNER
# ============================================================
function Invoke-SafetyScanner {
    Write-Title "SAFETY SELF-SCANNER — ตรวจ Script ตัวเอง"
    $scriptPath = $MyInvocation.ScriptName
    if ([string]::IsNullOrWhiteSpace($scriptPath) -or -not (Test-Path $scriptPath)) {
        Write-Warn "ไม่พบ script path — ข้าม self-scan"
        Log "SELF-SCAN: script path not found" "WARN"
        return $true
    }

    $content    = Get-Content -Path $scriptPath -Raw -EA SilentlyContinue
    $lines      = Get-Content -Path $scriptPath -EA SilentlyContinue
    $foundRisks = @()

    # คำสั่งต้องห้ามที่ห้ามใช้จริง (ไม่รวม string ใน BANNED_CMDS array นี้เอง)
    $realBans = @(
        @{ Pattern = "bcdedit\s+/set"; Reason = "BCD modification" },
        @{ Pattern = "Add-MpPreference"; Reason = "Defender modification" },
        @{ Pattern = "Set-MpPreference"; Reason = "Defender modification" },
        @{ Pattern = "Remove-MpPreference"; Reason = "Defender modification" },
        @{ Pattern = "DisableRealtimeMonitoring"; Reason = "Defender disable" },
        @{ Pattern = "Invoke-WebRequest\s+.*\|\s*iex"; Reason = "Remote code execution" },
        @{ Pattern = "iwr\s+.*\|\s*iex"; Reason = "Remote code execution" },
        @{ Pattern = "irm\s+.*\|\s*iex"; Reason = "Remote code execution" },
        @{ Pattern = "netsh\s+int\s+ip\s+reset"; Reason = "Network stack reset" },
        @{ Pattern = "netsh\s+winsock\s+reset"; Reason = "Winsock reset" },
        @{ Pattern = "schtasks\s+/create"; Reason = "Scheduled task creation" },
        @{ Pattern = "Stop-Service\s+"; Reason = "Service stop" }
    )

    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        # ข้ามบรรทัดที่เป็น comment หรืออยู่ใน BANNED_CMDS array definition
        $trimmed = $line.Trim()
        if ($trimmed.StartsWith("#")) { continue }
        if ($trimmed -match '^\$BANNED_CMDS\s*=' -or $trimmed -match '"bcdedit"' -or $trimmed -match '"Add-MpPreference"') { continue }
        if ($trimmed -match 'realBans\s*=' -or $trimmed -match 'Pattern\s*=') { continue }

        foreach ($ban in $realBans) {
            if ($line -match $ban.Pattern) {
                $foundRisks += [PSCustomObject]@{
                    Line   = $i + 1
                    Text   = $trimmed.Substring(0, [Math]::Min(80, $trimmed.Length))
                    Reason = $ban.Reason
                }
            }
        }
    }

    if ($foundRisks.Count -eq 0) {
        Write-OK "Self-scan: ไม่พบคำสั่งต้องห้าม — Script ปลอดภัย"
        Log "SELF-SCAN: PASSED"
        return $true
    } else {
        Write-Err "พบคำสั่งต้องห้าม $($foundRisks.Count) รายการ:"
        foreach ($r in $foundRisks) {
            Write-Err "  บรรทัด $($r.Line): $($r.Reason)"
            Write-Warn "  $($r.Text)"
        }
        Log "SELF-SCAN: FAILED - $($foundRisks.Count) risks found" "ERROR"
        return $false
    }
}

# ============================================================
#  BACKUP SUBSYSTEM
# ============================================================
function Backup-RegistryKeys {
    $regPaths = @(
        "HKCU:\SOFTWARE\Microsoft\GameBar",
        "HKCU:\System\GameConfigStore",
        "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile",
        "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games",
        "HKCU:\Control Panel\Desktop",
        "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers"
    )
    Write-Step "Backup Registry Keys"
    foreach ($rp in $regPaths) {
        try {
            if (-not (Test-Path $rp)) {
                Write-Info "ข้าม (ไม่มี key): $rp"
                continue
            }
            $safe    = ($rp -replace '[:\\]','_' -replace '[^a-zA-Z0-9_]','_').TrimStart('_')
            $outFile = Join-Path $script:BackupDir "reg_${safe}.reg"
            $nativePath = $rp -replace '^HKCU:','HKEY_CURRENT_USER' -replace '^HKLM:','HKEY_LOCAL_MACHINE'
            $null = & reg export "$nativePath" "$outFile" 2>$null
            if (Test-Path $outFile) {
                Write-OK "Backup: $rp"
                Log "BACKUP REG: $rp -> $outFile"
            } else {
                Write-Warn "Backup บางส่วนล้มเหลว: $rp"
            }
        } catch {
            Write-Warn "Backup reg error: $rp | $_"
            Log "BACKUP REG FAIL: $rp | $_" "WARN"
        }
    }
}

function Backup-PowerPlan {
    Write-Step "Backup Power Plan"
    try {
        $activeOutput = & powercfg /getactivescheme 2>$null
        Set-Content -Path (Join-Path $script:BackupDir "powerplan_active.txt") -Value $activeOutput -Encoding UTF8
        if ($activeOutput -match "([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})") {
            $script:OriginalPlanGuid = $Matches[1]
            Log "BACKUP POWERPLAN: GUID=$($script:OriginalPlanGuid)"
            Write-OK "Backup Power Plan: $($script:OriginalPlanGuid)"
        }
    } catch {
        Write-Warn "Backup power plan ไม่ได้: $_"
        Log "BACKUP POWERPLAN FAIL: $_" "WARN"
    }
}

function Backup-NetworkAdapters {
    Write-Step "Backup Network Adapter Advanced Properties (JSON)"
    $backupData = [System.Collections.Generic.List[object]]::new()
    $timestamp  = Get-Date -Format "o"

    try {
        $adapters = Get-NetAdapter -EA Stop | Where-Object {
            $_.Status -eq "Up" -and
            $_.InterfaceDescription -notmatch "Loopback|Virtual|VMware|VirtualBox|Hyper-V|Bluetooth|WAN Miniport|Tunnel|Microsoft Wi-Fi|Teredo"
        }

        foreach ($adapter in $adapters) {
            Write-Info "Scanning adapter: $($adapter.Name)"
            try {
                $props = Get-NetAdapterAdvancedProperty -Name $adapter.Name -EA SilentlyContinue
                if ($props) {
                    foreach ($prop in $props) {
                        $entry = [PSCustomObject]@{
                            AdapterName          = $adapter.Name
                            InterfaceDescription = $adapter.InterfaceDescription
                            InterfaceGuid        = $adapter.InterfaceGuid
                            RegistryKeyword      = $prop.RegistryKeyword
                            DisplayName          = $prop.DisplayName
                            DisplayValue         = $prop.DisplayValue
                            RegistryValue        = $prop.RegistryValue
                            OriginalTime         = $timestamp
                            Status               = "Backed up"
                        }
                        $backupData.Add($entry)
                    }
                    Write-OK "  Backed up $($props.Count) properties for $($adapter.Name)"
                }
            } catch {
                Write-Warn "  Backup adapter props failed: $($adapter.Name) | $_"
                Log "BACKUP NIC FAIL: $($adapter.Name) | $_" "WARN"
            }
        }
    } catch {
        Write-Warn "Get-NetAdapter error: $_"
        Log "BACKUP NIC: Get-NetAdapter failed | $_" "WARN"
    }

    $jsonPath = Join-Path $script:BackupDir "netadapter_advanced_backup.json"
    try {
        $backupData | ConvertTo-Json -Depth 5 | Set-Content -Path $jsonPath -Encoding UTF8
        Write-OK "Network adapter backup saved: $jsonPath"
        Log "BACKUP NIC JSON: $jsonPath | $($backupData.Count) entries"
    } catch {
        Write-Err "บันทึก NIC JSON backup ไม่ได้: $_"
        Log "BACKUP NIC JSON FAIL: $_" "ERROR"
    }
}

function Invoke-FullBackup {
    Write-Step "สร้าง Backup ทั้งหมดก่อนแก้ไข"
    Ensure-BackupDir
    Log "=== SESSION START | Version=$($script:Version) | Admin=$($script:IsAdmin) | DryRun=$($script:DryRunMode) ==="
    Backup-RegistryKeys
    Backup-PowerPlan
    if ($script:IsAdmin) { Backup-NetworkAdapters }
    Write-OK "Backup เสร็จสิ้น -> $($script:BackupDir)"
    Log "FULL BACKUP COMPLETE"
}

# ─── Optional: System Restore Point ───────────────────────
function New-OptionalRestorePoint {
    if (-not $script:IsAdmin) { return }
    $ans = Read-Host "`n  ต้องการสร้าง Windows System Restore Point ก่อนเริ่ม? (y/n)"
    if ($ans.Trim().ToLower() -ne "y") {
        Log "RESTORE POINT: Skipped by user"
        return
    }
    try {
        Write-Info "กำลังสร้าง System Restore Point..."
        $null = Checkpoint-Computer -Description "CornnerPvP v1.1 Before Tune - $(Get-Date -Format 'yyyyMMdd_HHmmss')" -RestorePointType "MODIFY_SETTINGS" -EA Stop
        Write-OK "System Restore Point สร้างสำเร็จ"
        Log "RESTORE POINT: Created"
    } catch {
        Write-Warn "สร้าง Restore Point ไม่ได้ (อาจต้อง enable System Protection ก่อน): $_"
        Log "RESTORE POINT FAILED: $_" "WARN"
        Write-Info "ไปต่อโดยไม่มี Restore Point"
    }
}

# ============================================================
#  SECTION 1 — AUDIT ONLY
# ============================================================
function Invoke-Audit {
    Write-Title "AUDIT MODE — ตรวจสภาพระบบ (ไม่แก้อะไร)"

    # System Info
    Write-Step "System Information"
    try {
        $cpu  = (Get-CimInstance Win32_Processor -EA Stop).Name
        $gpu  = (Get-CimInstance Win32_VideoController -EA SilentlyContinue | Select-Object -First 1).Name
        $ram  = [math]::Round((Get-CimInstance Win32_ComputerSystem -EA Stop).TotalPhysicalMemory / 1GB, 1)
        $os   = (Get-CimInstance Win32_OperatingSystem -EA Stop).Caption
        $arch = (Get-CimInstance Win32_OperatingSystem -EA Stop).OSArchitecture
        Write-Info "CPU  : $cpu"
        Write-Info "GPU  : $gpu"
        Write-Info "RAM  : $ram GB"
        Write-Info "OS   : $os ($arch)"
        Write-Info "Admin: $($script:IsAdmin)"
    } catch { Write-Warn "ดึง system info บางส่วนไม่ได้: $_" }

    # Power Plan
    Write-Step "Power Plan"
    try {
        $active = & powercfg /getactivescheme 2>$null
        Write-Info "Active: $active"
        $allPlans = & powercfg /list 2>$null
        $allPlans | ForEach-Object { Write-Info "  $_" }
    } catch { Write-Warn "ดึง power plan ไม่ได้" }

    # Game Mode / GameBar / GameDVR
    Write-Step "Game Mode / GameBar / GameDVR"
    $gmVal  = Get-RegValue "HKCU:\SOFTWARE\Microsoft\GameBar" "AutoGameModeEnabled" "(ไม่ได้ตั้ง)"
    $gbarVal = Get-RegValue "HKCU:\SOFTWARE\Microsoft\GameBar" "ShowGameBar" "(ไม่ได้ตั้ง)"
    $dvrVal  = Get-RegValue "HKCU:\System\GameConfigStore" "GameDVR_Enabled" "(ไม่ได้ตั้ง)"
    Write-Info "AutoGameModeEnabled : $gmVal"
    Write-Info "ShowGameBar         : $gbarVal"
    Write-Info "GameDVR_Enabled     : $dvrVal"

    # HAGS
    Write-Step "Hardware-Accelerated GPU Scheduling (HAGS)"
    try {
        $hagsVal = Get-RegValue "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" $null
        if ($hagsVal -eq 2)     { Write-OK "HAGS: เปิด (HwSchMode=2)" }
        elseif ($hagsVal -eq 1) { Write-Warn "HAGS: ปิด (HwSchMode=1)" }
        else                     { Write-Info "HAGS: Default (ไม่ได้ตั้ง)" }
        Write-Info "  แนะนำ: เปิด HAGS ถ้าใช้ Win10 21H1+ / Win11 + NVIDIA driver ล่าสุด"
        Write-Info "  ไปตั้งใน: Settings > Display > Graphics > Change default graphics settings"
    } catch { Write-Warn "ดึง HAGS ไม่ได้" }

    # USB Selective Suspend
    Write-Step "USB Selective Suspend"
    try {
        $usbOut = & powercfg /query SCHEME_CURRENT 2aa0ec68-8928-4c17-b7c7-f63e4f8f0600 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 2>$null
        $usbLine = $usbOut | Select-String "Current AC Power Setting Index"
        if ($usbLine) {
            Write-Info "USB Selective Suspend AC: $($usbLine.ToString().Trim())"
        } else { Write-Info "USB Selective Suspend: ไม่สามารถดึงค่าได้" }
    } catch { Write-Warn "ดึง USB suspend ไม่ได้" }

    # Network Adapters
    Write-Step "Network Adapters"
    try {
        Get-NetAdapter | Where-Object { $_.Status -eq "Up" } | ForEach-Object {
            Write-Info "$($_.Name.PadRight(20)) | $($_.InterfaceDescription) | $($_.LinkSpeed)"
        }
    } catch { Write-Warn "ดึง network adapter ไม่ได้" }

    # TCP Autotuning
    Write-Step "TCP Global Settings"
    try {
        & netsh int tcp show global 2>$null | ForEach-Object { Write-Info "  $_" }
    } catch {}

    # Overlay processes ที่อาจกิน latency
    Write-Step "Overlay / Background Processes ที่อาจกิน Latency"
    $overlayKw = @("Discord","GeForce Experience","nvcontainer","SteamOverlay","OBS","RivaTuner","RTSS","MSIAfterburner","iCUE","HWiNFO","Afterburner")
    try {
        $procs = Get-Process -EA SilentlyContinue | Where-Object {
            $pn = $_.ProcessName
            ($overlayKw | Where-Object { $pn -match $_ }).Count -gt 0
        }
        if ($procs) {
            $procs | ForEach-Object {
                Write-Warn "  [Overlay?] $($_.ProcessName.PadRight(25)) PID=$($_.Id)"
            }
            Write-Info "  แนะนำ: ปิด overlay Discord/Steam/GeForce ระหว่างเล่น"
        } else { Write-OK "ไม่พบ overlay process ที่น่ากังวล" }
    } catch {}

    # Startup Items
    Write-Step "Startup Items (ข้อมูลเท่านั้น)"
    try {
        $startups = Get-CimInstance Win32_StartupCommand -EA SilentlyContinue |
                    Select-Object Name, Command, Location
        $heavyKw = @("Discord","Steam","Epic","Spotify","OneDrive","Teams","Zoom","Slack","Dropbox","Razer","CORSAIR","iCUE","HWiNFO","Afterburner","RivaTuner","Logitech","SteelSeries")
        $found = $startups | Where-Object {
            $item = $_
            ($heavyKw | Where-Object { $item.Name -match $_ -or $item.Command -match $_ }).Count -gt 0
        }
        if ($found) {
            Write-Warn "Startup ที่อาจกิน resource (ดูเอง/ปิดเองใน Task Manager > Startup):"
            $found | ForEach-Object { Write-Warn "  $($_.Name.PadRight(28)) | $($_.Command)" }
        } else { Write-OK "ไม่พบ startup น่าเป็นห่วง" }
    } catch { Write-Warn "ดึง startup ไม่ได้" }

    Write-OK "`n  Audit เสร็จสิ้น — ไม่มีการแก้ไขใดๆ"
    Log "AUDIT COMPLETE"
}

# ============================================================
#  END OF PART 1
# ============================================================
# NOTE: Part 2 contains Safe Tune, Aggressive Tune, Plugin Check
#       Part 3 contains Restore, Export, Session Cleanup, Main Menu
