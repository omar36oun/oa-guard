# OA Guard - Windows Forms interface. Layout and colours follow the original v4.0 window:
# navigation | command cards | information and output.
#
# Event handlers read their data from the control that raised the event (the Tag property) instead of
# from local variables, because local variables of the function that built the control no longer exist
# when the event fires.

$script:UI = $null
$script:Hooks = @{ Confirm = $null; Notify = $null; AskAdminRestart = $null; Elevate = $null }

function Get-OAGuardColor { param([string]$Html) [System.Drawing.ColorTranslator]::FromHtml($Html) }

# ---- dialogs (each can be replaced by a hook so tests never block) ----------------------------

function Show-OAGuardNotify {
    param([string]$Title, [string]$Text)
    if ($script:Hooks.Notify) { & $script:Hooks.Notify $Title $Text; return }
    [void][System.Windows.Forms.MessageBox]::Show($Text, $Title, 'OK', 'Information')
}

function Show-OAGuardConfirm {
    param($Command)
    if ($script:Hooks.Confirm) { return [bool](& $script:Hooks.Confirm $Command) }
    $dlg = New-OAGuardConfirmForm -Command $Command
    $result = $dlg.ShowDialog()
    $dlg.Dispose()
    $result -eq [System.Windows.Forms.DialogResult]::OK
}

function New-OAGuardConfirmForm {
    param($Command)
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Confirm: ' + $Command.Name
    $dlg.Size = New-Object System.Drawing.Size(560, 400)
    $dlg.StartPosition = 'CenterParent'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.BackColor = Get-OAGuardColor '#0f0f1e'; $dlg.ForeColor = [System.Drawing.Color]::White
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

    $title = New-Object System.Windows.Forms.Label
    $title.Text = 'This will ' + $(if ($Command.Impact -eq 'Deletes') { 'delete files' } else { 'change your system' }) + '. Run it?'
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = Get-OAGuardColor $(if ($Command.Impact -eq 'Deletes') { '#ff4466' } else { '#ffaa00' })
    $title.Location = New-Object System.Drawing.Point(16, 14); $title.AutoSize = $true
    $dlg.Controls.Add($title)

    $body = New-Object System.Windows.Forms.TextBox
    $body.Multiline = $true; $body.ReadOnly = $true; $body.ScrollBars = 'Vertical'; $body.BorderStyle = 'None'
    $body.BackColor = Get-OAGuardColor '#07070f'; $body.ForeColor = Get-OAGuardColor '#d0d0e8'
    $body.Font = New-Object System.Drawing.Font('Consolas', 9.5)
    $body.Location = New-Object System.Drawing.Point(16, 46); $body.Size = New-Object System.Drawing.Size(520, 260)
    $body.Text = Get-OAGuardConfirmText -Command $Command
    $dlg.Controls.Add($body)

    $run = New-Object System.Windows.Forms.Button
    $run.Text = 'Run'; $run.DialogResult = 'OK'
    $run.Size = New-Object System.Drawing.Size(110, 32); $run.Location = New-Object System.Drawing.Point(300, 318)
    $run.FlatStyle = 'Flat'; $run.BackColor = Get-OAGuardColor '#1a1a30'; $run.ForeColor = [System.Drawing.Color]::White
    $dlg.Controls.Add($run)

    $cancel = New-Object System.Windows.Forms.Button
    $cancel.Text = 'Cancel'; $cancel.DialogResult = 'Cancel'
    $cancel.Size = New-Object System.Drawing.Size(110, 32); $cancel.Location = New-Object System.Drawing.Point(426, 318)
    $cancel.FlatStyle = 'Flat'; $cancel.BackColor = Get-OAGuardColor '#00d4ff'; $cancel.ForeColor = [System.Drawing.Color]::Black
    $dlg.Controls.Add($cancel)

    # Enter and Escape both mean Cancel: running something needs a deliberate click on Run.
    $dlg.AcceptButton = $cancel; $dlg.CancelButton = $cancel
    $dlg.ActiveControl = $cancel
    $dlg
}

