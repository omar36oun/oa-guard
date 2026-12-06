# OA Guard tests. Run from the repository root:
#   powershell -STA -NoProfile -ExecutionPolicy RemoteSigned -File tests\Invoke-Tests.ps1
#
# Safety: nothing in this file runs a real maintenance command. The tests start only harmless processes
# of their own (echo, exit, a short PowerShell expression) and use fake processes for everything else.
# The windows are created but never shown. Output: one PASS or FAIL line per check, and an exit code.

if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    & powershell.exe -STA -NoProfile -ExecutionPolicy RemoteSigned -File $MyInvocation.MyCommand.Path
    exit $LASTEXITCODE
}

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$script:pass = 0; $script:fail = 0
function Check([string]$Name, $Condition) {
    if ($Condition) { $script:pass++; "PASS $Name" } else { $script:fail++; "FAIL $Name" }
}

# ---- 1. syntax ------------------------------------------------------------------------------------
"=== Syntax"
foreach ($f in Get-ChildItem -Path $root -Recurse -Include *.ps1 -File | Where-Object { $_.FullName -notmatch '\\(\.git|node_modules)\\' -and $_.Name -ne 'OAGuardPro_v4.ps1' }) {
    $errors = $null; $tokens = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
    Check ('parses without errors: ' + $f.FullName.Substring($root.Length + 1)) ($errors.Count -eq 0)
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $root 'src\OAGuard.Catalog.ps1')
. (Join-Path $root 'src\OAGuard.Core.ps1')
. (Join-Path $root 'src\OAGuard.UI.ps1')

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('oaguard-test-' + [guid]::NewGuid().ToString('N'))
Initialize-OAGuard -DataDir $tmp

# ---- 2. catalog -----------------------------------------------------------------------------------
"=== Catalog"
$catalog = Get-OAGuardCatalog
$all = @($catalog | ForEach-Object { $_.Commands })
$problems = Test-OAGuardCatalog
Check 'catalog is consistent (ids, fields, undo notes, admin reasons)' ($problems.Count -eq 0)
if ($problems.Count) { $problems | ForEach-Object { "  problem: $_" } }
Check 'catalog has 7 sections and 28 commands' ($catalog.Count -eq 7 -and $all.Count -eq 28)
Check 'every command that changes the system or deletes files asks for confirmation' (@($all | Where-Object { $_.Impact -in 'Changes', 'Deletes' } | Where-Object { -not (Test-OAGuardNeedsConfirm $_) }).Count -eq 0)
Check 'read-only commands and report creators do not ask' (@($all | Where-Object { $_.Impact -in 'ReadOnly', 'Creates' } | Where-Object { Test-OAGuardNeedsConfirm $_ }).Count -eq 0)
Check 'no command is labelled "safe"' (@($all | Where-Object { $_.ContainsKey('Safe') }).Count -eq 0)
Check 'the two network resets say a restart is needed and warn they are not reversible' (@($all | Where-Object { $_.Id -in 'net-winsock', 'net-ipreset' } | Where-Object { $_.Restart -and $_.Undo -match 'Not reversible' }).Count -eq 2)
Check 'the quick fix no longer resets the network' (-not (($all | Where-Object { $_.Id -eq 'quick-safe' }).Steps | Where-Object { $_.Text -match 'winsock|int ip reset' }))
Check 'no step uses the deprecated wmic tool' (@($all | ForEach-Object { $_.Steps } | Where-Object { $_.Text -match 'wmic' }).Count -eq 0)
$confirmText = Get-OAGuardConfirmText -Command ($all | Where-Object { $_.Id -eq 'net-ipreset' })
Check 'the confirmation text names the effect, steps, admin need, restart and undo' ($confirmText -match 'Changes system' -and $confirmText -match 'netsh int ip reset' -and $confirmText -match 'Needs admin: yes' -and $confirmText -match 'Restart' -and $confirmText -match 'Undo')

