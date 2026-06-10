# ============================================================
#  Cornner FiveM PvP Legit Performance Pack v1.1 SAFE PRO
#  PART 3/3 — Restore, Export Report, Session Cleanup, Main Menu
# ============================================================

# ============================================================
#  SECTION 5 — RESTORE
# ============================================================
function Invoke-Restore {
    Write-Title "RESTORE — กู้คืนจาก Backup"

    if (-not (Test-Path $script:BackupRoot)) {
        Write-Err "ไม่พบ backup root: $($script:BackupRoot)"
        return
    }

    $sessions = @(Get-ChildItem -Path $script:BackupRoot -Directory -EA SilentlyContinue | Sort-Object Name -Descending)
    if ($sessions.Count -eq 0) { Write-Err "ไม่พบ session backup ใดๆ"; return }

    Write-Info "Session ที่มีอยู่:"
    for ($i = 0; $i -lt $sessions.Count; $i++) {
        $hasJson = Test-Path (Join-Path $sessions[$i].FullName "netadapter_advanced_backup.json")
        $hasPP   = Test-Path (Join-Path $sessions[$i].FullName "powerplan_active.txt")
        $hasReg  = @(Get-ChildItem -Path $sessions[$i].FullName -Filter "*.reg" -EA SilentlyContinue).Count
        Write-Host ("  [{0,2}] {1}  (reg:{2} | powerplan:{3} | nic_json:{4})" -f ($i+1), $sessions[$i].Name, $hasReg, $hasPP, $hasJson) -ForegroundColor Cyan
    }

    $ans = Read-Host "`n  เลือก session (1-$($sessions.Count)) หรือ 0=ยกเลิก"
    if ($ans.Trim() -eq "0" -or [string]::IsNullOrWhiteSpace($ans)) { return }

    $idx = 0
    if (-not [int]::TryParse($ans.Trim(), [ref]$idx) -or $idx -lt 1 -or $idx -gt $sessions.Count) {
        Write-Err "เลือกไม่ถูกต้อง"
        return
    }
    $sel = $sessions[$idx - 1]
    Write-Step "กู้คืนจาก: $($sel.FullName)"

    $restoreErrors = 0

    # ─── 1. Registry Files ──────────────────────────────────
    Write-Step "Restore Registry Keys"
    $regFiles = @(Get-ChildItem -Path $sel.FullName -Filter "*.reg" -EA SilentlyContinue)
    if ($regFiles.Count -eq 0) {
        Write-Info "ไม่พบ .reg backup files"
    }
    foreach ($reg in $regFiles) {
        try {
            $output = & reg import "$($reg.FullName)" 2>&1
            if ($LASTEXITCODE -eq 0) {
                Write-OK "  Import: $($reg.Name)"
                Log "RESTORE REG OK: $($reg.FullName)"
            } else {
                Write-Warn "  Import ได้บางส่วน: $($reg.Name) | exit=$LASTEXITCODE"
                Log "RESTORE REG PARTIAL: $($reg.FullName) | exit=$LASTEXITCODE" "WARN"
                $restoreErrors++
            }
        } catch {
            Write-Err "  Import ล้มเหลว: $($reg.Name) | $_"
            Log "RESTORE REG FAIL: $($reg.FullName) | $_" "ERROR"
            $restoreErrors++
            # ไม่หยุด — ไปต่อ
        }
    }

    # ─── 2. Power Plan ──────────────────────────────────────
    Write-Step "Restore Power Plan"
    $ppFile = Join-Path $sel.FullName "powerplan_active.txt"
    if (Test-Path $ppFile) {
        try {
            $ppContent = Get-Content $ppFile -Raw -EA Stop
            if ($ppContent -match "([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})") {
                $planGuid = $Matches[1]
                & powercfg /setactive $planGuid 2>$null
                if ($LASTEXITCODE -eq 0) {
                    Write-OK "Power Plan กู้คืน: $planGuid"
                    Log "RESTORE POWERPLAN OK: $planGuid"
                } else {
                    Write-Warn "ตั้ง Power Plan ไม่ได้ (อาจถูกลบไปแล้ว): $planGuid"
                    Log "RESTORE POWERPLAN FAIL: $planGuid" "WARN"
                    $restoreErrors++
                }
            }
        } catch {
            Write-Warn "อ่าน powerplan backup ไม่ได้: $_"
            $restoreErrors++
        }
    } else {
        Write-Info "ไม่พบ powerplan backup ใน session นี้"
    }

    # ─── 3. Network Adapter (JSON) ──────────────────────────
    Write-Step "Restore Network Adapter Advanced Properties"
    $jsonFile = Join-Path $sel.FullName "netadapter_advanced_backup.json"
    if (Test-Path $jsonFile) {
        try {
            $backupEntries = Get-Content $jsonFile -Raw -EA Stop | ConvertFrom-Json
            if ($null -eq $backupEntries) {
                Write-Info "NIC backup JSON ว่างเปล่า"
            } else {
                $entries = @($backupEntries)
                $nicErrors = 0
                foreach ($entry in $entries) {
                    try {
                        # ตรวจ adapter ยังมีอยู่ไหม
                        $adapterExists = Get-NetAdapter -Name $entry.AdapterName -EA SilentlyContinue
                        if (-not $adapterExists) {
                            Write-Warn "  Adapter ไม่พบ: $($entry.AdapterName) — ข้าม"
                            Log "RESTORE NIC SKIP: $($entry.AdapterName) not found" "WARN"
                            continue
                        }
                        $restoreVal = $entry.RegistryValue
                        Set-NetAdapterAdvancedProperty `
                            -Name $entry.AdapterName `
                            -RegistryKeyword $entry.RegistryKeyword `
                            -RegistryValue $restoreVal `
                            -EA Stop
                        Log "RESTORE NIC OK: $($entry.AdapterName) $($entry.RegistryKeyword) = $restoreVal"
                    } catch {
                        Write-Warn "  restore failed: $($entry.AdapterName) $($entry.RegistryKeyword) | $_"
                        Log "RESTORE NIC FAIL: $($entry.AdapterName) $($entry.RegistryKeyword) | $_" "ERROR"
                        $nicErrors++
                        # ไม่ crash — ไปต่อ
                    }
                }
                if ($nicErrors -eq 0) {
                    Write-OK "NIC properties กู้คืนสำเร็จ ($($entries.Count) entries)"
                } else {
                    Write-Warn "NIC restore บางส่วนล้มเหลว: $nicErrors/$($entries.Count) entries"
                    $restoreErrors += $nicErrors
                }
            }
        } catch {
            Write-Warn "อ่าน NIC JSON backup ไม่ได้: $_"
            $restoreErrors++
        }
    } else {
        Write-Info "ไม่พบ NIC JSON backup ใน session นี้"
    }

    # ─── สรุป ────────────────────────────────────────────────
    Write-Host ""
    if ($restoreErrors -eq 0) {
        Write-OK "Restore เสร็จสิ้นโดยไม่มี error — แนะนำ Restart"
        Log "RESTORE COMPLETE: 0 errors"
    } else {
        Write-Warn "Restore เสร็จสิ้น แต่มี $restoreErrors error(s) — ดู log ที่ $($script:LogFile)"
        Log "RESTORE COMPLETE WITH ERRORS: $restoreErrors errors"
    }
}

