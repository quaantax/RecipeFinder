# Imagen de la guía de instructores: dónde está Annora (Artesano de
# Encantamiento) dentro de Uldaman. Parte de una captura del mapa del juego
# (media/annora-uldaman.png) y le pone un círculo rojo y una flecha sobre el
# icono de encantamiento. Escribe Textures/AnnoraUldaman.tga (512x256, el
# dibujo arriba a la izquierda, 512x210; el resto, transparente).
# Uso: powershell -ExecutionPolicy Bypass -File tools/annora-map.ps1

Add-Type -AssemblyName System.Drawing
$src = Join-Path $PSScriptRoot "..\media\annora-uldaman.png"
$out = Join-Path $PSScriptRoot "..\Textures\AnnoraUldaman.tga"
New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null

$W, $H = 512, 256          # tamaño de la textura (potencias de 2)
$cropX = 16                # quita restos de la interfaz del borde izquierdo
$img = [System.Drawing.Image]::FromFile((Resolve-Path $src))
$cw, $ch = ($img.Width - $cropX), $img.Height
$scale = $W / $cw
$dh = [int][math]::Round($ch * $scale)   # alto del dibujo (210)

$bmp = New-Object System.Drawing.Bitmap $W, $H, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::Transparent)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.DrawImage($img, (New-Object System.Drawing.Rectangle 0, 0, $W, $dh), $cropX, 0, $cw, $ch, [System.Drawing.GraphicsUnit]::Pixel)

# Icono de encantamiento en la captura (sin recortar): 331, 76.
$cx, $cy = ((331 - $cropX) * $scale), (76 * $scale)
$r = 15
$red = [System.Drawing.Color]::FromArgb(255, 230, 30, 30)
$shadow = [System.Drawing.Color]::FromArgb(160, 0, 0, 0)

# Flecha desde abajo a la izquierda (suelo de la sala) hasta el círculo.
$sx, $sy = ((255 - $cropX) * $scale), (140 * $scale)
$dx, $dy = ($cx - $sx), ($cy - $sy)
$len = [math]::Sqrt($dx * $dx + $dy * $dy)
$ex, $ey = ($cx - $dx / $len * ($r + 4)), ($cy - $dy / $len * ($r + 4))

foreach ($pass in @(@{ c = $shadow; w = 6; o = 1 }, @{ c = $red; w = 3.5; o = 0 })) {
    $pen = New-Object System.Drawing.Pen $pass.c, $pass.w
    $o = $pass.o
    $g.DrawEllipse($pen, [float]($cx - $r + $o), [float]($cy - $r + $o), [float](2 * $r), [float](2 * $r))
    $arrow = New-Object System.Drawing.Pen $pass.c, $pass.w
    $arrow.CustomEndCap = New-Object System.Drawing.Drawing2D.AdjustableArrowCap 3, 3, $true
    $g.DrawLine($arrow, [float]($sx + $o), [float]($sy + $o), [float]($ex + $o), [float]($ey + $o))
}
$g.Dispose()
$img.Dispose()

# TGA sin comprimir, 32 bits (BGRA), origen arriba a la izquierda.
$data = New-Object byte[] (18 + $W * $H * 4)
$data[2] = 2                                  # color verdadero
$data[12] = $W -band 255; $data[13] = $W -shr 8
$data[14] = $H -band 255; $data[15] = $H -shr 8
$data[16] = 32
$data[17] = 0x28                              # 8 bits de alfa, arriba-abajo
$rect = New-Object System.Drawing.Rectangle 0, 0, $W, $H
$bits = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt $H; $y++) {
    [System.Runtime.InteropServices.Marshal]::Copy([IntPtr]($bits.Scan0.ToInt64() + $y * $bits.Stride), $data, 18 + $y * $W * 4, $W * 4)
}
$bmp.UnlockBits($bits)
[System.IO.File]::WriteAllBytes((Resolve-Path (Split-Path $out)).Path + "\" + (Split-Path $out -Leaf), $data)

# Vista previa (para revisar el dibujo; no se publica).
$bmp.Save((Join-Path $PSScriptRoot "..\media\annora-uldaman-marked.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"ok: $out (dibujo ${W}x$dh)"
