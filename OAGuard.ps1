<#
.SYNOPSIS
    OA Guard - a Windows maintenance utility with a graphical interface.
.DESCRIPTION
    Starts as a normal user. Commands that need administrator rights say so, and the window offers to
    restart itself elevated. Commands that change the system or delete files ask for confirmation.
    See README.md and docs/SAFETY.md.
#>
$ErrorActionPreference = 'Continue'
$Version = '4.1'

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here 'src\OAGuard.Catalog.ps1')
. (Join-Path $here 'src\OAGuard.Core.ps1')

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $here 'src\OAGuard.UI.ps1')

[System.Windows.Forms.Application]::EnableVisualStyles()
Initialize-OAGuard
Write-OAGuardLog ("OA Guard $Version started (administrator: {0})" -f (Test-OAGuardAdmin))

# An error inside an event handler is logged and shown instead of closing the program.
[System.Windows.Forms.Application]::SetUnhandledExceptionMode([System.Windows.Forms.UnhandledExceptionMode]::CatchException)
[System.Windows.Forms.Application]::add_ThreadException({
    param($sender, $e)
    Write-OAGuardLog ('Unhandled error: ' + $e.Exception.Message) 'ERROR'
    [void][System.Windows.Forms.MessageBox]::Show('An unexpected error occurred and was written to the log:' + "`r`n`r`n" + $e.Exception.Message, 'OA Guard', 'OK', 'Error')
})

try {
    $form = New-OAGuardForm -ScriptPath $MyInvocation.MyCommand.Path -Version $Version
    [System.Windows.Forms.Application]::Run($form)
} catch {
    Write-OAGuardLog ('Could not start: ' + $_.Exception.Message) 'ERROR'
    [void][System.Windows.Forms.MessageBox]::Show('OA Guard could not start:' + "`r`n`r`n" + $_.Exception.Message, 'OA Guard', 'OK', 'Error')
    exit 1
}
Write-OAGuardLog 'OA Guard closed'