# ============================================================
#  SECTION 6 — EXPORT REPORT
# ============================================================
function Export-Report {
    Write-Title "EXPORT REPORT"
    $reportPath = Join-Path ([Environment]::GetFolderPath("Desktop")) "CornnerPvP_v11_Report_$($script:SessionStamp).txt"
    $L = [System.Collections.Generic.List[string]]::new()

    $hr = "=" * 66

    $L.Add($hr)
    $L.Add("  Cornner FiveM PvP Legit Performance Pack — $($script:Version)")
    $L.Add("  Report Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    $L.Add($hr)
    $L.Add("")

    # System Info
    $L.Add("[SYSTEM INFO]")
    try {
        $cpu  = (Get-CimInstance Win32_Processor -EA SilentlyContinue).Name
        $gpu  = (Get-CimInstance Win32_VideoController -EA SilentlyContinue | Select-Object -First 1).Name
        $ramBytes = (Get-CimInstance Win32_ComputerSystem -EA SilentlyContinue).TotalPhysicalMemory
        $ram  = [math]::Round($ramBytes / 1GB, 1)
        $os   = (Get-CimInstance Win32_OperatingSystem -EA SilentlyContinue).Caption
        $arch = (Get-CimInstance Win32_OperatingSystem -EA SilentlyContinue).OSArchitecture
        $L.Add("  CPU         : $cpu")
        $L.Add("  GPU         : $gpu")
        $L.Add("  RAM         : $ram GB")
        $L.Add("  OS          : $os ($arch)")
        $L.Add("  Admin       : $($script:IsAdmin)")
    } catch { $L.Add("  ERROR: ดึง system info บางส่วนไม่ได้") }
    $L.Add("")

    # Game Mode / GameBar / GameDVR
    $L.Add("[GAME MODE / GAMEBAR / GAMEDVR]")
    $L.Add("  AutoGameModeEnabled : $(Get-RegValue 'HKCU:\SOFTWARE\Microsoft\GameBar' 'AutoGameModeEnabled' '(ไม่ได้ตั้ง)')")
    $L.Add("  ShowGameBar         : $(Get-RegValue 'HKCU:\SOFTWARE\Microsoft\GameBar' 'ShowGameBar' '(ไม่ได้ตั้ง)')")
    $L.Add("  GameDVR_Enabled     : $(Get-RegValue 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' '(ไม่ได้ตั้ง)')")
    $L.Add("")

    # HAGS
    $L.Add("[HAGS STATUS]")
    $hagsVal = Get-RegValue "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" $null
    $hagsStr = if ($hagsVal -eq 2) { "ENABLED (2)" } elseif ($hagsVal -eq 1) { "DISABLED (1)" } else { "Default (ไม่ได้ตั้ง)" }
    $L.Add("  HwSchMode: $hagsStr")
    $L.Add("")

    # Power Plan
    $L.Add("[POWER PLAN]")
    try {
        $active = & powercfg /getactivescheme 2>$null
        $L.Add("  Active (ปัจจุบัน): $active")
        if (-not [string]::IsNullOrWhiteSpace($script:OriginalPlanGuid)) {
            $L.Add("  Original Backup  : $($script:OriginalPlanGuid)")
        }
        if (-not [string]::IsNullOrWhiteSpace($script:NewPlanGuid)) {
            $L.Add("  New Plan Created : $($script:NewPlanGuid)")
        }
        $L.Add("  All Plans:")
        (& powercfg /list 2>$null) | ForEach-Object { $L.Add("    $_") }
    } catch { $L.Add("  ERROR: ดึง power plan ไม่ได้") }
    $L.Add("")

    # Network Adapter Summary
    $L.Add("[NETWORK ADAPTER SUMMARY]")
    try {
        Get-NetAdapter | Where-Object { $_.Status -eq "Up" } | ForEach-Object {
            $L.Add("  $($_.Name.PadRight(20)) | $($_.InterfaceDescription) | $($_.LinkSpeed)")
        }
    } catch { $L.Add("  ERROR: ดึง network adapter ไม่ได้") }
    $L.Add("")

    # TCP Global
    $L.Add("[TCP GLOBAL SETTINGS]")
    try {
        (& netsh int tcp show global 2>$null) | ForEach-Object { $L.Add("  $_") }
    } catch {}
    $L.Add("")

    # Gateway / DNS
    $L.Add("[GATEWAY / DNS]")
    try {
        $gw = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" -EA SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
        $L.Add("  Gateway: $gw")
        $dns = Get-DnsClientServerAddress -EA SilentlyContinue | Where-Object { $_.AddressFamily -eq 2 -and $_.ServerAddresses }
        $dns | ForEach-Object { $L.Add("  DNS ($($_.InterfaceAlias)): $($_.ServerAddresses -join ', ')") }
    } catch {}
    $L.Add("")

    # Ping Results
    $L.Add("[PING / PACKET LOSS RESULTS]")
    if ($script:LastPingResults -and $script:LastPingResults.Count -gt 0) {
        foreach ($key in $script:LastPingResults.Keys) {
            $r = $script:LastPingResults[$key]
            $L.Add("  $($key.PadRight(20)) avg=$($r.Avg)ms  min=$($r.Min)ms  max=$($r.Max)ms  loss=$($r.Loss)/50 ($($r.LossPct)%)")
        }
    } else { $L.Add("  (ยังไม่ได้รัน Aggressive Tune)") }
    $L.Add("")

    # Startup Items
    $L.Add("[STARTUP ITEMS]")
    try {
        $heavyKw = @("Discord","Steam","Epic","Spotify","OneDrive","Teams","Zoom","Slack","Dropbox","Razer","CORSAIR","HWiNFO","Afterburner","RivaTuner")
        $startups = Get-CimInstance Win32_StartupCommand -EA SilentlyContinue | Where-Object {
            $item = $_
            ($heavyKw | Where-Object { $item.Name -match $_ -or $item.Command -match $_ }).Count -gt 0
        }
        if ($startups) {
            $startups | ForEach-Object { $L.Add("  [Startup] $($_.Name) | $($_.Command)") }
        } else { $L.Add("  ไม่พบ startup น่าเป็นห่วง") }
    } catch {}
    $L.Add("")

    # Relevant Running Processes
    $L.Add("[RELEVANT RUNNING PROCESSES]")
    $kw = @("FiveM","GTA","ReShade","NVIDIA","nvcontainer","Discord","Steam","Epic","RivaTuner","Afterburner","OBS","iCUE","HWiNFO","Spotify","Teams")
    try {
        $procs = Get-Process -EA SilentlyContinue | Where-Object {
            $pn = $_.ProcessName
            ($kw | Where-Object { $pn -match $_ }).Count -gt 0
        }
        $procs | ForEach-Object {
            $L.Add("  $($_.ProcessName.PadRight(28)) PID=$($_.Id)  RAM=$([math]::Round($_.WorkingSet/1MB,1))MB")
        }
        if (-not $procs) { $L.Add("  ไม่พบ process ที่เกี่ยวข้อง") }
    } catch {}
    $L.Add("")

    # FiveM/GTA Paths
    $L.Add("[FiveM / GTA PATHS]")
    $fivemPaths = @(
        "$env:LOCALAPPDATA\FiveM",
        "$env:LOCALAPPDATA\FiveM\FiveM.app",
        "$env:APPDATA\CitizenFX",
        "C:\Program Files\Epic Games\GTAV"
    )
    foreach ($p in $fivemPaths) {
        $exists = Test-Path $p
        $L.Add("  $($p.PadRight(55)) [$(if($exists){'EXISTS'}else{'NOT FOUND'})]")
    }
    $L.Add("")

    # Plugin Scan Results
    $L.Add("[PLUGIN / HOOK RISK SCAN]")
    if ($script:PluginScanResults -and @($script:PluginScanResults).Count -gt 0) {
        $notLow = @($script:PluginScanResults | Where-Object { $_.Risk -ne "Low" })
        if ($notLow.Count -gt 0) {
            foreach ($r in $notLow) {
                $L.Add("  [$($r.Risk.PadRight(13))] $($r.File)")
                $L.Add("    Path     : $($r.Path)")
                $L.Add("    Size     : $($r.Size)  Modified: $($r.Modified)")
                $L.Add("    Sig      : $($r.Signature)")
                $L.Add("    SHA256   : $($r.SHA256)")
                if ($r.Reason) { $L.Add("    Reason   : $($r.Reason)") }
                $L.Add("")
            }
        } else { $L.Add("  ไม่พบไฟล์ที่น่าเป็นห่วง (High/Medium/Review)") }
        $high = @($script:PluginScanResults | Where-Object { $_.Risk -eq "High" }).Count
        $med  = @($script:PluginScanResults | Where-Object { $_.Risk -eq "Medium" }).Count
        $rev  = @($script:PluginScanResults | Where-Object { $_.Risk -eq "Review Needed" }).Count
        $L.Add("  Summary: High=$high  Medium=$med  Review=$rev  Total=$(@($script:PluginScanResults).Count)")
    } else { $L.Add("  (ยังไม่ได้รัน Plugin Check)") }
    $L.Add("")

    # Changes Previewed / Applied
    $L.Add("[CHANGES LOG]")
    $L.Add("  {0,-30} {1,-28} {2,-20} {3,-20} {4,-8} {5}" -f "Category","SettingName","Before","After","Applied","RestoreAvail")
    $L.Add("  " + ("-" * 120))
    if ($script:ChangeLog -and $script:ChangeLog.Count -gt 0) {
        foreach ($c in $script:ChangeLog) {
            $L.Add("  {0,-30} {1,-28} {2,-20} {3,-20} {4,-8} {5}" -f `
                $c.Category, $c.SettingName, $c.Before, $c.After, $c.Applied, $c.RestoreAvailable)
        }
    } else { $L.Add("  (ไม่มีการเปลี่ยนแปลงในเซสชันนี้)") }
    $L.Add("")

    # Backup Location
    $L.Add("[BACKUP LOCATION]")
    $L.Add("  $($script:BackupDir)")
    $L.Add("")

    # Recommended Next Steps
    $L.Add($hr)
    $L.Add("  แนะนำให้ทำต่อ (Recommended Next Steps)")
    $L.Add($hr)
    $L.Add("")
    $L.Add("  1. NVIDIA Control Panel:")
    $L.Add("     - Low Latency Mode      = Ultra")
    $L.Add("     - Power Management      = Maximum Performance")
    $L.Add("     - Vertical Sync         = Off")
    $L.Add("     - Texture Filtering     = Performance")
    $L.Add("     - Shader Cache Size     = Unlimited")
    $L.Add("")
    $L.Add("  2. HAGS (ถ้ายังไม่เปิด):")
    $L.Add("     Settings > Display > Graphics > Change default graphics settings > Hardware GPU scheduling = On")
    $L.Add("")
    $L.Add("  3. FiveM Settings:")
    $L.Add("     - ปิด V-Sync ใน GTA V")
    $L.Add("     - Frame Scale = 1.0 (หรือน้อยกว่าถ้าต้องการ fps สูง)")
    $L.Add("     - ลด Shadow Distance, Extended Distance ถ้า fps ไม่ถึง 144+")
    $L.Add("")
    $L.Add("  4. Overlay ควรปิดระหว่างเล่น PvP:")
    $L.Add("     - Discord overlay (Settings > Activity > Turn off overlay)")
    $L.Add("     - GeForce Experience overlay (Alt+Z > Settings)")
    $L.Add("     - Steam overlay (ถ้าเปิด GTA ผ่าน Steam)")
    $L.Add("")
    $L.Add("  5. Startup ที่ควรปิดก่อนเล่น (Task Manager > Startup):")
    $L.Add("     - Discord, Spotify, OneDrive, Teams (ถ้าไม่ใช้)")
    $L.Add("")

    if ($script:PluginScanResults -and @($script:PluginScanResults | Where-Object {$_.Risk -eq "High"}).Count -gt 0) {
        $L.Add("  ⚠ HIGH PRIORITY: พบไฟล์ HIGH RISK ในเครื่อง!")
        $L.Add("     ตรวจสอบ path ใน [PLUGIN / HOOK RISK SCAN] และลบด้วยตัวเอง")
        $L.Add("     อย่าเข้าเล่น FiveM จนกว่าจะแน่ใจว่าปลอดภัย")
        $L.Add("")
    }

    $L.Add("  Backup อยู่ที่: $($script:BackupDir)")
    $L.Add("  ถ้าเกิดปัญหา: รัน Script > เลือก [5] Restore")
    $L.Add("")
    $L.Add($hr)

    # Write to file
    try {
        Set-Content -Path $reportPath -Value ($L -join "`n") -Encoding UTF8
        Write-OK "Report saved: $reportPath"
        Log "REPORT EXPORTED: $reportPath"
        try { Start-Process notepad.exe $reportPath } catch {}
    } catch {
        Write-Err "บันทึก report ไม่ได้: $_"
        Log "REPORT EXPORT FAIL: $_" "ERROR"
    }
}

# ============================================================
#  SECTION 7 — DRY RUN MENU
# ============================================================
function Invoke-DryRunMenu {
    Write-Title "DRY RUN PREVIEW — เลือก Tune ที่ต้องการ Preview"
    Write-Host "  [1] Preview Safe Tune"         -ForegroundColor Cyan
    Write-Host "  [2] Preview Aggressive Tune"   -ForegroundColor Yellow
    Write-Host "  [0] กลับ"
    $ans = Read-Host "  เลือก"
    switch ($ans.Trim()) {
        "1" { Show-SafeTunePreview }
        "2" {
            $adapterNames = @()
            try {
                $adapterNames = @(Get-NetAdapter -EA SilentlyContinue |
                    Where-Object { $_.Status -eq "Up" -and $_.InterfaceDescription -notmatch "Loopback|Virtual|VMware|VirtualBox|Hyper-V|Bluetooth" } |
                    ForEach-Object { $_.Name })
            } catch {}
            Show-AggressiveTunePreview -AdapterNames $adapterNames
        }
        "0" { return }
        default { Write-Warn "เลือกไม่ถูก" }
    }
}

# ============================================================
#  SECTION 8 — SESSION CLEANUP
# ============================================================
function Invoke-SessionCleanup {
    Write-Title "SESSION CLEANUP — ล้าง Temp Logs ที่ Script สร้าง"

    if (-not (Test-Path $script:BackupRoot)) {
        Write-Info "ไม่พบ backup root — ไม่มีอะไรต้องล้าง"
        return
    }

    $sessions = @(Get-ChildItem -Path $script:BackupRoot -Directory -EA SilentlyContinue | Sort-Object Name -Descending)
    if ($sessions.Count -eq 0) {
        Write-Info "ไม่พบ session ใดๆ"
        return
    }

    # ป้องกัน: ไม่ลบ session ล่าสุด
    $latestSession = $sessions[0]
    $toDelete = $sessions | Select-Object -Skip 1

    if ($toDelete.Count -eq 0) {
        Write-Info "มีแค่ session เดียว (session ล่าสุด) — ไม่มีอะไรให้ล้าง"
        Write-Info "Session ล่าสุด (จะไม่ถูกลบ): $($latestSession.Name)"
        return
    }

    Write-Info "Session ที่จะถูกลบ (เก่ากว่า session ล่าสุด):"
    $totalSize = 0
    foreach ($s in $toDelete) {
        $sizeKB = [math]::Round((Get-ChildItem $s.FullName -Recurse -EA SilentlyContinue | Measure-Object -Property Length -Sum).Sum / 1KB, 1)
        $totalSize += $sizeKB
        Write-Host "  - $($s.Name)  ($($sizeKB) KB)" -ForegroundColor DarkGray
    }
    Write-Host ""
    Write-Info "Session ล่าสุด (จะ**ไม่**ถูกลบ): $($latestSession.Name)"
    Write-Host ""
    Write-Warn "รวมขนาดที่จะลบ: $totalSize KB"
    Write-Warn "ไม่มีผลต่อไฟล์ FiveM/GTA/ReShade/ENB ใดๆ"
    Write-Host ""

    $ans = Read-Host "  พิมพ์ 'DELETE OLD' เพื่อยืนยัน หรือ Enter เพื่อยกเลิก"
    if ($ans.Trim() -ne "DELETE OLD") {
        Write-Info "ยกเลิก — ไม่มีการลบ"
        Log "SESSION CLEANUP: Cancelled by user"
        return
    }

    $deleted = 0
    $failed  = 0
    foreach ($s in $toDelete) {
        try {
            Remove-Item -Path $s.FullName -Recurse -Force -EA Stop
            Write-OK "ลบ: $($s.Name)"
            Log "SESSION CLEANUP DELETED: $($s.FullName)"
            $deleted++
        } catch {
            Write-Warn "ลบไม่ได้: $($s.Name) | $_"
            Log "SESSION CLEANUP FAIL: $($s.FullName) | $_" "WARN"
            $failed++
        }
    }

    Write-Host ""
    Write-OK "Cleanup เสร็จ: ลบ $deleted sessions | ล้มเหลว: $failed"
    Log "SESSION CLEANUP DONE: deleted=$deleted failed=$failed"
}

# ============================================================
#  MAIN MENU
# ============================================================
function Show-Banner {
    Clear-Host
    Write-Host ""
    Write-Host "  +================================================================+" -ForegroundColor Cyan
    Write-Host "  |   Cornner FiveM PvP Legit Performance Pack                     |" -ForegroundColor Cyan
    Write-Host "  |   $($script:Version.PadRight(62))|" -ForegroundColor DarkCyan
    Write-Host "  |   AMD Ryzen 7 9800X3D | RTX 5070 Ti | Win 10 Pro 22H2          |" -ForegroundColor DarkCyan
    Write-Host "  +================================================================+" -ForegroundColor Cyan
    Write-Host ""
    if ($script:IsAdmin) {
        Write-Host "  Status: " -NoNewline
        Write-Host "Run as Administrator [OK]" -ForegroundColor Green
    } else {
        Write-Host "  Status: " -NoNewline
        Write-Host "NOT Admin -- Audit/Preview OK, Tune ต้องการ Admin" -ForegroundColor Yellow
    }
    if (-not [string]::IsNullOrWhiteSpace($script:BackupDir)) {
        Write-Host "  Backup : $($script:BackupDir)" -ForegroundColor DarkGray
    }
    Write-Host ""
    Write-Host "  [1] Audit Only           - ตรวจสภาพระบบ ไม่แก้อะไร" -ForegroundColor White
    Write-Host "  [2] PvP Safe Tune        - Preview → ยืนยัน → Apply (Admin)" -ForegroundColor Green
    Write-Host "  [3] PvP Aggressive Tune  - Preview → ยืนยัน → Apply (Admin)" -ForegroundColor Yellow
    Write-Host "  [4] FiveM Plugin Check   - ตรวจ hook/DLL/ASI เสี่ยง" -ForegroundColor Magenta
    Write-Host "  [5] Restore              - กู้คืนจาก backup session" -ForegroundColor DarkYellow
    Write-Host "  [6] Export Report        - บันทึก report ไปที่ Desktop" -ForegroundColor Cyan
    Write-Host "  [7] Dry Run Preview      - ดู Before→After โดยไม่แก้อะไร" -ForegroundColor DarkCyan
    Write-Host "  [8] Session Cleanup      - ล้าง session logs เก่า (ปลอดภัย)" -ForegroundColor DarkGray
    Write-Host "  [0] Exit" -ForegroundColor DarkGray
    Write-Host ""
}

# ─── Init ──────────────────────────────────────────────────
$script:PluginScanResults  = @()
$script:LastPingResults    = @{}

# ─── Main Loop ─────────────────────────────────────────────
do {
    Show-Banner
    $choiceInput = Read-Host "  เลือก"
    switch ($choiceInput.Trim()) {
        "1" { Invoke-Audit }
        "2" { Invoke-SafeTune }
        "3" { Invoke-AggressiveTune }
        "4" { Invoke-PluginCheck }
        "5" { Invoke-Restore }
        "6" { Export-Report }
        "7" { Invoke-DryRunMenu }
        "8" { Invoke-SessionCleanup }
        "0" { break }
        default { Write-Warn "เลือกไม่ถูก กรุณาเลือก 0-8" }
    }
    if ($choiceInput.Trim() -ne "0") {
        Write-Host ""
        Write-Host "  กด Enter เพื่อกลับเมนูหลัก..." -ForegroundColor DarkGray
        $null = Read-Host
    }
} while ($choiceInput.Trim() -ne "0")

Write-Host ""
Write-Host "  ขอบคุณที่ใช้ Cornner FiveM PvP Legit Performance Pack $($script:Version)" -ForegroundColor Cyan
Write-Host "  Backup อยู่ที่: C:\ProgramData\CornnerPvP\" -ForegroundColor DarkGray
Write-Host ""

# ============================================================
#  END OF PART 3  |  END OF SCRIPT
# ============================================================
