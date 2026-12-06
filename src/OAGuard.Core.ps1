# OA Guard - core logic: running commands, logging, confirmation text and the session report.
# Nothing here draws a window, so it can be tested without one.
#
# Commands are run as separate processes with their output read asynchronously, so the window stays
# responsive and a command that prints a lot to one stream cannot block on the other.

$script:OAGuard = @{
    LogDir  = $null
    LogPath = $null
    Report  = (New-Object 'System.Collections.Generic.List[object]')
    # Hooks let the tests replace anything that would touch the real system or show a dialog.
    Hooks   = @{ IsAdmin = $null; StartProcess = $null }
}

function Initialize-OAGuard {
    param([string]$DataDir = (Join-Path $env:LOCALAPPDATA 'OAGuard'))
    $script:OAGuard.Report.Clear()
    $script:OAGuard.LogDir = Join-Path $DataDir 'logs'
    $script:OAGuard.LogPath = Join-Path $script:OAGuard.LogDir ('oaguard-{0}.log' -f (Get-Date -Format 'yyyyMMdd'))
    $script:OAGuard.ReportDir = Join-Path $DataDir 'reports'
    foreach ($d in $script:OAGuard.LogDir, $script:OAGuard.ReportDir) {
        try { if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null } } catch { }
    }
}

function Write-OAGuardLog {
    param([string]$Message, [string]$Level = 'INFO')
    # Logging must never break the program.
    try {
        if ($script:OAGuard.LogPath) {
            Add-Content -LiteralPath $script:OAGuard.LogPath -Value ('[{0}][{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message) -Encoding UTF8 -ErrorAction Stop
        }
    } catch { }
}

function Test-OAGuardAdmin {
    if ($script:OAGuard.Hooks.IsAdmin) { return [bool](& $script:OAGuard.Hooks.IsAdmin) }
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-OAGuardNeedsConfirm {
    param($Command)
    $Command.Impact -in 'Changes', 'Deletes'
}

function Get-OAGuardImpactText {
    param($Command)
    switch ($Command.Impact) {
        'ReadOnly' { 'Read-only' }
        'Creates' { 'Creates a report file' }
        'Changes' { 'Changes system settings or software' }
        'Deletes' { 'Deletes files' }
    }
}

function Get-OAGuardConfirmText {
    param($Command)
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add($Command.Desc)
    $lines.Add('')
    $lines.Add('Effect:      ' + (Get-OAGuardImpactText $Command))
    $lines.Add('Steps:')
    foreach ($s in @($Command.Steps)) { $lines.Add('  - ' + $s.Label) }
    if ($Command.Admin) { $lines.Add('Needs admin: yes. ' + $Command.AdminReason) }
    if ($Command.Restart) { $lines.Add('Restart:     needed afterwards') }
    if ($Command.Internet) { $lines.Add('Internet:    used') }
    if ($Command.Long) { $lines.Add('Duration:    can take several minutes') }
    if ($Command.Undo) { $lines.Add('Undo:        ' + $Command.Undo) }
    $lines -join "`r`n"
}

# ---- processes ---------------------------------------------------------------------------------

# Wraps a started process as an object with Poll() (new output lines, done flag, exit code) and Kill().
function New-OAGuardProcess {
    param($Step)

    if ($Step.Kind -eq 'Launch') {
        Start-Process -FilePath $Step.Text -ErrorAction Stop
        $done = [pscustomobject]@{ Opened = $false }
        $done | Add-Member -MemberType ScriptMethod -Name Poll -Value {
            if (-not $this.Opened) {
                $this.Opened = $true
                return [pscustomobject]@{ Out = @('Opened.'); Err = @(); Done = $true; ExitCode = 0 }
            }
            [pscustomobject]@{ Out = @(); Err = @(); Done = $true; ExitCode = 0 }
        }
        $done | Add-Member -MemberType ScriptMethod -Name Kill -Value { }
        return $done
    }

    $oem = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    if ($Step.Kind -eq 'Cmd') {
        $psi.FileName = Join-Path $env:SystemRoot 'System32\cmd.exe'
        $psi.Arguments = '/d /s /c "' + $Step.Text + '"'
    } else {
        $psi.FileName = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Step.Text))
        $psi.Arguments = '-NoProfile -NonInteractive -EncodedCommand ' + $encoded
    }
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.RedirectStandardInput = $true
    $psi.StandardOutputEncoding = $oem
    $psi.StandardErrorEncoding = $oem

    $p = [System.Diagnostics.Process]::Start($psi)
    $p.StandardInput.Close()   # nothing may wait for keyboard input that can never arrive

    $obj = [pscustomobject]@{
        Proc = $p; ProcId = $p.Id
        OutTask = $p.StandardOutput.ReadLineAsync(); ErrTask = $p.StandardError.ReadLineAsync()
        OutDone = $false; ErrDone = $false; ExitCode = $null
    }
    $obj | Add-Member -MemberType ScriptMethod -Name Poll -Value {
        $out = New-Object 'System.Collections.Generic.List[string]'
        $err = New-Object 'System.Collections.Generic.List[string]'
        $guard = 0
        while (-not $this.OutDone -and $this.OutTask.IsCompleted -and $guard++ -lt 500) {
            $line = $null
            try { $line = $this.OutTask.Result } catch { $line = $null }
            if ($null -eq $line) { $this.OutDone = $true } else { $out.Add($line); $this.OutTask = $this.Proc.StandardOutput.ReadLineAsync() }
        }
        $guard = 0
        while (-not $this.ErrDone -and $this.ErrTask.IsCompleted -and $guard++ -lt 500) {
            $line = $null
            try { $line = $this.ErrTask.Result } catch { $line = $null }
            if ($null -eq $line) { $this.ErrDone = $true } else { $err.Add($line); $this.ErrTask = $this.Proc.StandardError.ReadLineAsync() }
        }
        $done = $this.OutDone -and $this.ErrDone
        if ($done -and $null -eq $this.ExitCode) { $this.Proc.WaitForExit(); $this.ExitCode = $this.Proc.ExitCode }
        [pscustomobject]@{ Out = $out.ToArray(); Err = $err.ToArray(); Done = $done; ExitCode = $this.ExitCode }
    }
    $obj | Add-Member -MemberType ScriptMethod -Name Kill -Value {
        try { & (Join-Path $env:SystemRoot 'System32\taskkill.exe') /PID $this.ProcId /T /F 2>&1 | Out-Null } catch { }
    }
    $obj
}