function Request-OAGuardAdminRestart {
    param($Command)
    if ($script:Hooks.AskAdminRestart) { return [bool](& $script:Hooks.AskAdminRestart $Command) }
    $text = '"' + $Command.Name + '" needs administrator rights.' + "`r`n`r`n" + $Command.AdminReason +
        "`r`n`r`nRestart OA Guard as administrator now? Windows will ask you to approve this."
    ([System.Windows.Forms.MessageBox]::Show($text, 'Administrator rights needed', 'YesNo', 'Question')) -eq [System.Windows.Forms.DialogResult]::Yes
}

function Restart-OAGuardAsAdmin {
    param([string]$ScriptPath)
    if ($script:Hooks.Elevate) { & $script:Hooks.Elevate $ScriptPath; return }
    try {
        $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        Start-Process -FilePath $ps -Verb RunAs -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'RemoteSigned', '-WindowStyle', 'Hidden', '-File', ('"' + $ScriptPath + '"')) -ErrorAction Stop
        $script:UI.Form.Close()
    } catch {
        Write-OAGuardLog ('Elevation was not completed: ' + $_.Exception.Message) 'WARN'
        Show-OAGuardNotify 'Not restarted' 'OA Guard was not restarted as administrator (the request was cancelled or failed).'
    }
}

# ---- output helpers ------------------------------------------------------------------------------

function Add-OAGuardOutput {
    param([string]$Text, $Color)
    $box = $script:UI.Output
    $box.SelectionStart = $box.TextLength; $box.SelectionLength = 0
    $box.SelectionColor = $Color
    $box.AppendText($Text)
    $box.ScrollToCaret()
}

function Set-OAGuardStatus {
    param([string]$Text, $Color)
    $script:UI.StatusLabel.Text = $Text
    $script:UI.StatusLabel.ForeColor = $Color
    $script:UI.Dot.ForeColor = $Color
}

function Get-OAGuardTagText {
    param($Command)
    $t = switch ($Command.Impact) { 'ReadOnly' { 'Read-only' } 'Creates' { 'Creates a file' } 'Changes' { 'Changes system' } 'Deletes' { 'Deletes files' } }
    if (Test-OAGuardNeedsConfirm $Command) { $t += '  |  asks first' }
    if ($Command.Admin) { $t += '  |  needs admin' }
    $t
}

function Get-OAGuardTagColor {
    param($Command)
    switch ($Command.Impact) {
        'ReadOnly' { $script:UI.Colors.Green }
        'Creates' { $script:UI.Colors.Accent }
        'Changes' { $script:UI.Colors.Orange }
        'Deletes' { $script:UI.Colors.Red }
    }
}

function Show-OAGuardCommandInfo {
    param($Command)
    $lines = @(
        ('Effect: ' + (Get-OAGuardImpactText $Command) + '   |   Administrator: ' + $(if ($Command.Admin) { 'yes' } else { 'no' }) + '   |   Restart: ' + $(if ($Command.Restart) { 'yes' } else { 'no' })),
        $Command.When
    )
    if ($Command.Undo) { $lines += ('Undo: ' + $Command.Undo) }
    $script:UI.InfoBody.Text = $lines -join "`r`n"
}

# ---- running a command from the window -----------------------------------------------------------

