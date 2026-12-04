# Генерирует favicon-32.png, apple-touch-icon.png и assets/og-cover.png.
# Запуск из корня проекта:
#   powershell -ExecutionPolicy Bypass -File tools/make-images.ps1
# Скрипт использует только System.Drawing (Windows), интернет не нужен.

Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$assets = Join-Path $root 'assets'

$navyLight = [System.Drawing.ColorTranslator]::FromHtml('#2B5588')
$navyDark = [System.Drawing.ColorTranslator]::FromHtml('#122A49')
$navyDeep = [System.Drawing.ColorTranslator]::FromHtml('#0F2340')
$gold = [System.Drawing.ColorTranslator]::FromHtml('#C9A475')
$white = [System.Drawing.Color]::White
$soft = [System.Drawing.ColorTranslator]::FromHtml('#C9D6E6')
$muted = [System.Drawing.ColorTranslator]::FromHtml('#9FB0C5')

function New-RoundedPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
  $path = New-Object System.Drawing.Drawing2D.GraphicsPath
  $d = $r * 2
  $path.AddArc($x, $y, $d, $d, 180, 90)
  $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
  $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
  $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
  $path.CloseFigure()
  return $path
}

function New-MonogramIcon([int]$size, [string]$file) {
  $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
  $g.Clear([System.Drawing.Color]::Transparent)

  $radius = [float]($size * 0.22)
  $path = New-RoundedPath 0 0 $size $size $radius
  $rect = New-Object System.Drawing.RectangleF(0, 0, $size, $size)
  $bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, $navyLight, $navyDark, 45.0)
  $g.FillPath($bg, $path)

  $inset = [float]([Math]::Max(0.8, $size * 0.015))
  $border = New-RoundedPath $inset $inset ($size - $inset * 2) ($size - $inset * 2) ($radius - $inset)
  $borderPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(46, 255, 255, 255), [float]([Math]::Max(0.8, $size * 0.016)))
  $g.DrawPath($borderPen, $border)

  $fontSize = [float]($size * 0.42)
  $font = New-Object System.Drawing.Font('Segoe UI', $fontSize, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
  $format = New-Object System.Drawing.StringFormat
  $format.Alignment = [System.Drawing.StringAlignment]::Center
  $format.LineAlignment = [System.Drawing.StringAlignment]::Center
  $textRect = New-Object System.Drawing.RectangleF(0, ($size * -0.05), $size, $size)
  $textBrush = New-Object System.Drawing.SolidBrush($white)
  $g.DrawString('АВ', $font, $textBrush, $textRect, $format)

  $ruleW = [float]($size * 0.22)
  $ruleH = [float]([Math]::Max(1, $size * 0.04))
  $ruleBrush = New-Object System.Drawing.SolidBrush($gold)
  $g.FillRectangle($ruleBrush, ($size - $ruleW) / 2, $size * 0.735, $ruleW, $ruleH)

  $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)

  $ruleBrush.Dispose(); $textBrush.Dispose(); $font.Dispose(); $format.Dispose()
  $bg.Dispose(); $borderPen.Dispose(); $path.Dispose(); $border.Dispose()
  $g.Dispose(); $bmp.Dispose()
}

New-MonogramIcon 32 (Join-Path $root 'favicon-32.png')
New-MonogramIcon 180 (Join-Path $root 'apple-touch-icon.png')

# ------------------------------------------------------------------ OG обложка
$w = 1200
$h = 630
$bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$g.Clear($navyDeep)

$rect = New-Object System.Drawing.RectangleF(0, 0, $w, $h)
$bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, $navyDark, $navyLight, 18.0)
$g.FillRectangle($bg, $rect)

# Тонкая сетка
$gridPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(16, 255, 255, 255), 1)
for ($x = 0; $x -le $w; $x += 80) { $g.DrawLine($gridPen, $x, 0, $x, $h) }
for ($y = 0; $y -le $h; $y += 80) { $g.DrawLine($gridPen, 0, $y, $w, $y) }

# Круг с монограммой справа
$circlePen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(110, $gold), 2)
$g.DrawEllipse($circlePen, 900, 120, 220, 220)
$monoFont = New-Object System.Drawing.Font('Segoe UI', 66, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$monoFormat = New-Object System.Drawing.StringFormat
$monoFormat.Alignment = [System.Drawing.StringAlignment]::Center
$monoFormat.LineAlignment = [System.Drawing.StringAlignment]::Center
$monoBrush = New-Object System.Drawing.SolidBrush($gold)
$monoRect = New-Object System.Drawing.RectangleF(900, 120, 220, 220)
$g.DrawString('АВ', $monoFont, $monoBrush, $monoRect, $monoFormat)

# Золотая черта
$goldBrush = New-Object System.Drawing.SolidBrush($gold)
$g.FillRectangle($goldBrush, 80, 128, 56, 4)

$eyebrowFont = New-Object System.Drawing.Font('Segoe UI', 21, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$g.DrawString('СЕМЕЙНЫЙ ЮРИСТ · МОСКВА И ОНЛАЙН', $eyebrowFont, $goldBrush, 80, 160)

$titleFont = New-Object System.Drawing.Font('Segoe UI', 78, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$titleBrush = New-Object System.Drawing.SolidBrush($white)
$g.DrawString('Александр Волков', $titleFont, $titleBrush, 74, 210)

$subFont = New-Object System.Drawing.Font('Segoe UI', 33, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$subBrush = New-Object System.Drawing.SolidBrush($soft)
$g.DrawString('Развод, раздел имущества, споры о детях', $subFont, $subBrush, 80, 330)

$linePen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(60, 255, 255, 255), 1)
$g.DrawLine($linePen, 80, 440, 780, 440)

$bottomFont = New-Object System.Drawing.Font('Segoe UI', 23, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$bottomBrush = New-Object System.Drawing.SolidBrush($muted)
$g.DrawString('14 лет практики   ·   412 завершённых дел   ·   94% дел в пользу клиента', $bottomFont, $bottomBrush, 80, 470)

$g.DrawString('Первичный разбор — 15 минут', $bottomFont, $goldBrush, 80, 530)

$bmp.Save((Join-Path $assets 'og-cover.png'), [System.Drawing.Imaging.ImageFormat]::Png)

$bottomBrush.Dispose(); $subBrush.Dispose(); $titleBrush.Dispose(); $monoBrush.Dispose(); $goldBrush.Dispose()
$bottomFont.Dispose(); $subFont.Dispose(); $titleFont.Dispose(); $eyebrowFont.Dispose()
$monoFormat.Dispose(); $monoFont.Dispose(); $circlePen.Dispose(); $linePen.Dispose(); $gridPen.Dispose()
$bg.Dispose(); $g.Dispose(); $bmp.Dispose()

Write-Host 'Готово: favicon-32.png, apple-touch-icon.png, assets/og-cover.png'
