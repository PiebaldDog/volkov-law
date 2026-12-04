<#
    СОЗДАНИЕ НОВОГО ЛЕНДИНГА ИЗ БИБЛИОТЕКИ
    ============================================================================
    Кладёт в новую папку всё нужное, чтобы не собирать блоки заново:
      • копию библиотечных блоков (модалка, меню, инструменты, шрифты);
      • AGENTS.md внутрь папки — чтобы следующая сессия в этом проекте
        сразу знала, что готовое уже есть, и не изобретала заново;
      • заготовку index.html и автопроверку.

    ЗАПУСК (из папки Zerocoder):
        powershell -ExecutionPolicy Bypass -File _lib\tools\new-project.ps1 -Name Фотограф
        powershell -ExecutionPolicy Bypass -File _lib\tools\new-project.ps1 -Name Курсы -Port 8767
        powershell ... -Name Курсы -NoCopy      # только папка и AGENTS.md

    ПОСЛЕ СОЗДАНИЯ:
        1. Открыть новую папку как рабочую директорию в OpenCode.
        2. Прогнать _check.html через static-server.ps1 — должно быть
           «ВСЕ ПРОШЛИ» ещё до написания контента.
        3. Дальше — по _lib\CHECKLIST.md.

    ВАЖНО: файл в UTF-8 с BOM (иначе кириллица в сообщениях рассыплется).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string] $Name,

    [switch] $NoCopy,     # не копировать библиотеку (ссылка на общую)
    [switch] $NoChdir     # не делать новую папку рабочей
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$lib     = Split-Path -Parent (Split-Path -Parent $PSCommandPath)   # ...\_lib
$root    = Split-Path -Parent $lib                                  # ...\Zerocoder
$project = Join-Path $root ("Site_" + ($Name -replace '[^\w\-А-Яа-яЁё ]','' -replace '\s+','_'))

if (Test-Path $project) {
    Write-Error "Папка уже существует: $project"
    exit 1
}

Write-Host ''
Write-Host "Новый проект: $project" -ForegroundColor Cyan
Write-Host ''

New-Item -ItemType Directory -Path $project -Force | Out-Null
$utf8 = New-Object System.Text.UTF8Encoding($false)
$utf8bom = New-Object System.Text.UTF8Encoding($true)

function Copy-Tree($from, $to) {
    if (-not (Test-Path $from)) { Write-Warning "нет $from — пропускаю"; return }
    New-Item -ItemType Directory -Path $to -Force | Out-Null
    Copy-Item -Path (Join-Path $from '*') -Destination $to -Recurse -Force
}

if (-not $NoCopy) {
    Write-Host 'Копирую блоки:' -ForegroundColor Gray
    foreach ($d in @('lead-modal', 'mobile-nav', 'tools')) {
        Copy-Tree (Join-Path $lib $d) (Join-Path $project $d)
        Write-Host ("   {0,-14} -> {1}" -f $d, $d)
    }
    Copy-Tree (Join-Path $lib 'assets') (Join-Path $project 'assets')
    Write-Host ("   {0,-14} -> {1}  ({2} файлов шрифтов)" -f 'assets',
        'assets', (Get-ChildItem (Join-Path $project 'assets\fonts') -File -ErrorAction SilentlyContinue).Count)

    foreach ($f in @('template\index.html', 'template\_check.html')) {
        Copy-Item (Join-Path $lib $f) (Join-Path $project (Split-Path $f -Leaf)) -Force
        Write-Host ("   {0,-14} -> {1}" -f (Split-Path $f -Leaf), (Split-Path $f -Leaf))
    }

    # Стенд лежит в _lib\template\ и подключает блоки как ../lead-modal/...
    # В корне проекта ../ уводит наружу. Работать бы и так стало (браузер
    # схлопывает ../ до отправки запроса), но путь остаётся неверным и
    # сломается, если страницу положат в подпапку. Поэтому убираем префикс.
    $seed = Join-Path $project 'index.html'
    $seedTxt = [System.IO.File]::ReadAllText($seed, [System.Text.Encoding]::UTF8)
    $fixed = $seedTxt -replace '="\.\./', '="'
    if ($fixed -ne $seedTxt) {
        [System.IO.File]::WriteAllText($seed, $fixed, $utf8)
        Write-Host ("   {0,-14} -> убраны префиксы ../ из ссылок на блоки" -f 'index.html')
    }

    # Документация: нужна и в проекте, чтобы лежала рядом с кодом
    Copy-Item (Join-Path $lib 'README.md')   (Join-Path $project '_lib-README.md') -Force
    Copy-Item (Join-Path $lib 'CHECKLIST.md')(Join-Path $project 'CHECKLIST.md') -Force
    Write-Host ("   {0,-14} -> _lib-README.md, CHECKLIST.md" -f 'документация')
} else {
    Write-Host 'Копирование пропущено (-NoCopy)' -ForegroundColor Yellow
}

# AGENTS.md внутрь проекта: родительский Zerocoder\AGENTS.md подхватывается
# не во всех случаях, а этот файл гарантирован.
Copy-Item (Join-Path $root 'AGENTS.md') (Join-Path $project 'AGENTS.md') -Force
Write-Host ("   {0,-14} -> AGENTS.md (гарантирует подхват инструкций)" -f 'инструкции')

# .gitignore на будущее: Git на этой машине не установлен, но файлы
# засорять не стоит, когда появится
$gitignore = @"
*.bak
*.log
.DS_Store
Thumbs.db
"@
[System.IO.File]::WriteAllText((Join-Path $project '.gitignore'), $gitignore, $utf8)

Write-Host ''
Write-Host 'Готово. Что делать дальше:' -ForegroundColor Green
Write-Host ''
Write-Host "  1. Открыть папку как рабочую директорию:"
Write-Host "       $project" -ForegroundColor White
Write-Host ''
Write-Host '  2. Поднять сервер и прогнать автопроверку:'
Write-Host "       powershell -ExecutionPolicy Bypass -File .\_lib\tools\static-server.ps1 -Root . -Port 8765" -ForegroundColor White
Write-Host "       затем  http://localhost:8765/_check.html" -ForegroundColor White
Write-Host ''
Write-Host '  3. Заполнить index.html: тексты, ссылки, фото, реквизиты.'
Write-Host '     В ссылке на форму — https://forms.yandex.ru/u/ХЭШ/?iframe=1'
Write-Host ''
Write-Host '  4. Неразрывные пробелы — ПОСЛЕ того, как написан весь текст:'
Write-Host "       powershell -ExecutionPolicy Bypass -File .\_lib\tools\nbsp-fix.ps1 -Path .\index.html -DryRun" -ForegroundColor White
Write-Host ''
Write-Host '  5. Перед публикацией — CHECKLIST.md' -ForegroundColor White

if (-not $NoChdir) {
    Write-Host ''
    Write-Host ("Проект: {0}" -f $project) -ForegroundColor Cyan
}