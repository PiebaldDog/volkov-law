$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $root
$fontsDir = Join-Path $root 'assets\fonts'
$cssPath = Join-Path $root 'assets\fonts.css'

$subsets = @('cyrillic-ext', 'cyrillic', 'latin-ext', 'latin')

$unicode = @{
  'cyrillic-ext' = 'U+0460-052F, U+1C80-1C8A, U+20B4, U+2DE0-2DFF, U+A640-A69F, U+FE2E-FE2F'
  'cyrillic'     = 'U+0301, U+0400-045F, U+0490-0491, U+04B0-04B1, U+2116'
  'latin-ext'    = 'U+0100-02BA, U+02BD-02C5, U+02C7-02CC, U+02CE-02D7, U+02DD-02FF, U+0304, U+0308, U+0329, U+1D00-1DBF, U+1E00-1E9F, U+1EF2-1EFF, U+2020, U+20A0-20AB, U+20AD-20C0, U+2113, U+2C60-2C7F, U+A720-A7FF'
  'latin'        = 'U+0000-00FF, U+0131, U+0152-0153, U+02BB-02BC, U+02C6, U+02DA, U+02DC, U+0304, U+0308, U+0329, U+2000-206F, U+20AC, U+2122, U+2191, U+2193, U+2212, U+2215, U+FEFF, U+FFFD'
}

# Inter is a variable font (fvar/gvar/avar present). Encode one file per subset.
$b64 = @{}
foreach ($subset in $subsets) {
  $file = Join-Path $fontsDir "inter-400-$subset.woff2"
  $bytes = [System.IO.File]::ReadAllBytes($file)
  $b64[$subset] = [Convert]::ToBase64String($bytes)
}

$lines = @()
$lines += '/* Inter from Google Fonts embedded as data: - no fonts.googleapis.com or gstatic requests. */'
$lines += '/* Source woff2 files remain in assets/fonts/ for regeneration. */'
$lines += ''

foreach ($subset in $subsets) {
  $lines += "/* $subset */"
  $lines += '@font-face {'
  $lines += "  font-family: 'Inter';"
  $lines += '  font-style: normal;'
  $lines += '  font-weight: 100 900;'
  $lines += '  font-display: swap;'
  $lines += "  src: url(data:font/woff2;base64,$($b64[$subset])) format('woff2');"
  $lines += "  unicode-range: $($unicode[$subset]);"
  $lines += '}'
  $lines += ''
}

[System.IO.File]::WriteAllText(
  $cssPath,
  ($lines -join "`n"),
  (New-Object System.Text.UTF8Encoding($false))
)

Write-Host "Done: $cssPath"
Write-Host "Size: $((Get-Item $cssPath).Length) bytes"