function Start-OAGuardStepProcess {
    param($Step)
    if ($script:OAGuard.Hooks.StartProcess) { return (& $script:OAGuard.Hooks.StartProcess $Step) }
    New-OAGuardProcess -Step $Step
}

# ---- runs --------------------------------------------------------------------------------------
# A run executes the steps of one command in order. A step that fails does not stop the next one, so the
# user sees every result; the run counts as successful only if every step returned exit code 0.

function Start-OAGuardRun {
    param($Command)
    Write-OAGuardLog ('START | {0} | {1}' -f $Command.Id, (($Command.Steps | ForEach-Object { $_.Text }) -join ' ; ')) 'RUN'
    [pscustomobject]@{
        Command = $Command; Index = -1; Current = $null; Started = Get-Date
        Codes = (New-Object 'System.Collections.Generic.List[object]')
        Done = $false; Success = $false; Stopped = $false; Seconds = 0; Detail = ''
    }
}

function New-OAGuardItem { param([string]$Kind, [string]$Text) @{ Kind = $Kind; Text = $Text } }

function Complete-OAGuardRun {
    param($Run, [string]$Detail = '')
    $Run.Done = $true
    $Run.Seconds = [int]((Get-Date) - $Run.Started).TotalSeconds
    $bad = @($Run.Codes | Where-Object { $_ -ne 0 })
    $Run.Success = (-not $Run.Stopped) -and $Run.Codes.Count -gt 0 -and $bad.Count -eq 0
    if (-not $Detail) {
        if ($Run.Stopped) { $Detail = 'Stopped by the user' }
        elseif ($bad.Count -gt 0) { $Detail = 'Exit code ' + (($bad | Select-Object -Unique) -join ', ') }
    }
    $Run.Detail = $Detail
    Add-OAGuardReportEntry -Name $Run.Command.Name -Success $Run.Success -Seconds $Run.Seconds -Detail $Detail
    Write-OAGuardLog ('END   | {0} | success={1} | {2}s | {3}' -f $Run.Command.Id, $Run.Success, $Run.Seconds, $Detail) $(if ($Run.Success) { 'OK' } else { 'WARN' })
}

