<#
    АВТОПРОСТАНОВКА НЕРАЗРЫВНЫХ ПРОБЕЛОВ — переносимый инструмент
    ============================================================================
    Зачем: в русской типографике число не должно отрываться от единицы
    измерения («6 человек», «8 занятий», «8 995 ₽»), разряды не должны
    разъезжаться, и короткие слова («до», «за», «по») не должны оставаться
    одни в конце строки. Обычный пробел это позволяет, &nbsp; — нет.

    ЗАПУСК:
        powershell -ExecutionPolicy Bypass -File nbsp-fix.ps1 -Path .\index.html
        powershell -ExecutionPolicy Bypass -File nbsp-fix.ps1 -Path .\index.html -DryRun
        powershell -ExecutionPolicy Bypass -File nbsp-fix.ps1 -Path .\*.html

    КЛЮЧЕВОЕ ПРИНЦИПИЕ БЕЗОПАСНОСТИ:
        каждое правило захватывает РОВНО ОДИН пробел и заменяет его на
        &nbsp;. Текст по ту сторону пробела не захватывается никогда,
        поэтому скрипт не может «съесть» символы — в отличие от первых
        версий, где замена фрагмента целиком уронила «40+».

    ЧТО СКРИПТ НЕ ТРОГАЕТ (и почему):
      • внутри атрибутов (alt=, aria-label=, value=) — там &nbsp; читается
        скринридером как слово «nbsp»;
      • блоки <script> — там нужны escape-последовательности \u00A0,
        а не HTML-сущности (см. README, раздел «Текст из JavaScript»);
      • SVG-иконки — там цифры в координатах path, а не текст;
      • границы предложений («IELTS 8.5. Готовит») и адрес через запятую
        («д. 37, корп. 4») — там склеивать нечего.

    СОВЕТ: запускайте его ПОСЛЕ того, как весь текст написан.
    В процессе правки он будет только мешать.

    ВАЖНО: файл сохранён в UTF-8 С BOM. PowerShell 5.1 читает .ps1 без BOM
    в системной кодировке и на кириллице в правилах рассыпается.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string[]] $Path,

    [switch] $DryRun,      # показать, что изменится, ничего не записывая
    [switch] $NoBackup     # не делать копию .bak перед записью
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# --------------------------------------------------------------------------
# Правила. keep не нужен: все правила матчат один пробел.
# Порядок важен — сперва разряды, потом привязка к слову.
# --------------------------------------------------------------------------
$rules = @(
    @{ name = 'разряды (8 995)';      ic = $false; rx = '(?<=\d)( )(?=\d{3}(?!\d))' }
    @{ name = 'число+слово (6 человек)'; ic = $false; rx = '(?<=\d)( )(?=[а-яёА-ЯЁ])' }
    @{ name = 'слово+число (до 6)';   ic = $true
       rx = '(?<=\b(?:до|за|по|из|на|с|от|о|у|в|к|и|не|вместо|цена|цены|стоят|осталось))( )(?=\d)' }
    # Висячие предлоги и союзы: короткое слово приклеивается к следующему.
    # Захватываем ровно один пробел, как и в остальных правилах.
    @{ name = 'короткое слово+слово (в суде)'; ic = $false
       rx = '(?<=[^а-яёА-ЯЁ][а-яёА-ЯЁ]{1,2})( )(?=[а-яёА-ЯЁ])' }
    # ₽ ловим и символом, и HTML-сущностью: в разметке рубли часто
    # записаны как &#8381;, и обычное правило «число+буква» мимо.
    @{ name = 'число+₽ (8 995 ₽)';    ic = $false; rx = '(?<=\d)( )(?=₽|&#8381;|&#x20BD;)' }
    @{ name = '40+ призёров';         ic = $false; rx = '(?<=40\+)( )(?=призёров)' }
    @{ name = 'скидка 30%';           ic = $true;  rx = '(?<=скидк\w*)( )(?=30%)' }
    # Тире после числа не должно отрываться: «8 995 ₽ — вместо».
    # (?![->]) — иначе правило залезет в конец HTML-комментария «-->».
    @{ name = 'пробел перед тире';    ic = $false; rx = '(?<=\S)( )(?=(?:—|–|&mdash;|&ndash;|-)(?![->]))' }
)

foreach ($r in $rules) {
    $opt = if ($r.ic) { 'IgnoreCase' } else { 'None' }
    $r.rx = [regex]::new($r.rx, [System.Text.RegularExpressions.RegexOptions]::$opt)
}

# атрибуты пропускаем
$attrRx = [regex]'=\s*"[^"]*"|=\s*''[^'']*'''