# Returns what happened: busy | needs-admin | declined | started | start-failed. (The tests use this.)
function Invoke-OAGuardUiCommand {
    param($Command)
    if ($script:UI.Run) {
        Show-OAGuardNotify 'Busy' 'Please wait for the current command to finish, or press Stop.'
        return 'busy'
    }
    if ($Command.Admin -and -not (Test-OAGuardAdmin)) {
        Write-OAGuardLog ('BLOCKED | {0} needs administrator rights' -f $Command.Id) 'INFO'
        if (Request-OAGuardAdminRestart -Command $Command) { Restart-OAGuardAsAdmin -ScriptPath $script:UI.ScriptPath }
        return 'needs-admin'
    }
    if (Test-OAGuardNeedsConfirm $Command) {
        if (-not (Show-OAGuardConfirm -Command $Command)) {
            Write-OAGuardLog ('DECLINED | {0} was cancelled at the confirmation' -f $Command.Id) 'INFO'
            Set-OAGuardStatus ('Cancelled: ' + $Command.Name) $script:UI.Colors.Dim
            return 'declined'
        }
        Write-OAGuardLog ('CONFIRMED | {0}' -f $Command.Id) 'INFO'
    }

    $script:UI.Output.Clear()
    Add-OAGuardOutput (('[{0}]  {1}' -f (Get-Date -Format 'HH:mm:ss'), $Command.Name) + "`r`n`r`n") $script:UI.Colors.Accent
    Set-OAGuardStatus ('Running: ' + $Command.Name) $script:UI.Colors.Accent
    try {
        $script:UI.Run = Start-OAGuardRun -Command $Command
    } catch {
        Add-OAGuardOutput ('Could not start: ' + $_.Exception.Message + "`r`n") $script:UI.Colors.Red
        Set-OAGuardStatus ('Could not start: ' + $Command.Name) $script:UI.Colors.Red
        return 'start-failed'
    }
    $script:UI.StopButton.Visible = $true
    $script:UI.ProgressBar.Width = 50
    $script:UI.Timer.Start()
    'started'
}

# Called by the timer every 300 ms; the tests call it directly.
function Update-OAGuardUi {
    $run = $script:UI.Run
    if ($null -eq $run) { return }
    $c = $script:UI.Colors
    try {
        $items = Step-OAGuardRun -Run $run
        foreach ($it in $items) {
            switch ($it.Kind) {
                'step' { Add-OAGuardOutput ("`r`n" + $it.Text + "`r`n") $c.Accent }
                'tech' { if ($script:UI.TechCheck.Checked) { Add-OAGuardOutput ('  ' + $it.Text + "`r`n") $c.Dim } }
                'out' { Add-OAGuardOutput ($it.Text + "`r`n") $c.Text }
                'err' { Add-OAGuardOutput ($it.Text + "`r`n") $c.Orange }
                'info' { Add-OAGuardOutput ('  ' + $it.Text + "`r`n") $c.Dim }
            }
        }
    } catch {
        Write-OAGuardLog ('ERROR | UI update failed: ' + $_.Exception.Message) 'ERROR'
        Add-OAGuardOutput ("`r`nInternal error: " + $_.Exception.Message + "`r`n") $c.Red
        Stop-OAGuardRun -Run $run
    }
    $bar = $script:UI.ProgressBar
    $bar.Width += 5
    if ($bar.Width -ge $script:UI.ProgressPanel.Width) { $bar.Width = 10 }

    if ($run.Done) {
        $script:UI.Timer.Stop()
        $script:UI.Run = $null
        $script:UI.StopButton.Visible = $false
        $bar.Width = 0
        if ($run.Stopped) {
            Add-OAGuardOutput ("`r`nStopped.`r`n") $c.Orange
            Set-OAGuardStatus ('Stopped: ' + $run.Command.Name) $c.Orange
        } elseif ($run.Success) {
            Add-OAGuardOutput ("`r`nCompleted successfully ({0}s)`r`n" -f $run.Seconds) $c.Green
            if ($run.Command.Restart) { Add-OAGuardOutput ("A restart is needed for the change to take effect.`r`n") $c.Orange }
            Set-OAGuardStatus ('Done: ' + $run.Command.Name) $c.Green
        } else {
            Add-OAGuardOutput ("`r`nFinished with problems ({0}s): {1}`r`n" -f $run.Seconds, $run.Detail) $c.Orange
            Set-OAGuardStatus ('Finished with problems: ' + $run.Command.Name) $c.Orange
        }
    }
}

function Stop-OAGuardUiRun {
    if ($script:UI.Run) { Stop-OAGuardRun -Run $script:UI.Run; Update-OAGuardUi }
}