# Advances the run and returns the new output as a list of @{Kind; Text}. Kind is one of:
# step (heading), tech (the raw command, shown in technician mode), out, err.
function Step-OAGuardRun {
    param($Run)
    $items = New-Object 'System.Collections.Generic.List[object]'
    if ($Run.Done) { return , $items }

    if ($null -eq $Run.Current) {
        $Run.Index++
        $steps = @($Run.Command.Steps)
        if ($Run.Index -ge $steps.Count) { Complete-OAGuardRun -Run $Run; return , $items }
        $step = $steps[$Run.Index]
        $items.Add((New-OAGuardItem 'step' ('[{0}/{1}] {2}' -f ($Run.Index + 1), $steps.Count, $step.Label)))
        $items.Add((New-OAGuardItem 'tech' ('{0}: {1}' -f $step.Kind, $step.Text)))
        try {
            $Run.Current = Start-OAGuardStepProcess -Step $step
        } catch {
            $msg = $_.Exception.Message
            $items.Add((New-OAGuardItem 'err' ('Could not start this step: ' + $msg)))
            Write-OAGuardLog ('ERROR | {0} | could not start step {1}: {2}' -f $Run.Command.Id, ($Run.Index + 1), $msg) 'ERROR'
            $Run.Codes.Add(-1)
            $Run.Current = $null
        }
        return , $items
    }

    $r = $null
    try { $r = $Run.Current.Poll() } catch {
        $items.Add((New-OAGuardItem 'err' ('Lost contact with the running step: ' + $_.Exception.Message)))
        Write-OAGuardLog ('ERROR | {0} | poll failed: {1}' -f $Run.Command.Id, $_.Exception.Message) 'ERROR'
        $Run.Codes.Add(-1); $Run.Current = $null
        return , $items
    }
    foreach ($l in @($r.Out)) { $items.Add((New-OAGuardItem 'out' $l)) }
    foreach ($l in @($r.Err)) { $items.Add((New-OAGuardItem 'err' $l)) }
    if ($r.Done) {
        $code = if ($null -eq $r.ExitCode) { -1 } else { [int]$r.ExitCode }
        $Run.Codes.Add($code)
        $Run.Current = $null
        $items.Add((New-OAGuardItem 'info' ('Exit code {0}' -f $code)))
    }
    , $items
}

function Stop-OAGuardRun {
    param($Run)
    if ($Run.Done) { return }
    if ($Run.Current) { try { $Run.Current.Kill() } catch { } }
    $Run.Current = $null
    $Run.Stopped = $true
    Complete-OAGuardRun -Run $Run
}

# ---- session report ----------------------------------------------------------------------------

function Add-OAGuardReportEntry {
    param([string]$Name, [bool]$Success, [int]$Seconds, [string]$Detail = '')
    $script:OAGuard.Report.Add(@{ Name = $Name; Success = $Success; Seconds = $Seconds; Detail = $Detail; Time = (Get-Date -Format 'HH:mm:ss') })
}

function Format-OAGuardReport {
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add('OA Guard session report')
    $lines.Add('Created: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
    $lines.Add('Computer: ' + $env:COMPUTERNAME)
    $lines.Add('')
    if ($script:OAGuard.Report.Count -eq 0) { $lines.Add('No commands have been run in this session.') }
    foreach ($e in $script:OAGuard.Report) {
        $state = if ($e.Success) { 'OK    ' } else { 'FAILED' }
        $lines.Add(('{0}  {1}  {2}  ({3}s){4}' -f $e.Time, $state, $e.Name, $e.Seconds, $(if ($e.Detail) { ' - ' + $e.Detail } else { '' })))
    }
    $lines -join "`r`n"
}

function Save-OAGuardReport {
    $dir = $script:OAGuard.ReportDir
    if (-not $dir) { throw 'OA Guard has not been initialized.' }
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $path = Join-Path $dir ('report-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Set-Content -LiteralPath $path -Value (Format-OAGuardReport) -Encoding UTF8 -ErrorAction Stop
    $path
}
