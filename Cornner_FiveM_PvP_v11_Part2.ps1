# ============================================================
#  Cornner FiveM PvP Legit Performance Pack v1.1 SAFE PRO
#  PART 2/3 — Dry Run, Safe Tune, Aggressive Tune, Plugin Check
# ============================================================

# ─── DRY RUN PREVIEW ENGINE ────────────────────────────────
function Show-SafeTunePreview {
    Write-Title "DRY RUN PREVIEW — PvP Safe Tune"
    Write-DryRun "รายการที่จะเปลี่ยนถ้ากด Apply:"
    Write-Host ""

    $previews = @(
        @{
            Setting = "HKCU:\SOFTWARE\Microsoft\GameBar  AutoGameModeEnabled"
            Before  = (Get-RegValue "HKCU:\SOFTWARE\Microsoft\GameBar" "AutoGameModeEnabled" "(ไม่ได้ตั้ง)").ToString()
            After   = "1 (Game Mode On)"
        },
        @{
            Setting = "HKCU:\SOFTWARE\Microsoft\GameBar  ShowGameBar"
            Before  = (Get-RegValue "HKCU:\SOFTWARE\Microsoft\GameBar" "ShowGameBar" "(ไม่ได้ตั้ง)").ToString()
            After   = "0 (Off)"
        },
        @{
            Setting = "HKCU:\System\GameConfigStore  GameDVR_Enabled"
            Before  = (Get-RegValue "HKCU:\System\GameConfigStore" "GameDVR_Enabled" "(ไม่ได้ตั้ง)").ToString()
            After   = "0 (Disabled)"
        },
        @{
            Setting = "HKCU:\System\GameConfigStore  GameDVR_FSEBehaviorMode"
            Before  = (Get-RegValue "HKCU:\System\GameConfigStore" "GameDVR_FSEBehaviorMode" "(ไม่ได้ตั้ง)").ToString()
            After   = "2"
        },
        @{
            Setting = "HKLM:\...Multimedia\SystemProfile\Tasks\Games  GPU Priority"
            Before  = (Get-RegValue "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "GPU Priority" "(ไม่ได้ตั้ง)").ToString()
            After   = "8"
        },
        @{
            Setting = "HKLM:\...Multimedia\SystemProfile\Tasks\Games  Priority"
            Before  = (Get-RegValue "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Priority" "(ไม่ได้ตั้ง)").ToString()
            After   = "6"
        },
        @{
            Setting = "HKLM:\...Multimedia\SystemProfile\Tasks\Games  Scheduling Category"
            Before  = (Get-RegValue "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Scheduling Category" "(ไม่ได้ตั้ง)").ToString()
            After   = "High"
        },
        @{
            Setting = "Power Plan"
            Before  = "แผนปัจจุบัน ($(& powercfg /getactivescheme 2>$null | Select-String '[0-9a-f-]{36}' | ForEach-Object {$_.Matches[0].Value}))"
            After   = "สร้างแผนใหม่ 'Cornner FiveM PvP v1.1 SAFE PRO' + ถามก่อน Activate"
        },
        @{
            Setting = "USB Selective Suspend (ในแผนใหม่เท่านั้น)"
            Before  = "ตามแผนเดิม"
            After   = "Disabled (AC + DC)"
        }
    )

    foreach ($p in $previews) {
        Write-Host ("  {0,-58}" -f $p.Setting) -ForegroundColor White -NoNewline
        Write-Host (" Before: {0,-20}" -f $p.Before) -ForegroundColor DarkGray -NoNewline
        Write-Host (" → After: {0}" -f $p.After) -ForegroundColor Cyan
    }
    Write-Host ""
    Add-ChangeLog -Category "Preview" -SettingName "Safe Tune Preview Generated" -Before "" -After "" -Applied $false -RestoreAvailable $false
}

function Show-AggressiveTunePreview {
    param([string[]]$AdapterNames)
    Write-Title "DRY RUN PREVIEW — PvP Aggressive Tune"
    Write-DryRun "รายการที่จะเปลี่ยนถ้ากด Apply (ต้องการ Backup NIC ก่อน):"
    Write-Host ""

    Write-Host "  [Network Adapter Settings]" -ForegroundColor Magenta
    $nicProps = @("*EEE","*GreenEthernet","*PowerSavingMode","*SelectiveSuspend")
    foreach ($name in $AdapterNames) {
        foreach ($prop in $nicProps) {
            try {
                $cur = Get-NetAdapterAdvancedProperty -Name $name -RegistryKeyword $prop -EA SilentlyContinue
                if ($cur) {
                    Write-Host ("  {0,-20} {1,-30} Before: {2,-10} → After: 0 (Disabled)" -f $name, $prop, $cur.RegistryValue) -ForegroundColor Cyan
                }
            } catch {}
        }
    }

    Write-Host ""
    Write-Host "  [Interrupt Moderation]" -ForegroundColor Magenta
    foreach ($name in $AdapterNames) {
        try {
            $im = Get-NetAdapterAdvancedProperty -Name $name -RegistryKeyword "*InterruptModeration" -EA SilentlyContinue
            if ($im) {
                Write-Host ("  {0,-20} *InterruptModeration  Before: {1,-10} → ถามก่อนเปลี่ยน" -f $name, $im.RegistryValue) -ForegroundColor Yellow
            }
        } catch {}
    }

    Write-Host ""
    Write-Host "  [Ping Test]" -ForegroundColor Magenta
    Write-Host "  จะทดสอบ 50 packets ไป: Gateway, 1.1.1.1, 8.8.8.8" -ForegroundColor DarkGray
    Write-Host ""
}

# ============================================================
#  SECTION 2 — PvP SAFE TUNE
# ============================================================
function New-FiveMPowerPlan {
    Write-Step "สร้าง Power Plan สำหรับ FiveM"
    $planName = "Cornner FiveM PvP v1.1 SAFE PRO"

    # ตรวจว่ามีแผนชื่อนี้อยู่แล้วไหม
    $existingPlans = & powercfg /list 2>$null
    $existingFiveM = $existingPlans | Select-String "FiveM PvP"

    if ($existingFiveM) {
        Write-Warn "พบแผน FiveM PvP อยู่แล้ว:"
        $existingFiveM | ForEach-Object { Write-Info "  $_" }
        $useExisting = Read-Host "  ต้องการใช้แผนที่มีอยู่ (y) หรือสร้างใหม่ (n)?"
        if ($useExisting.Trim().ToLower() -eq "y") {
            if ($existingFiveM.ToString() -match "([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})") {
                $script:NewPlanGuid = $Matches[1]
                Write-OK "ใช้แผนเดิม: $($script:NewPlanGuid)"
                Log "POWER PLAN: Using existing $($script:NewPlanGuid)"
                return $true
            }
        }
    }

    # Duplicate จาก High Performance
    $hpGuid = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"
    try {
        $dupOut = & powercfg /duplicatescheme $hpGuid 2>$null
        if ($dupOut -match "([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})") {
            $newGuid = $Matches[1]
            & powercfg /changename $newGuid "$planName" "CornnerPvP v1.1 - FiveM PvP tuned plan" 2>$null
            $script:NewPlanGuid = $newGuid
            Write-OK "สร้างแผนใหม่: $planName ($newGuid)"
            Log "POWER PLAN CREATED: $newGuid | $planName"
            Add-ChangeLog -Category "Power" -SettingName "Power Plan Created" -Before "High Performance (base)" -After "$planName ($newGuid)" -Applied $true -RestoreCmd "powercfg /setactive $($script:OriginalPlanGuid)" -RestoreAvailable $true
            return $true
        }
    } catch {}

    # Fallback: duplicate Balanced
    try {
        $balGuid = "381b4222-f694-41f0-9685-ff5bb260df2e"
        $dupOut  = & powercfg /duplicatescheme $balGuid 2>$null
        if ($dupOut -match "([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})") {
            $newGuid = $Matches[1]
            & powercfg /changename $newGuid "$planName" "CornnerPvP v1.1 - FiveM PvP tuned plan" 2>$null
            $script:NewPlanGuid = $newGuid
            Write-Warn "สร้างแผนจาก Balanced (ไม่พบ High Performance): $newGuid"
            Log "POWER PLAN CREATED (from Balanced): $newGuid"
            return $true
        }
    } catch {}

    Write-Err "ไม่สามารถสร้าง Power Plan ใหม่ได้"
    Log "POWER PLAN CREATE FAILED" "ERROR"
    return $false
}

function Set-UsbSuspendOnNewPlan {
    if ([string]::IsNullOrWhiteSpace($script:NewPlanGuid)) {
        Write-Warn "ไม่มี Power Plan ใหม่ — ข้าม USB Suspend setting"
        return
    }
    try {
        & powercfg /setacvalueindex $script:NewPlanGuid 2aa0ec68-8928-4c17-b7c7-f63e4f8f0600 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>$null
        & powercfg /setdcvalueindex $script:NewPlanGuid 2aa0ec68-8928-4c17-b7c7-f63e4f8f0600 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>$null
        Write-OK "USB Selective Suspend: Disabled ในแผนใหม่"
        Log "USB SUSPEND: Disabled on plan $($script:NewPlanGuid)"
        Add-ChangeLog -Category "Power" -SettingName "USB Selective Suspend" -Before "Enabled (default)" -After "Disabled (new plan only)" -Applied $true -RestoreAvailable $true -RestoreCmd "powercfg /setactive $($script:OriginalPlanGuid)"
    } catch {
        Write-Warn "ตั้ง USB Suspend ไม่ได้: $_"
        Log "USB SUSPEND FAIL: $_" "WARN"
    }
}

function Invoke-SafeTune {
    if (-not (Assert-Admin)) { return }
    Write-Title "PvP SAFE TUNE v1.1"

    # Safety check ก่อน
    if (-not (Invoke-SafetyScanner)) {
        Write-Err "Script ไม่ผ่าน Safety Scanner — ยกเลิก"
        return
    }

    # Preview ก่อน
    Show-SafeTunePreview
    if (-not (Confirm-Action -RequiredWord "APPLY SAFE" -Prompt "ตรวจสอบ Before→After ด้านบนแล้ว ต้องการ Apply?")) {
        Write-Info "ยกเลิก — ไม่มีการแก้ไขใดๆ"
        Log "SAFE TUNE: Cancelled by user"
        return
    }

    # Backup ก่อนทุกครั้ง
    Invoke-FullBackup
    New-OptionalRestorePoint

    # 1. Game Mode
    Write-Step "เปิด Windows Game Mode"
    $before = (Get-RegValue "HKCU:\SOFTWARE\Microsoft\GameBar" "AutoGameModeEnabled" "(ไม่ได้ตั้ง)").ToString()
    if (Set-RegValueSafe "HKCU:\SOFTWARE\Microsoft\GameBar" "AutoGameModeEnabled" 1 "DWord") {
        Add-ChangeLog -Category "GameMode" -SettingName "AutoGameModeEnabled" -Before $before -After "1" -Applied $true -RestoreCmd "Set-ItemProperty HKCU:\SOFTWARE\Microsoft\GameBar AutoGameModeEnabled $before" -RestoreAvailable $true
        Write-OK "Game Mode: On"
    }

    # 2. ปิด Xbox Game Bar
    Write-Step "ปิด Xbox Game Bar"
    $before = (Get-RegValue "HKCU:\SOFTWARE\Microsoft\GameBar" "ShowGameBar" "(ไม่ได้ตั้ง)").ToString()
    if (Set-RegValueSafe "HKCU:\SOFTWARE\Microsoft\GameBar" "ShowGameBar" 0 "DWord") {
        Add-ChangeLog -Category "GameBar" -SettingName "ShowGameBar" -Before $before -After "0" -Applied $true -RestoreAvailable $true
        Write-OK "GameBar: Off"
    }

    # 3. ปิด GameDVR
    Write-Step "ปิด GameDVR Capture"
    $dvrSettings = @(
        @{ Name = "GameDVR_Enabled"; Val = 0 },
        @{ Name = "GameDVR_FSEBehaviorMode"; Val = 2 }
    )
    foreach ($s in $dvrSettings) {
        $before = (Get-RegValue "HKCU:\System\GameConfigStore" $s.Name "(ไม่ได้ตั้ง)").ToString()
        if (Set-RegValueSafe "HKCU:\System\GameConfigStore" $s.Name $s.Val "DWord") {
            Add-ChangeLog -Category "GameDVR" -SettingName $s.Name -Before $before -After $s.Val.ToString() -Applied $true -RestoreAvailable $true
        }
    }
    Write-OK "GameDVR: Off"

    # 4. SystemProfile Games Priority
    Write-Step "ปรับ SystemProfile Games Priority"
    $gamePath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games"
    $gpSettings = @(
        @{ Name = "GPU Priority"; Val = 8; Type = "DWord" },
        @{ Name = "Priority";     Val = 6; Type = "DWord" },
        @{ Name = "Scheduling Category"; Val = "High"; Type = "String" }
    )
    foreach ($s in $gpSettings) {
        $before = (Get-RegValue $gamePath $s.Name "(ไม่ได้ตั้ง)").ToString()
        if (Set-RegValueSafe $gamePath $s.Name $s.Val $s.Type) {
            Add-ChangeLog -Category "SystemProfile" -SettingName $s.Name -Before $before -After $s.Val.ToString() -Applied $true -RestoreAvailable $true
        }
    }
    Write-OK "SystemProfile Games: GPU Priority=8, Priority=6, Scheduling=High"

    # 5. สร้าง Power Plan ใหม่
    Write-Step "สร้างและตั้งค่า Power Plan ใหม่"
    if (New-FiveMPowerPlan) {
        Set-UsbSuspendOnNewPlan

        # ถามก่อน Activate
        $activateNow = Read-Host "  ต้องการ Activate แผน 'Cornner FiveM PvP v1.1 SAFE PRO' ตอนนี้? (y/n)"
        if ($activateNow.Trim().ToLower() -eq "y") {
            try {
                & powercfg /setactive $script:NewPlanGuid 2>$null
                Write-OK "Activated: Cornner FiveM PvP v1.1 SAFE PRO"
                Log "POWER PLAN ACTIVATED: $($script:NewPlanGuid)"
                Add-ChangeLog -Category "Power" -SettingName "Active Plan" -Before $script:OriginalPlanGuid -After $script:NewPlanGuid -Applied $true -RestoreCmd "powercfg /setactive $($script:OriginalPlanGuid)" -RestoreAvailable $true
            } catch { Write-Warn "Activate plan ไม่ได้: $_" }
        } else {
            Write-Info "แผนใหม่ถูกสร้างแต่ยังไม่ Activate — เปลี่ยนได้ใน Power Options"
        }
    }

    # 6. HAGS — แนะนำเท่านั้น
    Write-Step "Hardware-Accelerated GPU Scheduling (HAGS) — ข้อมูลเท่านั้น"
    $hagsVal = Get-RegValue "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" $null
    if ($hagsVal -eq 2) { Write-OK "HAGS: เปิดอยู่แล้ว ✔" }
    else {
        Write-Warn "HAGS ยังไม่ได้เปิด — Script ไม่บังคับเปลี่ยน"
        Write-Info "ไปตั้งเองที่: Settings > Display > Graphics > Change default graphics settings"
        Write-Info "แนะนำเปิด: ถ้าใช้ NVIDIA driver 510+ + Win10 21H1+ หรือ Win11"
    }

    # 7. Overlay Reminder
    Write-Step "Overlay ที่อาจกิน Latency — ตรวจเท่านั้น"
    $overlayKw = @("Discord","GeForce","nvcontainer","OBS","RivaTuner","MSIAfterburner","iCUE")
    $found = Get-Process -EA SilentlyContinue | Where-Object {
        $pn = $_.ProcessName
        ($overlayKw | Where-Object { $pn -match $_ }).Count -gt 0
    }
    if ($found) {
        Write-Warn "พบ overlay/background process ที่อาจกิน latency:"
        $found | ForEach-Object { Write-Warn "  $($_.ProcessName.PadRight(25)) — พิจารณาปิดระหว่างเล่น" }
        Write-Info "Script ไม่ปิดเอง — ตัดสินใจเองก่อนเข้าเกม"
    } else { Write-OK "ไม่พบ overlay process ที่น่ากังวล" }

    Write-OK "`n  Safe Tune เสร็จสิ้น — แนะนำ Restart เพื่อให้ค่าทั้งหมดมีผล"
    Log "SAFE TUNE COMPLETE"
}

# ============================================================
#  SECTION 3 — PvP AGGRESSIVE TUNE
# ============================================================
function Invoke-AggressiveTune {
    if (-not (Assert-Admin)) { return }
    Write-Title "PvP AGGRESSIVE TUNE v1.1"

    if (-not (Invoke-SafetyScanner)) {
        Write-Err "Script ไม่ผ่าน Safety Scanner — ยกเลิก"
        return
    }

    # หา active adapters ก่อน preview
    $adapters = @()
    try {
        $adapters = @(Get-NetAdapter -EA Stop | Where-Object {
            $_.Status -eq "Up" -and
            $_.InterfaceDescription -notmatch "Loopback|Virtual|VMware|VirtualBox|Hyper-V|Bluetooth|WAN Miniport|Tunnel|Teredo"
        })
    } catch { Write-Warn "ดึง adapter ไม่ได้" }

    $adapterNames = $adapters | ForEach-Object { $_.Name }

    # Preview ก่อน
    Show-AggressiveTunePreview -AdapterNames $adapterNames

    if (-not (Confirm-Action -RequiredWord "APPLY AGGRESSIVE" -Prompt "ตรวจสอบรายการด้านบนแล้ว ต้องการ Apply Aggressive Tune?")) {
        Write-Info "ยกเลิก — ไม่มีการแก้ไขใดๆ"
        Log "AGGRESSIVE TUNE: Cancelled by user"
        return
    }

    # Backup ก่อน (ถ้ายังไม่ได้ backup ใน session นี้)
    if (-not (Test-Path $script:BackupDir)) {
        Invoke-FullBackup
        New-OptionalRestorePoint
    } else {
        Write-Info "ใช้ Backup ที่มีอยู่แล้ว: $($script:BackupDir)"
    }

    # 1. Startup Check (แนะนำเท่านั้น)
    Write-Step "ตรวจ Startup Items (แนะนำ — ไม่ปิดเอง)"
    try {
        $startups = Get-CimInstance Win32_StartupCommand -EA SilentlyContinue
        $heavyKw  = @("Discord","Steam","Epic","Spotify","OneDrive","Teams","Zoom","Slack","Dropbox","Razer","CORSAIR","HWiNFO","Afterburner","RivaTuner","Logitech","SteelSeries")
        $found    = $startups | Where-Object {
            $item = $_
            ($heavyKw | Where-Object { $item.Name -match $_ -or $item.Command -match $_ }).Count -gt 0
        }
        if ($found) {
            Write-Warn "แนะนำปิดใน Task Manager > Startup ก่อนเล่น:"
            $found | ForEach-Object { Write-Warn "  $($_.Name.PadRight(30)) | $($_.Command)" }
        } else { Write-OK "Startup ดูปกติ" }
    } catch { Write-Warn "ดึง startup ไม่ได้" }

    # 2. NIC Power Saving
    Write-Step "ปรับ NIC — ปิด Power Saving Properties"
    $nicPropTargets = @("*EEE","*GreenEthernet","*PowerSavingMode","*SelectiveSuspend","*WakeOnMagicPacket","*WakeOnPattern")
    foreach ($adapter in $adapters) {
        Write-Info "กำลังปรับ: $($adapter.Name)"
        foreach ($prop in $nicPropTargets) {
            try {
                $existing = Get-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $prop -EA SilentlyContinue
                if ($existing) {
                    $before = $existing.RegistryValue
                    Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $prop -RegistryValue 0 -EA Stop
                    Write-OK "  $prop: $before → 0 (Disabled)"
                    Log "NIC SET: $($adapter.Name) $prop = 0 (was $before)"
                    Add-ChangeLog -Category "NIC" -SettingName "$($adapter.Name) $prop" -Before $before.ToString() -After "0" -Applied $true -RestoreCmd "Set-NetAdapterAdvancedProperty -Name '$($adapter.Name)' -RegistryKeyword '$prop' -RegistryValue $before" -RestoreAvailable $true
                }
            } catch {
                # Property ไม่มีหรือตั้งไม่ได้ — ข้าม
            }
        }
    }

    # 3. Interrupt Moderation — ถามก่อน
    Write-Step "Interrupt Moderation — ถามก่อนเปลี่ยน"
    foreach ($adapter in $adapters) {
        try {
            $im = Get-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword "*InterruptModeration" -EA SilentlyContinue
            if ($im) {
                Write-Info "$($adapter.Name) Interrupt Moderation ปัจจุบัน: $($im.RegistryValue)"
                if ($im.RegistryValue -ne 0) {
                    Write-Warn "  Disable IM = latency ลดลง แต่ CPU usage สูงขึ้นเล็กน้อย"
                    $choice = Read-Host "  Disable Interrupt Moderation สำหรับ $($adapter.Name)? (y/n)"
                    if ($choice.Trim().ToLower() -eq "y") {
                        $before = $im.RegistryValue
                        Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword "*InterruptModeration" -RegistryValue 0 -EA SilentlyContinue
                        Write-OK "  Interrupt Moderation: Disabled"
                        Log "NIC IM: $($adapter.Name) disabled (was $before)"
                        Add-ChangeLog -Category "NIC" -SettingName "$($adapter.Name) *InterruptModeration" -Before $before.ToString() -After "0" -Applied $true -RestoreCmd "Set-NetAdapterAdvancedProperty -Name '$($adapter.Name)' -RegistryKeyword '*InterruptModeration' -RegistryValue $before" -RestoreAvailable $true
                    } else { Write-Info "  ข้าม" }
                } else { Write-OK "  Interrupt Moderation: ปิดอยู่แล้ว ✔" }
            }
        } catch {}
    }

    # 4. RSS Check
    Write-Step "Receive Side Scaling (RSS)"
    foreach ($adapter in $adapters) {
        try {
            $rss = Get-NetAdapterRss -Name $adapter.Name -EA SilentlyContinue
            if ($rss) {
                if ($rss.Enabled) { Write-OK "$($adapter.Name) RSS: Enabled ✔" }
                else {
                    Write-Warn "$($adapter.Name) RSS: Disabled — แนะนำให้เปิด:"
                    Write-Info "  Enable-NetAdapterRss -Name '$($adapter.Name)'"
                }
            }
        } catch {}
    }

    # 5. TCP Autotuning — ตรวจ แนะนำ ไม่แก้
    Write-Step "TCP Autotuning — ตรวจสอบ (ไม่แก้ถาวร)"
    try {
        $tcpGlobal = & netsh int tcp show global 2>$null
        $autoLine  = ($tcpGlobal | Select-String "Receive Window Auto-Tuning").ToString().Trim()
        Write-Info "TCP Autotuning: $autoLine"
        if ($autoLine -match "disabled") {
            Write-Warn "TCP Autotuning ปิดอยู่ — อาจกระทบ throughput"
            Write-Info "แนะนำ (รันเอง): netsh int tcp set global autotuninglevel=normal"
        } elseif ($autoLine -match "normal") {
            Write-OK "TCP Autotuning: Normal ✔"
        }
    } catch {}

    # 6. Ping / Packet Loss (50 packets)
    Write-Step "Network Latency & Packet Loss Test (50 packets)"
    $targets = [System.Collections.Generic.List[hashtable]]::new()
    $targets.Add(@{ Host = "1.1.1.1"; Label = "Cloudflare DNS" })
    $targets.Add(@{ Host = "8.8.8.8"; Label = "Google DNS" })

    # หา Gateway
    try {
        $gwIp = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" -EA SilentlyContinue |
                 Sort-Object RouteMetric | Select-Object -First 1).NextHop
        if (-not [string]::IsNullOrWhiteSpace($gwIp)) {
            $targets.Insert(0, @{ Host = $gwIp; Label = "Gateway ($gwIp)" })
        }
    } catch {}

    $pingResults = @{}
    foreach ($t in $targets) {
        Write-Info "ทดสอบ $($t.Label) ($($t.Host)) — 50 packets..."
        try {
            $pings = Test-Connection -ComputerName $t.Host -Count 50 -EA SilentlyContinue
            if ($pings -and $pings.Count -gt 0) {
                $times = @($pings | ForEach-Object { $_.ResponseTime })
                $avg   = [math]::Round(($times | Measure-Object -Average).Average, 1)
                $min   = ($times | Measure-Object -Minimum).Minimum
                $max   = ($times | Measure-Object -Maximum).Maximum
                $loss  = 50 - $pings.Count
                $lossPct = [math]::Round(($loss / 50) * 100, 1)
                $color = if ($loss -eq 0 -and $avg -lt 50) { "Green" } elseif ($loss -le 3 -or $avg -lt 100) { "Yellow" } else { "Red" }
                Write-Host ("  {0,-28} avg={1,6}ms  min={2,4}ms  max={3,5}ms  loss={4}/50 ({5}%)" -f $t.Label, $avg, $min, $max, $loss, $lossPct) -ForegroundColor $color
                $pingResults[$t.Host] = @{ Avg = $avg; Min = $min; Max = $max; Loss = $loss; LossPct = $lossPct }
                Log "PING $($t.Host): avg=$avg min=$min max=$max loss=$loss/50"
            } else {
                Write-Warn "  $($t.Label): ไม่ได้รับ response"
                $pingResults[$t.Host] = @{ Avg = "N/A"; Loss = 50 }
                Log "PING $($t.Host): NO RESPONSE" "WARN"
            }
        } catch {
            Write-Warn "  $($t.Label): Error - $_"
        }
    }
    $script:LastPingResults = $pingResults

    Write-OK "`n  Aggressive Tune เสร็จสิ้น"
    Log "AGGRESSIVE TUNE COMPLETE"
}

