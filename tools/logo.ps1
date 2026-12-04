# Dibuja el logo del proyecto (para CurseForge/GitHub): media/logo.png, 512x512.
# Diseño propio (sin iconos del juego): pergamino de receta y lupa dorada.
# Uso: powershell -ExecutionPolicy Bypass -File tools/logo.ps1

Add-Type -AssemblyName System.Drawing
$size = 512
$out = Join-Path $PSScriptRoot "..\media\logo.png"
New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null

$bmp = New-Object System.Drawing.Bitmap $size, $size
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.Clear([System.Drawing.Color]::Transparent)

function Rgb($r, $gg, $b, $a = 255) { [System.Drawing.Color]::FromArgb($a, $r, $gg, $b) }
function RoundRect($x, $y, $w, $h, $r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc($x, $y, 2 * $r, 2 * $r, 180, 90)
    $p.AddArc($x + $w - 2 * $r, $y, 2 * $r, 2 * $r, 270, 90)
    $p.AddArc($x + $w - 2 * $r, $y + $h - 2 * $r, 2 * $r, 2 * $r, 0, 90)
    $p.AddArc($x, $y + $h - 2 * $r, 2 * $r, 2 * $r, 90, 90)
    $p.CloseFigure()
    return $p
}

# Fondo: cuadrado redondeado marrón oscuro con degradado y borde dorado.
$bgPath = RoundRect 8 8 496 496 72
$bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.Point 0, 0), (New-Object System.Drawing.Point 0, 512), (Rgb 58 36 22), (Rgb 20 12 8)
$g.FillPath($bgBrush, $bgPath)
$g.DrawPath((New-Object System.Drawing.Pen (Rgb 214 168 74), 10), $bgPath)
$g.DrawPath((New-Object System.Drawing.Pen (Rgb 120 86 36), 3), (RoundRect 22 22 468 468 60))

# Pergamino: hoja con los dos rollos (arriba y abajo).
$paper = New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.Point 120, 0), (New-Object System.Drawing.Point 360, 0), (Rgb 236 214 168), (Rgb 205 172 112)
$g.FillPath($paper, (RoundRect 128 118 220 292 10))
$edge = New-Object System.Drawing.Pen (Rgb 110 72 34), 5
$g.DrawPath($edge, (RoundRect 128 118 220 292 10))
$roll = New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.Point 0, 92), (New-Object System.Drawing.Point 0, 140), (Rgb 222 192 136), (Rgb 150 108 58)
foreach ($y in @(92, 386)) {
    $r = RoundRect 108 $y 260 44 22
    $g.FillPath($roll, $r)
    $g.DrawPath($edge, $r)
}
# Líneas de texto de la receta.
$ink = New-Object System.Drawing.Pen (Rgb 120 84 44), 9
$ink.StartCap = $ink.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
foreach ($row in @(@(168, 300), @(204, 316), @(240, 268), @(276, 304), @(312, 250))) {
    $g.DrawLine($ink, 162, $row[0], $row[1], $row[0])
}

# Lupa dorada abajo a la derecha.
$handle = New-Object System.Drawing.Pen (Rgb 96 60 26), 34
$handle.StartCap = $handle.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
$g.DrawLine($handle, 372, 372, 440, 440)
$handleHi = New-Object System.Drawing.Pen (Rgb 150 100 48), 14
$handleHi.StartCap = $handleHi.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
$g.DrawLine($handleHi, 378, 372, 436, 430)
$g.FillEllipse((New-Object System.Drawing.SolidBrush (Rgb 160 210 230 110)), 248, 248, 150, 150)
$g.DrawEllipse((New-Object System.Drawing.Pen (Rgb 214 168 74), 18), 248, 248, 150, 150)
$g.DrawEllipse((New-Object System.Drawing.Pen (Rgb 255 226 140), 4), 240, 240, 166, 166)
$g.DrawArc((New-Object System.Drawing.Pen (Rgb 255 255 255 170), 8), 272, 272, 100, 100, 200, 60)

$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
Write-Output "Escrito $out"
