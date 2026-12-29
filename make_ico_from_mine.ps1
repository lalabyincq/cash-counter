# icon_mine.png (transparent) -> square pad -> icon.ico (16/24/32/48) + icon_preview.png (96px on white)
Add-Type -AssemblyName System.Drawing
$outDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$srcPath = Join-Path $outDir 'icon_mine.png'
$src = [System.Drawing.Bitmap]::FromFile($srcPath)
$w = $src.Width; $h = $src.Height
"w=$w h=$h"

# square canvas, centered, transparent
$side = [Math]::Max($w, $h)
$master = New-Object System.Drawing.Bitmap $side, $side
$g0 = [System.Drawing.Graphics]::FromImage($master)
$g0.Clear([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
$g0.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$dx = [int](($side - $w) / 2); $dy = [int](($side - $h) / 2)
$g0.DrawImage($src, $dx, $dy, $w, $h)
$g0.Dispose(); $src.Dispose()

function Get-ResizedXor([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size
    $g2 = [System.Drawing.Graphics]::FromImage($bmp)
    $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g2.DrawImage($master, 0, 0, $size, $size)
    $g2.Dispose()
    $r2 = New-Object System.Drawing.Rectangle 0, 0, $size, $size
    $d2 = $bmp.LockBits($r2, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $s2 = $d2.Stride
    $rl = $s2 * $size
    $raw = New-Object 'byte[]' $rl
    [System.Runtime.InteropServices.Marshal]::Copy($d2.Scan0, $raw, 0, $rl)
    $bmp.UnlockBits($d2); $bmp.Dispose()
    $xor = New-Object 'byte[]' ($size * $size * 4)
    for ($y0 = 0; $y0 -lt $size; $y0++) {
        for ($x0 = 0; $x0 -lt $size; $x0++) {
            $srcO = $y0 * $s2 + $x0 * 4
            $dstO = (($size - 1 - $y0) * $size + $x0) * 4
            $xor[$dstO] = $raw[$srcO]; $xor[$dstO + 1] = $raw[$srcO + 1]
            $xor[$dstO + 2] = $raw[$srcO + 2]; $xor[$dstO + 3] = $raw[$srcO + 3]
        }
    }
    return ,$xor
}

$sizes = @(16, 24, 32, 48)
$ms = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($ms)
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
$images = @()
foreach ($size in $sizes) {
    $xor = Get-ResizedXor $size
    $andLen = ([int](($size + 31) / 32) * 4) * $size
    $imgLen = 40 + $xor.Length + $andLen
    $bw.Write([byte]$size); $bw.Write([byte]$size); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$imgLen); $bw.Write([uint32]$offset)
    $images += , @($size, $xor, $andLen)
    $offset += $imgLen
}
foreach ($img in $images) {
    $sz = $img[0]; $xor = $img[1]; $andLen = $img[2]
    $bw.Write([uint32]40); $bw.Write([int32]$sz); $bw.Write([int32]($sz * 2))
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]0)
    $bw.Write([uint32]($xor.Length + $andLen))
    $bw.Write([int32]0); $bw.Write([int32]0); $bw.Write([uint32]0); $bw.Write([uint32]0)
    $bw.Write($xor)
    $bw.Write((New-Object 'byte[]' $andLen))
}
$bw.Flush()
$icoPath = Join-Path $outDir 'icon.ico'
[System.IO.File]::WriteAllBytes($icoPath, $ms.ToArray())

# 96px preview on white
$pv = New-Object System.Drawing.Bitmap 96, 96
$g3 = [System.Drawing.Graphics]::FromImage($pv)
$g3.Clear([System.Drawing.Color]::White)
$g3.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g3.DrawImage($master, 0, 0, 96, 96)
$g3.Dispose()
$pv.Save((Join-Path $outDir 'icon_preview.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$pv.Dispose(); $master.Dispose()
"side=$side ico=" + (Get-Item $icoPath).Length