function Show-OAGuardReport {
    $text = Format-OAGuardReport
    $script:UI.Output.Clear()
    Add-OAGuardOutput ($text + "`r`n") $script:UI.Colors.Text
    try {
        $path = Save-OAGuardReport
        Add-OAGuardOutput ("`r`nSaved to: $path`r`n") $script:UI.Colors.Accent
        Set-OAGuardStatus 'Session report saved' $script:UI.Colors.Green
    } catch {
        Add-OAGuardOutput ("`r`nThe report could not be saved: " + $_.Exception.Message + "`r`n") $script:UI.Colors.Red
        Set-OAGuardStatus 'The report could not be saved' $script:UI.Colors.Red
    }
}

# ---- building the window --------------------------------------------------------------------------

function Select-OAGuardSection {
    param([string]$Name)
    $ui = $script:UI
    foreach ($tab in $ui.NavTabs) {
        $tab.BackColor = if ($tab.Name -eq $Name) { Get-OAGuardColor '#1a1a2e' } else { $ui.Colors.NavBG }
    }
    $sec = $ui.Catalog | Where-Object { $_.Name -eq $Name } | Select-Object -First 1
    $accent = Get-OAGuardColor $sec.Color
    $ui.SectionTitle.Text = '  ' + $sec.Name
    $ui.SectionTitle.ForeColor = $accent
    $ui.InfoTitle.Text = $sec.Name
    $ui.InfoBody.Text = $sec.Info

    $ui.CmdScroll.SuspendLayout()
    $ui.CmdScroll.Controls.Clear()
    $y = 10
    foreach ($cmd in $sec.Commands) {
        $card = New-Object System.Windows.Forms.Panel
        $card.Size = New-Object System.Drawing.Size(262, 104)
        $card.Location = New-Object System.Drawing.Point(12, $y)
        $card.BackColor = Get-OAGuardColor '#11111c'
        $card.Tag = $cmd
        $ui.CmdScroll.Controls.Add($card)

        $btn = New-Object System.Windows.Forms.Button
        $btn.Text = $cmd.Name
        $btn.Size = New-Object System.Drawing.Size(262, 32)
        $btn.UseMnemonic = $false
        $btn.FlatStyle = 'Flat'; $btn.FlatAppearance.BorderSize = 0
        $btn.BackColor = $accent; $btn.ForeColor = [System.Drawing.Color]::Black
        $btn.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $btn.Cursor = [System.Windows.Forms.Cursors]::Hand
        $btn.Name = 'run-' + $cmd.Id
        $btn.Tag = $cmd
        $card.Controls.Add($btn)

        $tag = New-Object System.Windows.Forms.Label
        $tag.Text = Get-OAGuardTagText $cmd
        $tag.Font = New-Object System.Drawing.Font('Segoe UI', 7.5, [System.Drawing.FontStyle]::Bold)
        $tag.ForeColor = Get-OAGuardTagColor $cmd
        $tag.Location = New-Object System.Drawing.Point(5, 36); $tag.Size = New-Object System.Drawing.Size(252, 16); $tag.UseMnemonic = $false
        $tag.Tag = $cmd
        $card.Controls.Add($tag)

        $desc = New-Object System.Windows.Forms.Label
        $desc.Text = $cmd.Desc
        $desc.Font = New-Object System.Drawing.Font('Segoe UI', 7.5)
        $desc.ForeColor = $ui.Colors.Dim
        $desc.Location = New-Object System.Drawing.Point(5, 54); $desc.Size = New-Object System.Drawing.Size(252, 48); $desc.UseMnemonic = $false
        $desc.Tag = $cmd
        $card.Controls.Add($desc)

        foreach ($ctl in $card, $btn, $tag, $desc) { $ctl.Add_MouseEnter({ param($s, $e) Show-OAGuardCommandInfo $s.Tag }) }
        $btn.Add_Click({ param($s, $e) [void](Invoke-OAGuardUiCommand $s.Tag) })
        $y += 112
    }
    $ui.CmdScroll.ResumeLayout()
}