function Convert-Text([string] $text, [hashtable] $tally) {
    foreach ($rule in $rules) {
        # Считаем ДО замены. Счётчик внутри MatchEvaluator через
        # GetNewClosure() не работал: значение инкрементировалось в копии
        # переменной, итог всегда оставался 0 — и скрипт, решив, что
        # файл «уже обработан», молча ничего не записывал.
        $n = $rule.rx.Matches($text).Count
        if ($n -gt 0) {
            $tally[$rule.name] += $n
            # Замена строкой безопасна: в '&nbsp;' нет символа '$',
            # который в .NET означает группу захвата.
            $text = $rule.rx.Replace($text, '&nbsp;')
        }
    }
    return $text
}

function Convert-Line([string] $line, [hashtable] $tally) {
    if (-not $line) { return $line }
    $sb = New-Object System.Text.StringBuilder
    $pos = 0
    foreach ($m in $attrRx.Matches($line)) {
        [void]$sb.Append((Convert-Text $line.Substring($pos, $m.Index - $pos) $tally))
        [void]$sb.Append($m.Value)
        $pos = $m.Index + $m.Length
    }
    [void]$sb.Append((Convert-Text $line.Substring($pos) $tally))
    return $sb.ToString()
}

# --------------------------------------------------------------------------
$files = @()
foreach ($p in $Path) {
    $files += Get-ChildItem -Path $p -File -ErrorAction SilentlyContinue
}
if (-not $files) { Write-Error "Файлы не найдены: $($Path -join ', ')"; exit 1 }

$totalReplaced = 0
$totalLines = 0

foreach ($file in $files) {
    $raw = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)

    # границы: только тело документа — от конца <style> (или начала <body>,
    # если стили внешние через <link>) до первого <script> ПОСЛЕ начала тела
    # (скрипты в <head> с defer границей не считаются)
    $lines = $raw -split "`n"
    $styleEnd = -1
    $bodyStart = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($styleEnd -lt 0 -and $lines[$i] -match '</style>') { $styleEnd = $i }
        if ($bodyStart -lt 0 -and $lines[$i] -match '<body') { $bodyStart = $i }
    }
    if ($styleEnd -lt 0 -and $bodyStart -lt 0) {
        Write-Warning "$($file.Name): не найден ни </style>, ни <body> — пропускаю (похоже, это не HTML-страница)"
        continue
    }
    # стартуем после </style>, если он есть (внутренние стили в <head>),
    # иначе — сразу после <body>
    $startAt = if ($styleEnd -ge 0) { $styleEnd + 1 } else { $bodyStart + 1 }
    $scriptStart = $lines.Count
    for ($i = $startAt; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '<script') { $scriptStart = $i; break }
    }

    $tally = @{}
    foreach ($rule in $rules) { $tally[$rule.name] = 0 }
    $changed = @()

    for ($i = $startAt; $i -lt $scriptStart; $i++) {
        $line = $lines[$i]
        if (-not $line) { continue }
        if ($line -match '<svg|<path\s|<polyline|<circle') { continue }

        $new = Convert-Line $line $tally
        if ($new -ne $line) {
            $lines[$i] = $new
            $changed += $i + 1
        }
    }

    $fileTotal = ($tally.Values | Measure-Object -Sum).Sum
    $totalReplaced += $fileTotal
    $totalLines += $changed.Count

    Write-Host ''
    Write-Host "── $($file.Name)" -ForegroundColor Cyan
    if ($fileTotal -eq 0) {
        Write-Host '   неразрывные пробелы уже проставлены, замен 0' -ForegroundColor DarkGray
        continue
    }
    foreach ($rule in $rules) {
        if ($tally[$rule.name] -gt 0) {
            Write-Host ("   {0,-26} {1}" -f $rule.name, $tally[$rule.name])
        }
    }
    Write-Host ("   ИТОГО {0} замен в {1} строках (строки {2})" -f $fileTotal, $changed.Count,
        (($changed | Select-Object -First 12) -join ', ') + $(if ($changed.Count -gt 12) { ', …' } else { '' }))

    if (-not $DryRun) {
        if (-not $NoBackup) {
            Copy-Item $file.FullName "$($file.FullName).bak" -Force
        }
        # UTF-8 без BOM и LF — как в исходниках, чтобы не словить
        # лишний diff на первой строке и не сломать Windows-конвенции
        [System.IO.File]::WriteAllText($file.FullName, ($lines -join "`n"),
            (New-Object System.Text.UTF8Encoding($false)))
        Write-Host '   записано' -ForegroundColor Green
    }
}

Write-Host ''
if ($DryRun) {
    Write-Host "ПРОБНЫЙ ПРОГОН (ничего не записано). Всего замен: $totalReplaced" -ForegroundColor Yellow
} else {
    Write-Host "Готово. Всего замен: $totalReplaced, строк затронуто: $totalLines. Копии: *.bak" -ForegroundColor Green
}
