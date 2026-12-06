# ================================================================
#   OA Guard Pro  v4.0 (Native Edition)
#   Windows Maintenance Suite
#   100% Native PowerShell - Security & Policy Bypass
# ================================================================
$ErrorActionPreference = "Continue"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# ---- Elevation Check ----
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-NOT $isAdmin) {
    [System.Windows.Forms.MessageBox]::Show("Please run this program as Administrator.", "Admin Required", "OK", "Warning")
    exit
}

# ================================================================
#  COLOR PALETTE
# ================================================================
$C = @{
    BG      = [System.Drawing.ColorTranslator]::FromHtml("#0c0c18")
    NavBG   = [System.Drawing.ColorTranslator]::FromHtml("#0a0a15")
    PanelBG = [System.Drawing.ColorTranslator]::FromHtml("#0f0f1e")
    OutBG   = [System.Drawing.ColorTranslator]::FromHtml("#07070f")
    Border  = [System.Drawing.ColorTranslator]::FromHtml("#1e1e38")
    Text    = [System.Drawing.Color]::White
    Dim     = [System.Drawing.ColorTranslator]::FromHtml("#6060a0")
    Accent  = [System.Drawing.ColorTranslator]::FromHtml("#00d4ff")
    Green   = [System.Drawing.ColorTranslator]::FromHtml("#00ff9c")
    Red     = [System.Drawing.ColorTranslator]::FromHtml("#ff4466")
    Orange  = [System.Drawing.ColorTranslator]::FromHtml("#ffaa00")
}