# ---- 3. running real harmless processes -------------------------------------------------------------
"=== Process execution (harmless processes only)"
function Wait-Run($run, [int]$Seconds = 30) {
    $items = New-Object 'System.Collections.Generic.List[object]'
    $until = (Get-Date).AddSeconds($Seconds)
    while (-not $run.Done -and (Get-Date) -lt $until) { foreach ($i in (Step-OAGuardRun -Run $run)) { $items.Add($i) }; Start-Sleep -Milliseconds 20 }
    , $items
}
function New-TestCommand($steps, $impact = 'ReadOnly', $name = 'test command') {
    @{ Id = 'test'; Name = $name; Desc = 'd'; When = 'w'; Impact = $impact; Steps = $steps; Admin = $false; AdminReason = ''; Restart = $false; Internet = $false; Long = $false; Undo = 'u' }
}
$run = Start-OAGuardRun -Command (New-TestCommand @(, @{ Label = 'echo'; Kind = 'Cmd'; Text = 'echo hello from oaguard' }))
$items = Wait-Run $run
Check 'a cmd step runs and its output is captured' (@($items | Where-Object { $_.Kind -eq 'out' -and $_.Text -match 'hello from oaguard' }).Count -eq 1)
Check 'exit code 0 counts as success' ($run.Done -and $run.Success -and $run.Codes[0] -eq 0)

$run = Start-OAGuardRun -Command (New-TestCommand @(, @{ Label = 'fail'; Kind = 'Cmd'; Text = 'exit 3' }))
[void](Wait-Run $run)
Check 'a non-zero exit code counts as failure and is reported' ($run.Done -and -not $run.Success -and $run.Detail -match 'Exit code 3')

$run = Start-OAGuardRun -Command (New-TestCommand @(, @{ Label = 'stderr'; Kind = 'Cmd'; Text = 'echo problem text 1>&2' }))
$items = Wait-Run $run
Check 'error output is shown, marked as an error' (@($items | Where-Object { $_.Kind -eq 'err' -and $_.Text -match 'problem text' }).Count -eq 1)

$run = Start-OAGuardRun -Command (New-TestCommand @(, @{ Label = 'ps'; Kind = 'Ps'; Text = '"ps-" + (1+1); "quotes ''kept'' ""here"""' }))
$items = Wait-Run $run
Check 'a PowerShell step runs without quoting problems' (@($items | Where-Object { $_.Kind -eq 'out' -and $_.Text -eq 'ps-2' }).Count -eq 1 -and $run.Success)

$run = Start-OAGuardRun -Command (New-TestCommand @(
        @{ Label = 'first fails'; Kind = 'Cmd'; Text = 'exit 1' },
        @{ Label = 'second runs'; Kind = 'Cmd'; Text = 'echo second step ran' }) 'ReadOnly' 'two steps')
$items = Wait-Run $run
Check 'a failing step does not hide the next one, but the run is marked failed' (@($items | Where-Object { $_.Kind -eq 'out' -and $_.Text -match 'second step ran' }).Count -eq 1 -and -not $run.Success -and $run.Codes.Count -eq 2)

$run = Start-OAGuardRun -Command (New-TestCommand @(, @{ Label = 'big'; Kind = 'Cmd'; Text = 'for /L %i in (1,1,20000) do @echo line %i & echo e%i 1>&2' }))
$items = Wait-Run $run 60
Check 'large output on both streams finishes without deadlock' ($run.Done -and @($items | Where-Object { $_.Kind -eq 'out' }).Count -eq 20000 -and @($items | Where-Object { $_.Kind -eq 'err' }).Count -eq 20000)

$run = Start-OAGuardRun -Command (New-TestCommand @(, @{ Label = 'stdin'; Kind = 'Cmd'; Text = 'set /p answer=waiting & echo done' }))
[void](Wait-Run $run 15)
Check 'a command that waits for keyboard input does not hang' ($run.Done)

$run = Start-OAGuardRun -Command (New-TestCommand @(, @{ Label = 'long'; Kind = 'Cmd'; Text = 'ping -n 30 127.0.0.1 >nul' }))
[void](Step-OAGuardRun -Run $run); [void](Step-OAGuardRun -Run $run); Start-Sleep -Milliseconds 300
$sw = [Diagnostics.Stopwatch]::StartNew(); Stop-OAGuardRun -Run $run; $sw.Stop()
Check 'Stop ends a running command quickly and marks it as stopped' ($run.Done -and $run.Stopped -and -not $run.Success -and $sw.Elapsed.TotalSeconds -lt 10)

$run = Start-OAGuardRun -Command (New-TestCommand @(, @{ Label = 'missing'; Kind = 'Launch'; Text = 'definitely-not-a-program-oaguard.exe' }))
$items = Wait-Run $run
Check 'a program that cannot be started is reported as an error, not swallowed' ($run.Done -and -not $run.Success -and @($items | Where-Object { $_.Kind -eq 'err' -and $_.Text -match 'Could not start' }).Count -eq 1)

