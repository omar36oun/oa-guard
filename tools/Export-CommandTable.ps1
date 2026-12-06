# Writes docs\COMMANDS.md from the catalog, so the documentation cannot drift from the code.
#   powershell -NoProfile -ExecutionPolicy RemoteSigned -File tools\Export-CommandTable.ps1
param([string]$OutFile = (Join-Path (Split-Path -Parent $PSScriptRoot) 'docs\COMMANDS.md'))
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\OAGuard.Catalog.ps1')
. (Join-Path $root 'src\OAGuard.Core.ps1')

function Yes($b) { if ($b) { 'yes' } else { 'no' } }
$o = New-Object 'System.Collections.Generic.List[string]'
$o.Add('# Command reference')
$o.Add('')
$o.Add('Generated from `src/OAGuard.Catalog.ps1` by `tools/Export-CommandTable.ps1`. Do not edit by hand.')
$o.Add('')
$o.Add('**Effect:** *Read-only* commands run without a confirmation. *Creates a report file* writes one new file and says where. *Changes system settings or software* and *Deletes files* always show a confirmation first.')
foreach ($section in Get-OAGuardCatalog) {
    $o.Add(''); $o.Add('## ' + $section.Name); $o.Add(''); $o.Add($section.Info); $o.Add('')
    $o.Add('| Command | What it runs | Effect | Admin | Restart | Internet | Confirmation | Undo |')
    $o.Add('|---|---|---|---|---|---|---|---|')
    foreach ($c in $section.Commands) {
        $run = (@($c.Steps) | ForEach-Object { '`' + ($_.Text -replace '\|', '\|' -replace "`r?`n", ' ') + '`' }) -join '<br>'
        $undo = if ($c.Undo) { $c.Undo } else { '-' }
        $o.Add(('| {0} | {1} | {2} | {3} | {4} | {5} | {6} | {7} |' -f $c.Name, $run, (Get-OAGuardImpactText $c), (Yes $c.Admin), (Yes $c.Restart), (Yes $c.Internet), (Yes (Test-OAGuardNeedsConfirm $c)), $undo))
    }
}
$o.Add('')
[IO.File]::WriteAllText($OutFile, ($o -join "`n"), (New-Object System.Text.UTF8Encoding $false))   # no byte-order mark in Markdown
"Wrote $OutFile"