# ================================================================
#  SECTIONS + COMMANDS
# ================================================================
$sections = @(
    @{
        Name  = "Quick Repair"
        Icon  = "⚡"
        Color = "#00d4ff"
        Info  = "One-click comprehensive fix — runs an automated repair sequence."
        Commands = @(
            @{ Name="Quick Fix — All in one"; Icon="🚀"; Cmd="(ipconfig /flushdns)&&(netsh winsock reset)&&(netsh int ip reset)&&(del /q /f /s `"%TEMP%\*`" 2>&1)&&(sfc /scannow)"; Desc="Flushes DNS, resets network, clears Temp, and scans system files."; Safe=$true; Restart=$false; When="Use when the PC is slow, has network issues, or after malware removal." }
        )
    },
    @{
        Name  = "System Repair"
        Icon  = "🔧"
        Color = "#378add"
        Info  = "Repair corrupted Windows files using official Microsoft tools."
        Commands = @(
            @{ Name="SFC — System File Checker"; Icon="🔍"; Cmd="sfc /scannow"; Desc="Scans system files and repairs missing or corrupted ones."; Safe=$true; Restart=$false; When="Use when experiencing weird Windows errors or app crashes." },
            @{ Name="DISM — CheckHealth"; Icon="🏥"; Cmd="DISM /Online /Cleanup-Image /CheckHealth"; Desc="Extremely fast health check for the Windows system image."; Safe=$true; Restart=$false; When="Starting point — make it the first step before ScanHealth." },
            @{ Name="DISM — ScanHealth"; Icon="🔬"; Cmd="DISM /Online /Cleanup-Image /ScanHealth"; Desc="Deep scan that detects errors in the system image."; Safe=$true; Restart=$false; When="Use after CheckHealth if the result is unclear." },
            @{ Name="DISM — RestoreHealth"; Icon="🛠️"; Cmd="DISM /Online /Cleanup-Image /RestoreHealth"; Desc="Comprehensive system image repair — downloads correct files."; Safe=$true; Restart=$false; When="Use after ScanHealth confirms errors. Requires internet connection." }
        )
    },
    @{
        Name  = "Cleanup"
        Icon  = "🧹"
        Color = "#00ff9c"
        Info  = "Delete temporary files and free up disk space safely."
        Commands = @(
            @{ Name="Clear User TEMP"; Icon="🗑️"; Cmd='cmd /c del /q /f /s "%TEMP%\*" 2>&1'; Desc="Deletes your local temporary files — completely safe for apps."; Safe=$true; Restart=$false; When="Use daily or when PC feels sluggish to quickly free space." },
            @{ Name="Clear Windows TEMP"; Icon="🗑️"; Cmd="cmd /c del /q /f /s C:\Windows\Temp\* 2>&1"; Desc="Deletes system TEMP files — may require Admin rights."; Safe=$true; Restart=$false; When="Use alongside Clear User TEMP for better results." },
            @{ Name="Disk Cleanup (cleanmgr)"; Icon="💿"; Cmd="cleanmgr /sagerun:1"; Desc="Runs the official Windows Disk Cleanup utility."; Safe=$true; Restart=$false; When="Use monthly for a safe and comprehensive disk cleanup." },
            @{ Name="Prefetch Cleanup"; Icon="⚡"; Cmd='cmd /c del /q /f /s "C:\Windows\Prefetch\*" 2>&1'; Desc="Deletes old Prefetch data — Windows will automatically rebuild it."; Safe=$true; Restart=$false; When="Use if apps start slowly after a long period of system usage." }
        )
    },
    @{
        Name  = "Network Fix"
        Icon  = "🌐"
        Color = "#22d3ee"
        Info  = "Diagnose and repair network and internet connectivity issues."
        Commands = @(
            @{ Name="Flush DNS Cache"; Icon="🔄"; Cmd="ipconfig /flushdns"; Desc="Clears DNS cache — try this first if websites fail to load."; Safe=$true; Restart=$false; When="When sites won't load, DNS errors, or after changing DNS Servers." },
            @{ Name="Release & Renew IP"; Icon="🔃"; Cmd="ipconfig /release & ipconfig /renew"; Desc="Releases current IP and requests a new one."; Safe=$true; Restart=$false; When="When losing local network connection or getting a wrong IP." },
            @{ Name="Reset Winsock"; Icon="🔧"; Cmd="netsh winsock reset"; Desc="Resets the Winsock Catalog — fixes deep network conflicts."; Safe=$true; Restart=$true; When="When apps fail to connect despite working internet — requires restart." },
            @{ Name="Reset IP Stack"; Icon="🔧"; Cmd="netsh int ip reset"; Desc="Resets the IP protocol from scratch — a radical network fix."; Safe=$true; Restart=$true; When="Use with Reset Winsock for a full network repair — requires restart." },
            @{ Name="Display IP Info"; Icon="ℹ️"; Cmd="ipconfig /all"; Desc="Shows detailed information about all active network connections."; Safe=$true; Restart=$false; When="When needing IP, DNS, Gateway, or MAC Address information." },
            @{ Name="Test Connectivity (Ping)"; Icon="📡"; Cmd="ping 8.8.8.8 -n 4"; Desc="Tests connection to Google servers to verify internet access."; Safe=$true; Restart=$false; When="When doubting internet connectivity — a fast and easy test." }
        )
    },
    @{
        Name  = "Disk & Storage"
        Icon  = "💾"
        Color = "#f59e0b"
        Info  = "Check health and optimize your Hard Drive or SSD."
        Commands = @(
            @{ Name="CHKDSK — Schedule Scan"; Icon="🔍"; Cmd='cmd /c echo Y | chkdsk C: /f /r'; Desc="Schedules a comprehensive disk scan on the next boot."; Safe=$true; Restart=$true; When="When encountering disk errors, corrupted files, or sudden crashes." },
            @{ Name="Optimize Drive (SSD Trim)"; Icon="⚡"; Cmd="defrag C: /L /U /V"; Desc="Optimizes SSD performance via Trim command."; Safe=$true; Restart=$false; When="Use for SSDs monthly — never use /D on an SSD." },
            @{ Name="Show Disk Usage"; Icon="📊"; Cmd='cmd /c wmic logicaldisk get caption,size,freespace'; Desc="Displays total and free space for each connected drive."; Safe=$true; Restart=$false; When="When you quickly need to check available disk space." }
        )
    },
    @{
        Name  = "Windows Update"
        Icon  = "📦"
        Color = "#a78bfa"
        Info  = "Manage Windows updates and upgrade installed software."
        Commands = @(
            @{ Name="Upgrade All Apps (Winget)"; Icon="🔄"; Cmd="winget upgrade --all --silent --accept-source-agreements --accept-package-agreements"; Desc="Silently updates all software installed via Winget."; Safe=$true; Restart=$false; When="Use weekly to keep all your software updated and secure." },
            @{ Name="Update Winget Sources"; Icon="🔃"; Cmd="winget source update"; Desc="Updates the software lists in Winget repositories."; Safe=$true; Restart=$false; When="Use this first if Winget provides outdated results." },
            @{ Name="Force Windows Update"; Icon="📥"; Cmd='cmd /c usoclient StartScan && usoclient StartDownload && usoclient StartInstall'; Desc="Forces Windows to immediately check for and install available updates."; Safe=$true; Restart=$false; When="When you want to install Windows updates immediately without waiting." }
        )
    },
    @{
        Name  = "System Info"
        Icon  = "⚙️"
        Color = "#fb923c"
        Info  = "System information reports and administrative utilities."
        Commands = @(
            @{ Name="Force Group Policy Update"; Icon="🔒"; Cmd="gpupdate /force"; Desc="Applies system and domain group policies immediately."; Safe=$true; Restart=$false; When="Use after modifying Group Policies or in Domain environments." },
            @{ Name="Battery Health Report"; Icon="🔋"; Cmd='powercfg /batteryreport /output "%USERPROFILE%\Desktop\battery_report.html"'; Desc="Generates a comprehensive battery health HTML report on the Desktop."; Safe=$true; Restart=$false; When="To check current battery efficiency compared to original capacity." },
            @{ Name="Power Efficiency Report"; Icon="⚡"; Cmd='powercfg /energy /output "%USERPROFILE%\Desktop\energy_report.html"'; Desc="Analyzes power consumption and saves an HTML report to the Desktop."; Safe=$true; Restart=$false; When="Use to find out which hardware components consume the most power." },
            @{ Name="System Information"; Icon="💻"; Cmd="msinfo32"; Desc="Opens the official Windows msinfo32 diagnostic tool."; Safe=$true; Restart=$false; When="To view full PC specs — processor, memory, Windows version." },
            @{ Name="Open Event Viewer"; Icon="📋"; Cmd="eventvwr"; Desc="Opens Event Viewer to display system logs and errors."; Safe=$true; Restart=$false; When="For technicians: When investigating recurring system crashes or errors." },
            @{ Name="Resource Monitor"; Icon="📈"; Cmd="resmon"; Desc="Opens the advanced Resource Monitor (CPU, RAM, Disk, Network)."; Safe=$true; Restart=$false; When="For technicians: When checking which apps consume system resources." }
        )
    }
)

# ================================================================
#  LOG & REPORT SETUP
# ================================================================
$logPath = "$env:USERPROFILE\Desktop\OAGuard_v4_Log.txt"
function Write-Log($msg, $level = "INFO") {
    $ts = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    Add-Content -Path $logPath -Value "[$ts][$level] $msg" -Encoding UTF8
}

$reportItems = [System.Collections.Generic.List[hashtable]]::new()
function Add-Report($name, $success, $seconds, $details = "") {
    $reportItems.Add(@{ Name = $name; Success = $success; Seconds = $seconds; Details = $details; Time = (Get-Date).ToString("HH:mm:ss") })
}

# ================================================================
#  FORM SETUP
# ================================================================
$form = New-Object System.Windows.Forms.Form
$form.Text          = "OA Guard Pro  v4.0"
$form.Size          = New-Object System.Drawing.Size(1200, 750)
$form.MinimumSize   = New-Object System.Drawing.Size(960, 620)
$form.StartPosition = "CenterScreen"
$form.BackColor     = $C.BG
$form.ForeColor     = $C.Text
$form.Font          = New-Object System.Drawing.Font("Segoe UI", 10)

# ================================================================
#  HEADER BAR
# ================================================================
$header = New-Object System.Windows.Forms.Panel
$header.Dock      = "Top"
$header.Height    = 58
$header.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#07070f")
$form.Controls.Add($header)

$hdrLine = New-Object System.Windows.Forms.Panel
$hdrLine.Dock      = "Bottom"
$hdrLine.Height    = 1
$hdrLine.BackColor = $C.Border
$header.Controls.Add($hdrLine)

$logo = New-Object System.Windows.Forms.Label
$logo.Text      = "OA Guard Pro"
$logo.Font      = New-Object System.Drawing.Font("Segoe UI", 17, [System.Drawing.FontStyle]::Bold)
$logo.ForeColor = $C.Accent
$logo.Location  = New-Object System.Drawing.Point(16, 10)
$logo.AutoSize  = $true
$header.Controls.Add($logo)

$adminLbl = New-Object System.Windows.Forms.Label
$adminLbl.Text      = " ✓ ADMIN "
$adminLbl.ForeColor = $C.Green
$adminLbl.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#001a0a")
$adminLbl.Font      = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)
$adminLbl.AutoSize  = $true
$adminLbl.Location  = New-Object System.Drawing.Point(195, 19)
$header.Controls.Add($adminLbl)

$techLabel = New-Object System.Windows.Forms.Label
$techLabel.Text      = "Technician Mode"
$techLabel.ForeColor = $C.Dim
$techLabel.Font      = New-Object System.Drawing.Font("Segoe UI", 9)
$techLabel.AutoSize  = $true
$techLabel.Location  = New-Object System.Drawing.Point(900, 20)
$techLabel.Anchor    = "Top, Right"
$header.Controls.Add($techLabel)

$techCheck = New-Object System.Windows.Forms.CheckBox
$techCheck.Text      = ""
$techCheck.AutoSize  = $true
$techCheck.Location  = New-Object System.Drawing.Point(880, 20)
$techCheck.Anchor    = "Top, Right"
$header.Controls.Add($techCheck)

$reportBtn = New-Object System.Windows.Forms.Button
$reportBtn.Text      = "📋 Report"
$reportBtn.Size      = New-Object System.Drawing.Size(95, 28)
$reportBtn.Location  = New-Object System.Drawing.Point(1050, 15)
$reportBtn.Anchor    = "Top, Right"
$reportBtn.FlatStyle = "Flat"
$reportBtn.FlatAppearance.BorderSize = 1
$reportBtn.FlatAppearance.BorderColor = $C.Border
$reportBtn.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#1a1a30")
$reportBtn.ForeColor = $C.Text
$reportBtn.Cursor    = [System.Windows.Forms.Cursors]::Hand
$header.Controls.Add($reportBtn)

# ================================================================
#  STATUS BAR
# ================================================================
$statusBar = New-Object System.Windows.Forms.Panel
$statusBar.Dock      = "Bottom"
$statusBar.Height    = 32
$statusBar.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#06060e")
$form.Controls.Add($statusBar)

$dot = New-Object System.Windows.Forms.Label
$dot.Text      = "●"
$dot.Font      = New-Object System.Drawing.Font("Segoe UI", 12)
$dot.ForeColor = $C.Green
$dot.AutoSize  = $true
$dot.Location  = New-Object System.Drawing.Point(10, 4)
$statusBar.Controls.Add($dot)

$statusLbl = New-Object System.Windows.Forms.Label
$statusLbl.Text      = "Ready  —  Select a section, then click a command."
$statusLbl.ForeColor = $C.Green
$statusLbl.Font      = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)
$statusLbl.Location  = New-Object System.Drawing.Point(28, 9)
$statusLbl.AutoSize  = $true
$statusBar.Controls.Add($statusLbl)

$script:pulseState = $true
$pulseT = New-Object System.Windows.Forms.Timer
$pulseT.Interval = 600
$pulseT.Add_Tick({
    if ($script:pulseState) { $dot.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#005533"); $script:pulseState = $false }
    else { $dot.ForeColor = $C.Green; $script:pulseState = $true }
})
$pulseT.Start()

# ================================================================
#  MAIN LAYOUT
# ================================================================
$main = New-Object System.Windows.Forms.Panel
$main.Dock = "Fill"
$form.Controls.Add($main)
$form.Controls.SetChildIndex($main, 0)

$nav = New-Object System.Windows.Forms.Panel
$nav.Width = 180; $nav.Dock = "Left"; $nav.BackColor = $C.NavBG
$main.Controls.Add($nav)

$col2 = New-Object System.Windows.Forms.Panel
$col2.Width = 310; $col2.Dock = "Left"; $col2.BackColor = $C.PanelBG
$main.Controls.Add($col2)

$col2Hdr = New-Object System.Windows.Forms.Panel
$col2Hdr.Height = 50; $col2Hdr.Dock = "Top"; $col2Hdr.BackColor = $C.NavBG
$col2.Controls.Add($col2Hdr)

$sectionTitle = New-Object System.Windows.Forms.Label
$sectionTitle.Text = "  Select a section →"
$sectionTitle.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$sectionTitle.ForeColor = $C.Dim
$sectionTitle.Dock = "Fill"; $sectionTitle.TextAlign = "MiddleLeft"
$col2Hdr.Controls.Add($sectionTitle)

$cmdScroll = New-Object System.Windows.Forms.Panel
$cmdScroll.Dock = "Fill"; $cmdScroll.AutoScroll = $true
$col2.Controls.Add($cmdScroll)

$col3 = New-Object System.Windows.Forms.Panel
$col3.Dock = "Fill"; $col3.BackColor = $C.OutBG
$main.Controls.Add($col3)

$infoPanel = New-Object System.Windows.Forms.Panel
$infoPanel.Height = 100; $infoPanel.Dock = "Top"; $infoPanel.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#0a0a18")
$infoPanel.Padding = New-Object System.Windows.Forms.Padding(14)
$col3.Controls.Add($infoPanel)

$infoTitleLbl = New-Object System.Windows.Forms.Label
$infoTitleLbl.Text = "Command Information"
$infoTitleLbl.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
$infoTitleLbl.ForeColor = $C.Accent; $infoTitleLbl.Dock = "Top"; $infoTitleLbl.Height = 22
$infoPanel.Controls.Add($infoTitleLbl)

$infoBody = New-Object System.Windows.Forms.Label
$infoBody.Text = "Hover over a command to see details."
$infoBody.Font = New-Object System.Drawing.Font("Segoe UI", 8.5)
$infoBody.ForeColor = $C.Dim; $infoBody.Dock = "Fill"
$infoPanel.Controls.Add($infoBody)

$outputBox = New-Object System.Windows.Forms.RichTextBox
$outputBox.Dock = "Fill"; $outputBox.BackColor = $C.OutBG
$outputBox.ForeColor = [System.Drawing.ColorTranslator]::FromHtml("#b0b0d0")
$outputBox.Font = New-Object System.Drawing.Font("Cascadia Code", 9)
$outputBox.BorderStyle = "None"; $outputBox.ReadOnly = $true
$col3.Controls.Add($outputBox)
$col3.Controls.SetChildIndex($outputBox, 0)

$progressPanel = New-Object System.Windows.Forms.Panel
$progressPanel.Height = 4; $progressPanel.Dock = "Bottom"; $progressPanel.BackColor = $C.Border
$col3.Controls.Add($progressPanel)

$progressBar = New-Object System.Windows.Forms.Panel
$progressBar.Height = 4; $progressBar.Width = 0; $progressBar.BackColor = $C.Accent
$progressPanel.Controls.Add($progressBar)

# ================================================================
#  HELPERS
# ================================================================
function Append-Out($text, $color) {
    $outputBox.SelectionStart = $outputBox.TextLength
    $outputBox.SelectionLength = 0
    $outputBox.SelectionColor = $color
    $outputBox.AppendText($text)
    $outputBox.ScrollToCaret()
}

function Set-Status($msg, $color) {
    $statusLbl.Text = $msg; $statusLbl.ForeColor = $color; $dot.ForeColor = $color
}

# ================================================================
#  RUN COMMAND
# ================================================================
$script:isBusy = $false

function Run-Command($cmdText, $cmdName, $techMode) {
    if ($script:isBusy) {
        [System.Windows.Forms.MessageBox]::Show("Please wait for the current command.", "Busy", "OK", "Warning")
        return
    }
    $script:isBusy = $true
    $outputBox.Clear()
    $ts = (Get-Date).ToString("HH:mm:ss")
    Append-Out "[$ts]  $cmdName`r`n" $C.Accent
    if ($techMode) { Append-Out "» CMD: $cmdText`r`n" $C.Dim }
    Append-Out "`r`n" $C.Dim
    Set-Status "Running: $cmdName" $C.Accent
    $progressBar.Width = 50

    Write-Log "START | $cmdName | CMD: $cmdText" "RUN"
    $startTime = Get-Date

    $job = Start-Job -ScriptBlock {
        param($c)
        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = "cmd.exe"; $psi.Arguments = "/c $c"
            $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
            $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
            $p = [System.Diagnostics.Process]::Start($psi)
            $o = $p.StandardOutput.ReadToEnd(); $e = $p.StandardError.ReadToEnd()
            $p.WaitForExit()
            return @{ Out=$o; Err=$e; Code=$p.ExitCode }
        } catch { return @{ Out=""; Err=$_.Exception.Message; Code=-1 } }
    } -ArgumentList $cmdText

    $wt = New-Object System.Windows.Forms.Timer
    $wt.Interval = 300
    $wt.Add_Tick({
        $progressBar.Width += 5
        if ($progressBar.Width -ge $progressPanel.Width) { $progressBar.Width = 10 }

        if ($job.State -notmatch "Running") {
            $wt.Stop()
            $res = Receive-Job $job -ErrorAction SilentlyContinue
            Remove-Job $job -Force -ErrorAction SilentlyContinue
            $elapsed = [int]((Get-Date) - $startTime).TotalSeconds
            $progressBar.Width = $progressPanel.Width

            if ($res.Out) { Append-Out $res.Out ([System.Drawing.ColorTranslator]::FromHtml("#b0b0d0")) }
            if ($res.Err) { Append-Out "`r`n[STDERR] $($res.Err)`r`n" $C.Orange }

            if ($res.Code -eq 0) {
                Append-Out "`r`n✓ Completed successfully (${elapsed}s)`r`n" $C.Green
                Set-Status "✓  Done: $cmdName" $C.Green
                Add-Report $cmdName $true $elapsed
            } else {
                Append-Out "`r`n⚠ Finished — code $($res.Code) (${elapsed}s)`r`n" $C.Orange
                Set-Status "⚠  Done: $cmdName" $C.Orange
                Add-Report $cmdName $false $elapsed "Code $($res.Code)"
            }
            $script:isBusy = $false
            Start-Sleep -Milliseconds 500
            $progressBar.Width = 0
        }
    })
    $wt.Start()
}

# ================================================================
#  BUILD UI DYNAMICALLY
# ================================================================
$navTabsList = @()

function Select-Section($secName) {
    foreach ($t in $navTabsList) {
        if ($t.Name -eq $secName) { $t.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#1a1a2e") }
        else { $t.BackColor = $C.NavBG }
    }
    $sec = $sections | Where-Object { $_.Name -eq $secName }
    $acColor = [System.Drawing.ColorTranslator]::FromHtml($sec.Color)
    $sectionTitle.Text = "  $($sec.Icon)  $($sec.Name)"
    $sectionTitle.ForeColor = $acColor
    $infoTitleLbl.Text = "ℹ  $($sec.Name)"
    $infoBody.Text = $sec.Info

    $cmdScroll.Controls.Clear()
    $y = 10
    foreach ($cmd in $sec.Commands) {
        $card = New-Object System.Windows.Forms.Panel
        $card.Size = New-Object System.Drawing.Size(280, 80)
        $card.Location = New-Object System.Drawing.Point(15, $y)
        $card.BackColor = [System.Drawing.ColorTranslator]::FromHtml("#11111c")
        $cmdScroll.Controls.Add($card)

        $runBtn = New-Object System.Windows.Forms.Button
        $runBtn.Text = "$($cmd.Icon)  $($cmd.Name)"
        $runBtn.Size = New-Object System.Drawing.Size(280, 32)
        $runBtn.FlatStyle = "Flat"
        $runBtn.FlatAppearance.BorderSize = 0
        $runBtn.BackColor = $acColor
        $runBtn.ForeColor = [System.Drawing.Color]::White
        $runBtn.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
        $runBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
        $card.Controls.Add($runBtn)

        $descLbl = New-Object System.Windows.Forms.Label
        $descLbl.Text = $cmd.Desc
        $descLbl.Font = New-Object System.Drawing.Font("Segoe UI", 7.5)
        $descLbl.ForeColor = $C.Dim
        $descLbl.Location = New-Object System.Drawing.Point(5, 38)
        $descLbl.Size = New-Object System.Drawing.Size(270, 35)
        $card.Controls.Add($descLbl)

        $infoText = "🛡️ Safe: $(if($cmd.Safe){'Yes'}else{'⚠ Caution'})   |   🔄 Restart: $(if($cmd.Restart){'Yes'}else{'No'})`r`n$($cmd.When)"
        $hoverAct = { $infoBody.Text = $infoText }.GetNewClosure()
        $runBtn.Add_MouseEnter($hoverAct); $card.Add_MouseEnter($hoverAct); $descLbl.Add_MouseEnter($hoverAct)

        $cmdToRun = $cmd.Cmd; $nameToRun = $cmd.Name
        $clickAct = { Run-Command $cmdToRun $nameToRun $techCheck.Checked }.GetNewClosure()
        $runBtn.Add_Click($clickAct)

        $y += 90
    }
}

$yNav = 0
foreach ($sec in $sections) {
    $tab = New-Object System.Windows.Forms.Panel
    $tab.Size = New-Object System.Drawing.Size(180, 44)
    $tab.Location = New-Object System.Drawing.Point(0, $yNav)
    $tab.Cursor = [System.Windows.Forms.Cursors]::Hand
    $tab.Name = $sec.Name

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "$($sec.Icon)   $($sec.Name)"
    $lbl.Font = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $lbl.ForeColor = $C.Text
    $lbl.Location = New-Object System.Drawing.Point(15, 12)
    $lbl.AutoSize = $true
    $tab.Controls.Add($lbl)

    $act = { Select-Section $sec.Name }.GetNewClosure()
    $tab.Add_Click($act); $lbl.Add_Click($act)

    $nav.Controls.Add($tab)
    $navTabsList += $tab
    $yNav += 45
}

Append-Out "  OA Guard Pro v4.0 is ready.`r`n" $C.Accent
Select-Section "Quick Repair"
[System.Windows.Forms.Application]::Run($form)