# ---- 4. logging and report --------------------------------------------------------------------------
"=== Logging and report"
$log = Get-Content -LiteralPath $script:OAGuard.LogPath -Raw
Check 'the log records the start and the result of runs' ($log -match 'START \| test' -and $log -match 'END   \| test \| success=True' -and $log -match 'success=False')
Check 'the log lives under the user data folder, not the Desktop' ($script:OAGuard.LogPath -like "$tmp*")
$report = Format-OAGuardReport
Check 'the session report lists each run with its result' ($report -match 'OK ' -and $report -match 'FAILED' -and $report -match 'two steps')
$saved = Save-OAGuardReport
Check 'the report is saved to a file' ((Test-Path -LiteralPath $saved) -and (Get-Content -LiteralPath $saved -Raw) -match 'OA Guard session report')
$saveLog = $script:OAGuard.LogPath; $script:OAGuard.LogPath = 'Z:\no\such\folder\x.log'
$threw = $false; try { Write-OAGuardLog 'must not throw' } catch { $threw = $true }
$script:OAGuard.LogPath = $saveLog
Check 'a log file that cannot be written never breaks the program' (-not $threw)

# ---- 5. window ----------------------------------------------------------------------------------------
"=== Window (created, never shown; processes are fakes)"
$fakeCalls = New-Object 'System.Collections.Generic.List[string]'
$script:OAGuard.Hooks.StartProcess = {
    param($step)
    $fakeCalls.Add($step.Text)
    $o = [pscustomobject]@{ Sent = $false }
    $o | Add-Member -MemberType ScriptMethod -Name Poll -Value {
        if ($this.Sent) { return [pscustomobject]@{ Out = @(); Err = @(); Done = $true; ExitCode = 0 } }
        $this.Sent = $true
        [pscustomobject]@{ Out = @('fake output line'); Err = @('fake warning line'); Done = $true; ExitCode = 0 }
    }
    $o | Add-Member -MemberType ScriptMethod -Name Kill -Value { }
    $o
}
$script:OAGuard.Hooks.IsAdmin = { $true }
$script:Hooks.Notify = { param($t, $x) $script:notified = "$t | $x" }
$script:Hooks.Confirm = { param($c) $script:confirmAsked = $c.Id; $script:confirmAnswer }
$script:Hooks.AskAdminRestart = { param($c) $script:adminAsked = $c.Id; $false }
$script:Hooks.Elevate = { param($p) $script:elevated = $p }

$form = New-OAGuardForm -ScriptPath (Join-Path $root 'OAGuard.ps1')
Check 'the window builds with a title and 7 navigation tabs' ($form.Text -like 'OA Guard*' -and $script:UI.NavTabs.Count -eq 7)
Check 'the first section shows its command cards' (@($script:UI.CmdScroll.Controls).Count -eq 1)
foreach ($tab in $script:UI.NavTabs) { Select-OAGuardSection $tab.Tag }
Select-OAGuardSection 'Network Fix'
Check 'selecting a section lists exactly its commands' (@($script:UI.CmdScroll.Controls).Count -eq 6)
function Find-Button($id) { $script:UI.CmdScroll.Controls | ForEach-Object { $_.Controls } | Where-Object { $_.Name -eq "run-$id" } | Select-Object -First 1 }
function Click($ctl) { $ctl.GetType().GetMethod('OnClick', [Reflection.BindingFlags]'Instance,NonPublic').Invoke($ctl, @([EventArgs]::Empty)) }
# A control inside a window that was never shown always reports Visible = false, so ask for its own flag.
function Own-Visible($c) { [bool]$c.GetType().GetMethod('GetState', [Reflection.BindingFlags]'Instance,NonPublic', $null, [Type[]]@([int]), $null).Invoke($c, @(2)) }
function Wait-Ui { $until = (Get-Date).AddSeconds(20); while ($script:UI.Run -and (Get-Date) -lt $until) { Update-OAGuardUi; Start-Sleep -Milliseconds 10 } }

# read-only command: no confirmation
$script:confirmAsked = $null; $fakeCalls.Clear()
Click (Find-Button 'net-info'); Wait-Ui
Check 'a read-only command runs without a confirmation' ($null -eq $script:confirmAsked -and $fakeCalls -contains 'ipconfig /all')
Check 'its output and its error output appear in the output box' ($script:UI.Output.Text -match 'fake output line' -and $script:UI.Output.Text -match 'fake warning line')
Check 'a success message and status are shown' ($script:UI.Output.Text -match 'Completed successfully' -and $script:UI.StatusLabel.Text -match 'Done')
Check 'raw commands are hidden unless technician mode is on' ($script:UI.Output.Text -notmatch 'Cmd: ipconfig')
$script:UI.TechCheck.Checked = $true
Click (Find-Button 'net-info'); Wait-Ui
Check 'technician mode shows the raw command' ($script:UI.Output.Text -match 'Cmd: ipconfig /all')
$script:UI.TechCheck.Checked = $false