function New-OAGuardForm {
    param([string]$ScriptPath = '', $Catalog = (Get-OAGuardCatalog), [string]$Version = '4.1')

    $C = @{
        BG = Get-OAGuardColor '#0c0c18'; NavBG = Get-OAGuardColor '#0a0a15'; PanelBG = Get-OAGuardColor '#0f0f1e'
        OutBG = Get-OAGuardColor '#07070f'; Border = Get-OAGuardColor '#1e1e38'; Text = [System.Drawing.Color]::White
        Dim = Get-OAGuardColor '#8080b8'; Accent = Get-OAGuardColor '#00d4ff'; Green = Get-OAGuardColor '#00ff9c'
        Red = Get-OAGuardColor '#ff4466'; Orange = Get-OAGuardColor '#ffaa00'
    }
    $isAdmin = Test-OAGuardAdmin

    $form = New-Object System.Windows.Forms.Form
    $form.Text = "OA Guard $Version"
    $form.Size = New-Object System.Drawing.Size(1200, 750)
    $form.MinimumSize = New-Object System.Drawing.Size(960, 620)
    $form.StartPosition = 'CenterScreen'
    $form.BackColor = $C.BG; $form.ForeColor = $C.Text
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    # header
    $header = New-Object System.Windows.Forms.Panel
    $header.Dock = 'Top'; $header.Height = 58; $header.BackColor = $C.OutBG
    $form.Controls.Add($header)
    $hdrLine = New-Object System.Windows.Forms.Panel
    $hdrLine.Dock = 'Bottom'; $hdrLine.Height = 1; $hdrLine.BackColor = $C.Border
    $header.Controls.Add($hdrLine)
    $logo = New-Object System.Windows.Forms.Label
    $logo.Text = 'OA Guard'; $logo.Font = New-Object System.Drawing.Font('Segoe UI', 17, [System.Drawing.FontStyle]::Bold)
    $logo.ForeColor = $C.Accent; $logo.Location = New-Object System.Drawing.Point(16, 10); $logo.AutoSize = $true
    $header.Controls.Add($logo)

    $adminLbl = New-Object System.Windows.Forms.Label
    $adminLbl.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
    $adminLbl.AutoSize = $true; $adminLbl.Location = New-Object System.Drawing.Point(150, 20)
    if ($isAdmin) { $adminLbl.Text = ' ADMINISTRATOR '; $adminLbl.ForeColor = $C.Green; $adminLbl.BackColor = Get-OAGuardColor '#001a0a' }
    else { $adminLbl.Text = ' STANDARD USER '; $adminLbl.ForeColor = $C.Orange; $adminLbl.BackColor = Get-OAGuardColor '#1a1200' }
    $header.Controls.Add($adminLbl)

    $elevBtn = New-Object System.Windows.Forms.Button
    $elevBtn.Text = 'Restart as administrator'
    $elevBtn.Size = New-Object System.Drawing.Size(170, 28); $elevBtn.Location = New-Object System.Drawing.Point(275, 15)
    $elevBtn.FlatStyle = 'Flat'; $elevBtn.FlatAppearance.BorderColor = $C.Border
    $elevBtn.BackColor = Get-OAGuardColor '#1a1a30'; $elevBtn.ForeColor = $C.Text
    $elevBtn.Visible = -not $isAdmin
    $header.Controls.Add($elevBtn)

    $techLabel = New-Object System.Windows.Forms.Label
    $techLabel.Text = 'Technician mode (show raw commands)'; $techLabel.ForeColor = $C.Dim
    $techLabel.Font = New-Object System.Drawing.Font('Segoe UI', 9); $techLabel.AutoSize = $true
    $techLabel.Location = New-Object System.Drawing.Point(740, 20); $techLabel.Anchor = 'Top, Right'
    $header.Controls.Add($techLabel)
    $techCheck = New-Object System.Windows.Forms.CheckBox
    $techCheck.AutoSize = $true; $techCheck.Location = New-Object System.Drawing.Point(720, 20); $techCheck.Anchor = 'Top, Right'
    $header.Controls.Add($techCheck)

    $reportBtn = New-Object System.Windows.Forms.Button
    $reportBtn.Text = 'Report'; $reportBtn.Size = New-Object System.Drawing.Size(95, 28)
    $reportBtn.Location = New-Object System.Drawing.Point(1050, 15); $reportBtn.Anchor = 'Top, Right'
    $reportBtn.FlatStyle = 'Flat'; $reportBtn.FlatAppearance.BorderColor = $C.Border
    $reportBtn.BackColor = Get-OAGuardColor '#1a1a30'; $reportBtn.ForeColor = $C.Text
    $header.Controls.Add($reportBtn)

    # status bar
    $statusBar = New-Object System.Windows.Forms.Panel
    $statusBar.Dock = 'Bottom'; $statusBar.Height = 34; $statusBar.BackColor = Get-OAGuardColor '#06060e'
    $form.Controls.Add($statusBar)
    $dot = New-Object System.Windows.Forms.Label
    $dot.Text = [string][char]0x25CF; $dot.Font = New-Object System.Drawing.Font('Segoe UI', 12)
    $dot.ForeColor = $C.Green; $dot.AutoSize = $true; $dot.Location = New-Object System.Drawing.Point(10, 4)
    $statusBar.Controls.Add($dot)
    $statusLbl = New-Object System.Windows.Forms.Label
    $statusLbl.Text = 'Ready. Select a section, then click a command.'
    $statusLbl.ForeColor = $C.Green; $statusLbl.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
    $statusLbl.Location = New-Object System.Drawing.Point(28, 10); $statusLbl.AutoSize = $true
    $statusBar.Controls.Add($statusLbl)
    $stopBtn = New-Object System.Windows.Forms.Button
    $stopBtn.Text = 'Stop'; $stopBtn.Size = New-Object System.Drawing.Size(90, 26)
    $stopBtn.Location = New-Object System.Drawing.Point(1080, 4); $stopBtn.Anchor = 'Top, Right'
    $stopBtn.FlatStyle = 'Flat'; $stopBtn.BackColor = $C.Red; $stopBtn.ForeColor = [System.Drawing.Color]::White
    $stopBtn.Visible = $false
    $statusBar.Controls.Add($stopBtn)

    # layout
    $main = New-Object System.Windows.Forms.Panel
    $main.Dock = 'Fill'
    $form.Controls.Add($main); $form.Controls.SetChildIndex($main, 0)
    # WinForms lays out docked controls starting from the one added last, so the Fill column is added
    # first, then the command column, then the navigation, which ends up leftmost.
    $col3 = New-Object System.Windows.Forms.Panel
    $col3.Dock = 'Fill'; $col3.BackColor = $C.OutBG
    $main.Controls.Add($col3)
    $col2 = New-Object System.Windows.Forms.Panel
    $col2.Width = 310; $col2.Dock = 'Left'; $col2.BackColor = $C.PanelBG
    $main.Controls.Add($col2)
    $nav = New-Object System.Windows.Forms.Panel
    $nav.Width = 180; $nav.Dock = 'Left'; $nav.BackColor = $C.NavBG
    $main.Controls.Add($nav)
    $col2Hdr = New-Object System.Windows.Forms.Panel
    $col2Hdr.Height = 50; $col2Hdr.Dock = 'Top'; $col2Hdr.BackColor = $C.NavBG
    $col2.Controls.Add($col2Hdr)
    $sectionTitle = New-Object System.Windows.Forms.Label
    $sectionTitle.Text = '  Select a section'
    $sectionTitle.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
    $sectionTitle.ForeColor = $C.Dim; $sectionTitle.Dock = 'Fill'; $sectionTitle.TextAlign = 'MiddleLeft'; $sectionTitle.UseMnemonic = $false
    $col2Hdr.Controls.Add($sectionTitle)
    $cmdScroll = New-Object System.Windows.Forms.Panel
    $cmdScroll.Dock = 'Fill'; $cmdScroll.AutoScroll = $true
    $col2.Controls.Add($cmdScroll); $col2.Controls.SetChildIndex($cmdScroll, 0)

    $infoPanel = New-Object System.Windows.Forms.Panel
    $infoPanel.Height = 110; $infoPanel.Dock = 'Top'; $infoPanel.BackColor = Get-OAGuardColor '#0a0a18'
    $infoPanel.Padding = New-Object System.Windows.Forms.Padding(14)
    $col3.Controls.Add($infoPanel)
    $infoTitle = New-Object System.Windows.Forms.Label
    $infoTitle.Text = 'Command information'; $infoTitle.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $infoTitle.ForeColor = $C.Accent; $infoTitle.Dock = 'Top'; $infoTitle.Height = 22; $infoTitle.UseMnemonic = $false
    $infoPanel.Controls.Add($infoTitle)
    $infoBody = New-Object System.Windows.Forms.Label
    $infoBody.Text = 'Point at a command to see details.'; $infoBody.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
    $infoBody.ForeColor = $C.Dim; $infoBody.Dock = 'Fill'; $infoBody.UseMnemonic = $false
    $infoPanel.Controls.Add($infoBody); $infoPanel.Controls.SetChildIndex($infoBody, 0)

    $outputBox = New-Object System.Windows.Forms.RichTextBox
    $outputBox.Dock = 'Fill'; $outputBox.BackColor = $C.OutBG; $outputBox.ForeColor = Get-OAGuardColor '#b0b0d0'
    $outputBox.Font = New-Object System.Drawing.Font('Consolas', 9.5)
    $outputBox.BorderStyle = 'None'; $outputBox.ReadOnly = $true
    $col3.Controls.Add($outputBox); $col3.Controls.SetChildIndex($outputBox, 0)
    $progressPanel = New-Object System.Windows.Forms.Panel
    $progressPanel.Height = 4; $progressPanel.Dock = 'Bottom'; $progressPanel.BackColor = $C.Border
    $col3.Controls.Add($progressPanel)
    $progressBar = New-Object System.Windows.Forms.Panel
    $progressBar.Height = 4; $progressBar.Width = 0; $progressBar.BackColor = $C.Accent
    $progressPanel.Controls.Add($progressBar)

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 300

    $script:UI = @{
        Form = $form; Colors = $C; Catalog = $Catalog; ScriptPath = $ScriptPath
        SectionTitle = $sectionTitle; InfoTitle = $infoTitle; InfoBody = $infoBody; CmdScroll = $cmdScroll
        Output = $outputBox; StatusLabel = $statusLbl; Dot = $dot; ProgressPanel = $progressPanel; ProgressBar = $progressBar
        TechCheck = $techCheck; StopButton = $stopBtn; ReportButton = $reportBtn; ElevateButton = $elevBtn; AdminLabel = $adminLbl
        Timer = $timer; Run = $null; NavTabs = @()
    }

    $timer.Add_Tick({ Update-OAGuardUi })
    $stopBtn.Add_Click({ Stop-OAGuardUiRun })
    $reportBtn.Add_Click({ Show-OAGuardReport })
    $elevBtn.Add_Click({ Restart-OAGuardAsAdmin -ScriptPath $script:UI.ScriptPath })
    $form.Add_FormClosing({
        if ($script:UI.Run) { Stop-OAGuardRun -Run $script:UI.Run }
        $script:UI.Timer.Stop()
    })

    $yNav = 0
    foreach ($sec in $Catalog) {
        $tab = New-Object System.Windows.Forms.Label
        $tab.Name = $sec.Name; $tab.Tag = $sec.Name
        $tab.Text = '   ' + $sec.Name
        $tab.Size = New-Object System.Drawing.Size(180, 44); $tab.Location = New-Object System.Drawing.Point(0, $yNav)
        $tab.UseMnemonic = $false; $tab.TextAlign = 'MiddleLeft'; $tab.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $tab.ForeColor = $C.Text; $tab.Cursor = [System.Windows.Forms.Cursors]::Hand
        $tab.Add_Click({ param($s, $e) Select-OAGuardSection $s.Tag })
        $nav.Controls.Add($tab)
        $script:UI.NavTabs += $tab
        $yNav += 45
    }

    Add-OAGuardOutput ("  OA Guard $Version is ready.`r`n  Commands that change your system or delete files ask for confirmation first.`r`n") $C.Accent
    Select-OAGuardSection $Catalog[0].Name
    $form
}
