# Generates the OA Guard icon. The program does not need it; it is only for a shortcut.
#   powershell -NoProfile -File tools\New-Icon.ps1 -Path .\OAGuard.ico
param([string]$Path = (Join-Path (Get-Location) 'OAGuard.ico'))
Add-Type -AssemblyName System.Drawing

function Save-Icon($bmp, $path) {
    $ms = New-Object System.IO.MemoryStream
    $wr = New-Object System.IO.BinaryWriter($ms)
    $wr.Write([uint16]0)   # reserved
    $wr.Write([uint16]1)   # type: icon
    $wr.Write([uint16]1)   # count

    $imgMs = New-Object System.IO.MemoryStream
    $bmp.Save($imgMs, [System.Drawing.Imaging.ImageFormat]::Png)
    $imgBytes = $imgMs.ToArray()

    $wr.Write([byte]$bmp.Width)
    $wr.Write([byte]$bmp.Height)
    $wr.Write([byte]0)
    $wr.Write([byte]0)
    $wr.Write([uint16]1)
    $wr.Write([uint16]32)
    $wr.Write([uint32]$imgBytes.Length)
    $wr.Write([uint32](6 + 16))
    $wr.Write($imgBytes)

    [System.IO.File]::WriteAllBytes($path, $ms.ToArray())
    $wr.Dispose(); $ms.Dispose(); $imgMs.Dispose()
}

$sz  = 256
$bmp = New-Object System.Drawing.Bitmap($sz, $sz)
$g   = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.Clear([System.Drawing.Color]::Transparent)

$cBG     = [System.Drawing.ColorTranslator]::FromHtml("#0c0c18")
$cAccent = [System.Drawing.ColorTranslator]::FromHtml("#00d4ff")
$cGreen  = [System.Drawing.ColorTranslator]::FromHtml("#00ff9c")

# Background
$g.FillEllipse((New-Object System.Drawing.SolidBrush($cBG)),      4,   4, 248, 248)
# Outer ring
$g.DrawEllipse((New-Object System.Drawing.Pen($cAccent, 10)),     8,   8, 240, 240)
# Inner glow
$innerGlow = [System.Drawing.ColorTranslator]::FromHtml("#002233")
$g.FillEllipse((New-Object System.Drawing.SolidBrush($innerGlow)), 30, 30, 196, 196)
# Green centre
$g.FillEllipse((New-Object System.Drawing.SolidBrush($cGreen)),   80,  80,  96,  96)
$g.FillEllipse((New-Object System.Drawing.SolidBrush($cBG)),     102, 102,  52,  52)
$g.FillEllipse((New-Object System.Drawing.SolidBrush($cAccent)), 116, 116,  24,  24)
# "OA" text
$font  = New-Object System.Drawing.Font("Segoe UI", 36, [System.Drawing.FontStyle]::Bold)
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
$sf    = New-Object System.Drawing.StringFormat
$sf.Alignment     = "Center"
$sf.LineAlignment = "Center"
$g.DrawString("OA", $font, $brush, 128, 128, $sf)
$g.Dispose()

$iconPath = $Path
Save-Icon $bmp $iconPath
$bmp.Dispose()
Write-Host "Icon saved to: $iconPath" -ForegroundColor Cyan
