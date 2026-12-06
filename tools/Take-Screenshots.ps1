# Takes the screenshots used in the README from the real window.
#   powershell -STA -NoProfile -ExecutionPolicy RemoteSigned -File tools\Take-Screenshots.ps1
# It opens OA Guard, runs ONE harmless command for real (a 4-packet ping to 8.8.8.8), photographs the window,
# then opens the confirmation dialog for a system-changing command and photographs it WITHOUT running it.
# Only the area of the OA Guard windows is captured. Output goes to docs\img.
param([string]$OutDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'docs\img'))

if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') { throw 'Run this script with powershell -STA.' }
$root = Split-Path -Parent $PSScriptRoot
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class OAGuardNative {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("dwmapi.dll")] private static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, int[] rect, int size);
    // The visible frame of a window (left, top, right, bottom), without the transparent resize border.
    public static int[] GetFrame(IntPtr hwnd) { int[] r = new int[4]; DwmGetWindowAttribute(hwnd, 9, r, 16); return r; }
}
'@
[void][OAGuardNative]::SetProcessDPIAware()
. (Join-Path $root 'src\OAGuard.Catalog.ps1')
. (Join-Path $root 'src\OAGuard.Core.ps1')
. (Join-Path $root 'src\OAGuard.UI.ps1')
[System.Windows.Forms.Application]::EnableVisualStyles()
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$data = Join-Path ([IO.Path]::GetTempPath()) ('oaguard-shots-' + [guid]::NewGuid().ToString('N'))
Initialize-OAGuard -DataDir $data

function Pump([int]$Milliseconds) {
    $until = (Get-Date).AddMilliseconds($Milliseconds)
    while ((Get-Date) -lt $until) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 20 }
}
function Capture($control, [string]$Path) {
    # The visible frame, without the transparent resize border that Windows adds around a window.
    # Make sure the window is restored and in front, then read its visible frame.
    for ($try = 0; $try -lt 5; $try++) {
        $control.WindowState = 'Normal'; $control.TopMost = $true; $control.Activate(); $control.BringToFront(); Pump 500
        $hwnd = [IntPtr]$control.Handle
        $f = [OAGuardNative]::GetFrame($hwnd)
        $w = $f[2] - $f[0]; $h = $f[3] - $f[1]
        if ($w -ge 200 -and $h -ge 200) { break }
    }
    if ($w -lt 200 -or $h -lt 200) { throw "Unexpected window frame ${w}x${h}; the window may be minimized." }
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($f[0], $f[1], 0, 0, (New-Object System.Drawing.Size($w, $h)))
    $g.Dispose(); $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

$form = New-OAGuardForm -ScriptPath (Join-Path $root 'OAGuard.ps1')
$form.TopMost = $true; $form.StartPosition = 'Manual'; $form.Location = New-Object System.Drawing.Point(40, 40)
$form.Show(); Pump 800
Select-OAGuardSection 'Network Fix'

# real, harmless command: the ping
$ping = $script:UI.CmdScroll.Controls | ForEach-Object { $_.Controls } | Where-Object { $_.Name -eq 'run-net-ping' } | Select-Object -First 1
$result = Invoke-OAGuardUiCommand $ping.Tag
if ($result -ne 'started') { throw "Unexpected result: $result" }
$until = (Get-Date).AddSeconds(30); while ($script:UI.Run -and (Get-Date) -lt $until) { Pump 200 }
Show-OAGuardCommandInfo ($script:UI.CmdScroll.Controls | ForEach-Object { $_.Controls } | Where-Object { $_.Name -eq 'run-net-ipreset' } | Select-Object -First 1).Tag
Pump 600
Capture $form (Join-Path $OutDir 'main-window.png')

# the confirmation dialog for a system-changing command, photographed and then cancelled
$cmd = (Get-OAGuardCatalog | ForEach-Object { $_.Commands } | Where-Object { $_.Id -eq 'net-ipreset' })
$dlg = New-OAGuardConfirmForm -Command $cmd
$dlg.StartPosition = 'Manual'; $dlg.Location = New-Object System.Drawing.Point(300, 200); $dlg.TopMost = $true
$dlg.Show(); Pump 800
Capture $dlg (Join-Path $OutDir 'confirmation.png')
$dlg.Close(); $dlg.Dispose()
$form.Close(); $form.Dispose()
Remove-Item -LiteralPath $data -Recurse -Force -ErrorAction SilentlyContinue
"Saved screenshots to $OutDir"