# system-changing command: confirmation decides
$fakeCalls.Clear(); $script:confirmAnswer = $false
Click (Find-Button 'net-flush')
Check 'declining the confirmation runs nothing' ($script:confirmAsked -eq 'net-flush' -and $fakeCalls.Count -eq 0 -and $null -eq $script:UI.Run)
Check 'a declined command is logged' ((Get-Content -LiteralPath $script:OAGuard.LogPath -Raw) -match 'DECLINED \| net-flush')
$script:confirmAnswer = $true
Click (Find-Button 'net-flush'); Wait-Ui
Check 'accepting the confirmation runs the command' ($fakeCalls -contains 'ipconfig /flushdns')

# several steps
$fakeCalls.Clear(); $script:confirmAnswer = $true
Click (Find-Button 'net-renew'); Wait-Ui
Check 'a command with two steps runs both in order' ($fakeCalls.Count -eq 2 -and $fakeCalls[0] -eq 'ipconfig /release' -and $fakeCalls[1] -eq 'ipconfig /renew')

# busy
$script:notified = $null; $script:confirmAnswer = $true
Click (Find-Button 'net-info')
Click (Find-Button 'net-ping')
Check 'a second command while one is running is refused' ($script:notified -match 'Busy' -and $script:UI.Run.Command.Id -eq 'net-info')
Wait-Ui
Check 'the window is usable again afterwards' ($null -eq $script:UI.Run -and -not (Own-Visible $script:UI.StopButton))

# Stop
$script:OAGuard.Hooks.StartProcess = {
    param($step)
    $o = [pscustomobject]@{ Killed = $false }
    $o | Add-Member -MemberType ScriptMethod -Name Poll -Value { [pscustomobject]@{ Out = @(); Err = @(); Done = $false; ExitCode = $null } }
    $o | Add-Member -MemberType ScriptMethod -Name Kill -Value { $script:killed = $true }
    $o
}
$script:killed = $false
Click (Find-Button 'net-info'); Update-OAGuardUi; Update-OAGuardUi
Check 'the Stop button is visible while a command runs' ((Own-Visible $script:UI.StopButton) -and $null -ne $script:UI.Run)
Click $script:UI.StopButton
Check 'Stop kills the process, reports it and frees the window' ($script:killed -and $script:UI.Output.Text -match 'Stopped' -and $null -eq $script:UI.Run -and -not (Own-Visible $script:UI.StopButton))

# start failure
$script:OAGuard.Hooks.StartProcess = { param($step) throw 'simulated start failure' }
Click (Find-Button 'net-info'); Wait-Ui
Check 'a process that cannot start shows the error and leaves the window usable' ($script:UI.Output.Text -match 'simulated start failure' -and $null -eq $script:UI.Run)
$script:OAGuard.Hooks.StartProcess = $null

# administrator
Select-OAGuardSection 'System Repair'
$fakeCalls.Clear(); $script:adminAsked = $null; $script:elevated = $null
$script:OAGuard.Hooks.IsAdmin = { $false }
$script:OAGuard.Hooks.StartProcess = { param($step) $fakeCalls.Add($step.Text); throw 'must not start' }
Click (Find-Button 'sfc-verify')
Check 'an admin-only command is blocked without administrator rights, and the reason is offered' ($script:adminAsked -eq 'sfc-verify' -and $fakeCalls.Count -eq 0 -and $null -eq $script:UI.Run)
$script:Hooks.AskAdminRestart = { param($c) $true }
Click (Find-Button 'sfc-verify')
Check 'agreeing restarts the program elevated and still runs nothing' ($script:elevated -like '*OAGuard.ps1' -and $fakeCalls.Count -eq 0)
$script:OAGuard.Hooks.IsAdmin = { $true }; $script:OAGuard.Hooks.StartProcess = $null

# report button
$script:OAGuard.Report.Clear(); Add-OAGuardReportEntry -Name 'sample' -Success $true -Seconds 1
Click $script:UI.ReportButton
Check 'the Report button shows and saves the session report' ($script:UI.Output.Text -match 'sample' -and $script:UI.Output.Text -match 'Saved to')

$form.Dispose()
$script:OAGuard.Hooks.StartProcess = $null; $script:OAGuard.Hooks.IsAdmin = $null
Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue

"passed=$($script:pass) failed=$($script:fail)"
if ($script:fail -gt 0 -or $script:pass -eq 0) { exit 1 }
