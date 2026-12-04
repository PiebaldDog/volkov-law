# Статический сервер для локальной проверки лендинга (без установки чего-либо).
#   powershell -ExecutionPolicy Bypass -File tools/static-server.ps1
#   powershell -ExecutionPolicy Bypass -File tools/static-server.ps1 -Port 8771
# Запускать в фоне: powershell -WindowStyle Hidden -Command "Start-Process powershell -ArgumentList '...'"
# Минимальный статический HTTP-сервер для локальной проверки лендинга.
param(
  [string]$Root = (Split-Path -Parent $PSScriptRoot),
  [int]$Port = 8770
)

$mime = @{
  '.html' = 'text/html; charset=utf-8'
  '.css'  = 'text/css; charset=utf-8'
  '.js'   = 'application/javascript; charset=utf-8'
  '.svg'  = 'image/svg+xml'
  '.png'  = 'image/png'
  '.jpg'  = 'image/jpeg'
  '.jpeg' = 'image/jpeg'
  '.webp' = 'image/webp'
  '.woff2'= 'font/woff2'
  '.ico'  = 'image/x-icon'
}

$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $Port)
$listener.Start()
Write-Output "Serving $Root on http://localhost:$Port"

while ($true) {
  try {
    $client = $listener.AcceptTcpClient()
    $stream = $client.GetStream()
    $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::ASCII)

    $requestLine = $reader.ReadLine()
    if (-not $requestLine) { $client.Close(); continue }
    $target = ($requestLine -split ' ')[1]
    while ($reader.ReadLine() -ne '' ) {}

    $relative = (($target -split '\?')[0])
    $relative = [System.Uri]::UnescapeDataString($relative).TrimStart('/')

    # Каталог или корень -> отдаём index.html внутри него
    if ($relative -eq '' -or $relative.EndsWith('/')) { $relative = "$relative`index.html" }

    # Не выпускаем за пределы корня: /../ обслуживать нечего
    $filePath = [System.IO.Path]::GetFullPath((Join-Path $Root $relative))
    if (-not $filePath.StartsWith([System.IO.Path]::GetFullPath($Root), 'OrdinalIgnoreCase')) {
      $msg = '403 Forbidden'
      $head = "HTTP/1.1 403 Forbidden`r`nContent-Type: text/plain; charset=utf-8`r`nContent-Length: $($msg.Length)`r`nConnection: close`r`n`r`n"
      $hb = [System.Text.Encoding]::ASCII.GetBytes($head)
      $mb = [System.Text.Encoding]::UTF8.GetBytes($msg)
      $stream.Write($hb, 0, $hb.Length); $stream.Write($mb, 0, $mb.Length)
      $stream.Flush(); $client.Close(); continue
    }

    if (Test-Path -LiteralPath $filePath -PathType Leaf) {
      $bytes = [System.IO.File]::ReadAllBytes($filePath)
      $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
      $type = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { 'application/octet-stream' }
      $head = "HTTP/1.1 200 OK`r`nContent-Type: $type`r`nContent-Length: $($bytes.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
      $headBytes = [System.Text.Encoding]::ASCII.GetBytes($head)
      $stream.Write($headBytes, 0, $headBytes.Length)
      $stream.Write($bytes, 0, $bytes.Length)
    } else {
      $msg = "404 Not Found: $relative"
      $head = "HTTP/1.1 404 Not Found`r`nContent-Type: text/plain; charset=utf-8`r`nContent-Length: $($msg.Length)`r`nConnection: close`r`n`r`n"
      $headBytes = [System.Text.Encoding]::ASCII.GetBytes($head)
      $msgBytes = [System.Text.Encoding]::UTF8.GetBytes($msg)
      $stream.Write($headBytes, 0, $headBytes.Length)
      $stream.Write($msgBytes, 0, $msgBytes.Length)
    }

    $stream.Flush()
    $client.Close()
  } catch {
    Write-Output "Error: $($_.Exception.Message)"
  }
}