# ============================================================
#  SECTION 4 — FiveM PLUGIN CLEAN CHECK
# ============================================================
function Get-FileRiskLevel {
    param($File)

    $nameLower  = $File.Name.ToLower()
    $ext        = $File.Extension.ToLower()
    $pathLower  = $File.FullName.ToLower()
    $ageHours   = ((Get-Date) - $File.LastWriteTime).TotalHours
    $riskLevel  = "Low"
    $reasons    = [System.Collections.Generic.List[string]]::new()

    # ── High Risk Keywords ───────────────────────────────
    $highKw = @("cheat","inject","bypass","aimbot","triggerbot","wallhack","esp","loader","crack","hack","trainer","kiddion","menyoo","simple trainer")
    foreach ($kw in $highKw) {
        if ($nameLower -match [regex]::Escape($kw)) {
            $riskLevel = "High"
            $reasons.Add("ชื่อมีคำเสี่ยง: $kw")
        }
    }

    # ── High: DLL/ASI อยู่ใน Temp/Downloads ผิดที่ ─────
    if (($ext -eq ".dll" -or $ext -eq ".asi") -and ($pathLower -match "\\temp\\" -or $pathLower -match "\\downloads\\")) {
        $riskLevel = "High"
        $reasons.Add("DLL/ASI อยู่ใน Temp/Downloads")
    }

    # ── ASI: Medium เริ่มต้น ─────────────────────────────
    if ($ext -eq ".asi" -and $riskLevel -eq "Low") {
        $riskLevel = "Medium"
        $reasons.Add("ASI file (game module injection)")
    }

    # ── Medium: Hook DLLs ─────────────────────────────────
    $hookDlls = @("dxgi.dll","d3d11.dll","dinput8.dll","winmm.dll","version.dll","dsound.dll")
    if ($hookDlls -contains $nameLower -and $riskLevel -eq "Low") {
        $riskLevel = "Medium"
        $reasons.Add("Known hook/proxy DLL name")
    }

    # ── Medium: ReShade / ENB / Upscaler ─────────────────
    $medKw = @("reshade","enb","enblocal","enbseries","nve","gtavupscaler","d3dcompiler")
    foreach ($kw in $medKw) {
        if ($nameLower -match $kw -and $riskLevel -eq "Low") {
            $riskLevel = "Medium"
            $reasons.Add("Shader/visual hook: $kw")
        }
    }

    # ── Review Needed: unsigned + new + dll ─────────────
    if ($riskLevel -eq "Low" -and $ext -eq ".dll" -and $ageHours -lt 24) {
        $riskLevel = "Review Needed"
        $reasons.Add("DLL ใหม่มาก (< 24h)")
    }

    # ── Signature check ──────────────────────────────────
    $sigStatus = "Unknown"
    try {
        $sig = Get-AuthenticodeSignature -FilePath $File.FullName -EA Stop
        $sigStatus = $sig.Status.ToString()
        if ($sig.Status -ne "Valid" -and $riskLevel -eq "Low" -and ($ext -eq ".dll" -or $ext -eq ".asi")) {
            $riskLevel = "Review Needed"
            $reasons.Add("Signature: $sigStatus")
        }
    } catch { $sigStatus = "Error" }

    # ── SHA256 ────────────────────────────────────────────
    $sha256 = "N/A"
    try { $sha256 = (Get-FileHash -Path $File.FullName -Algorithm SHA256 -EA Stop).Hash } catch {}

    return [PSCustomObject]@{
        Risk      = $riskLevel
        File      = $File.Name
        Path      = $File.FullName
        Size      = "$([math]::Round($File.Length/1KB,1)) KB"
        Modified  = $File.LastWriteTime.ToString("yyyy-MM-dd HH:mm")
        Signature = $sigStatus
        SHA256    = $sha256
        Reason    = ($reasons -join " | ")
    }
}

function Invoke-PluginCheck {
    Write-Title "FiveM Plugin Clean Check v1.1"

    $scanPaths = @(
        "$env:LOCALAPPDATA\FiveM\FiveM.app",
        "$env:LOCALAPPDATA\FiveM\FiveM.app\plugins",
        "$env:LOCALAPPDATA\FiveM",
        "$env:APPDATA\CitizenFX",
        "C:\Program Files\Epic Games\GTAV"
    )

    $allResults = [System.Collections.Generic.List[object]]::new()

    foreach ($scanPath in $scanPaths) {
        if (-not (Test-Path $scanPath)) { continue }
        Write-Step "สแกน: $scanPath"
        try {
            $files = Get-ChildItem -Path $scanPath -Recurse -File -Include "*.dll","*.asi","*.ini","*.exe" -EA SilentlyContinue |
                     Where-Object { $_.Length -gt 0 }
            foreach ($file in $files) {
                try {
                    $result = Get-FileRiskLevel -File $file
                    $allResults.Add($result)
                    if ($result.Risk -ne "Low") {
                        $color = switch ($result.Risk) {
                            "High"          { "Red" }
                            "Medium"        { "Yellow" }
                            "Review Needed" { "DarkYellow" }
                            default         { "DarkGray" }
                        }
                        Write-Host ("  [{0,-13}] {1}" -f $result.Risk, $result.File) -ForegroundColor $color
                        Write-Host ("                 {0}" -f $result.Path) -ForegroundColor DarkGray
                        if ($result.Reason) {
                            Write-Host ("                 ⚠ {0}" -f $result.Reason) -ForegroundColor $color
                        }
                    }
                } catch { Write-Warn "  Error scanning: $($file.Name)" }
            }
        } catch { Write-Warn "สแกน path ไม่ได้: $scanPath" }
    }

    # สรุป
    $highCnt   = @($allResults | Where-Object { $_.Risk -eq "High" }).Count
    $medCnt    = @($allResults | Where-Object { $_.Risk -eq "Medium" }).Count
    $revCnt    = @($allResults | Where-Object { $_.Risk -eq "Review Needed" }).Count

    Write-Host ""
    Write-Host "  ─── สรุปผลสแกน ────────────────────────────────────────" -ForegroundColor DarkCyan
    Write-Host ("  High Risk     : {0}" -f $highCnt) -ForegroundColor $(if($highCnt -gt 0){"Red"}else{"Green"})
    Write-Host ("  Medium Risk   : {0}" -f $medCnt) -ForegroundColor $(if($medCnt -gt 0){"Yellow"}else{"Green"})
    Write-Host ("  Review Needed : {0}" -f $revCnt) -ForegroundColor $(if($revCnt -gt 0){"DarkYellow"}else{"Green"})
    Write-Host ("  Total Scanned : {0}" -f $allResults.Count)

    if ($highCnt -gt 0) {
        Write-Err "⚠ พบไฟล์ HIGH RISK! ตรวจสอบและลบด้วยตัวเองก่อนเล่น FiveM"
    } elseif ($medCnt -gt 0 -or $revCnt -gt 0) {
        Write-Warn "พบไฟล์ที่ควรตรวจสอบ — ReShade/ENB ใช้งานได้ใน FiveM แต่ควรรู้แหล่งที่มา"
    } else {
        Write-OK "ไม่พบไฟล์น่าเป็นห่วง"
    }
    Write-Warn "Script ไม่ลบไฟล์ใดๆ ให้ตัดสินใจเองตาม path และ SHA256 ที่แสดง"

    $script:PluginScanResults = $allResults
    Log "PLUGIN CHECK: High=$highCnt Medium=$medCnt Review=$revCnt Total=$($allResults.Count)"
}

# ============================================================
#  END OF PART 2
# ============================================================
