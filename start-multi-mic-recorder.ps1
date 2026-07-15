$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$startPort = 8765
$endPort = 8799
$listener = $null
$port = $null

for ($candidate = $startPort; $candidate -le $endPort; $candidate++) {
  try {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $candidate)
    $listener.Start()
    $port = $candidate
    break
  } catch {
    if ($listener -ne $null) {
      try { $listener.Stop() } catch {}
      $listener = $null
    }
  }
}

if ($listener -eq $null -or $port -eq $null) {
  Write-Host "Could not open a local port from $startPort to $endPort."
  Write-Host "Close other local server programs and try again."
  Read-Host "Press Enter to exit"
  exit 1
}

function Get-ContentType($path) {
  switch ([System.IO.Path]::GetExtension($path).ToLowerInvariant()) {
    ".html" { "text/html; charset=utf-8" }
    ".js" { "text/javascript; charset=utf-8" }
    ".css" { "text/css; charset=utf-8" }
    ".wav" { "audio/wav" }
    default { "application/octet-stream" }
  }
}

function Send-Response($client, $status, $contentType, [byte[]]$body) {
  $stream = $client.GetStream()
  $reason = if ($status -eq 200) { "OK" } elseif ($status -eq 404) { "Not Found" } else { "Error" }
  $headers = @(
    "HTTP/1.1 $status $reason",
    "Content-Type: $contentType",
    "Content-Length: $($body.Length)",
    "Connection: close",
    "Cache-Control: no-store",
    "",
    ""
  ) -join "`r`n"
  $headerBytes = [Text.Encoding]::ASCII.GetBytes($headers)
  $stream.Write($headerBytes, 0, $headerBytes.Length)
  $stream.Write($body, 0, $body.Length)
}

function Read-RequestBody($reader, $contentLength) {
  if ($contentLength -le 0) {
    return ""
  }

  $buffer = New-Object char[] $contentLength
  $read = 0
  while ($read -lt $contentLength) {
    $count = $reader.Read($buffer, $read, $contentLength - $read)
    if ($count -le 0) { break }
    $read += $count
  }
  if ($read -le 0) {
    return ""
  }
  return -join $buffer[0..($read - 1)]
}

function Write-RecorderSettings($body) {
  $settingsPath = Join-Path $root "filename-settings.txt"
  if ($body.StartsWith("data=")) {
    $body = $body.Substring(5).Replace("+", " ")
    $body = [Uri]::UnescapeDataString($body)
  }
  $encoding = [System.Text.UTF8Encoding]::new($false)
  [System.IO.File]::WriteAllText($settingsPath, $body, $encoding)
}

function Get-RequestedPath($requestLine) {
  if ([string]::IsNullOrWhiteSpace($requestLine)) {
    return "multi-mic-recorder.html"
  }

  $parts = $requestLine.Split(" ")
  if ($parts.Length -lt 2) {
    return "multi-mic-recorder.html"
  }

  $path = [Uri]::UnescapeDataString($parts[1].Split("?")[0].TrimStart("/"))
  if ([string]::IsNullOrWhiteSpace($path)) {
    return "multi-mic-recorder.html"
  }

  return $path
}

$url = "http://localhost:$port/multi-mic-recorder.html"
Write-Host ""
Write-Host "Multi microphone recorder is running:"
Write-Host $url
Write-Host "Keep this window open. Press Ctrl+C to stop."
Write-Host ""

try {
  Start-Process $url
} catch {
  Write-Host "Could not open the browser automatically. Copy this URL into Chrome or Edge:"
  Write-Host $url
}

try {
  while ($true) {
    $client = $listener.AcceptTcpClient()
    try {
      $stream = $client.GetStream()
      $reader = [System.IO.StreamReader]::new($stream, [Text.Encoding]::UTF8, $false, 1024, $true)
      $requestLine = $reader.ReadLine()
      $method = if ([string]::IsNullOrWhiteSpace($requestLine)) { "GET" } else { $requestLine.Split(" ")[0].ToUpperInvariant() }
      $contentLength = 0
      while ($true) {
        $line = $reader.ReadLine()
        if ($line -eq $null -or $line -eq "") { break }
        if ($line.StartsWith("Content-Length:", [System.StringComparison]::OrdinalIgnoreCase)) {
          [int]::TryParse($line.Substring(15).Trim(), [ref]$contentLength) | Out-Null
        }
      }

      $relativePath = Get-RequestedPath $requestLine

      if ($method -eq "POST" -and $relativePath -eq "api/save-filename-settings") {
        $body = Read-RequestBody $reader $contentLength
        Write-RecorderSettings $body
        Send-Response $client 200 "text/plain; charset=utf-8" ([Text.Encoding]::UTF8.GetBytes("OK"))
        continue
      }

      if ($method -ne "GET") {
        Send-Response $client 404 "text/plain; charset=utf-8" ([Text.Encoding]::UTF8.GetBytes("Not found"))
        continue
      }

      $fullPath = Join-Path $root $relativePath
      $resolvedRoot = [System.IO.Path]::GetFullPath($root)
      $resolvedPath = [System.IO.Path]::GetFullPath($fullPath)

      if (-not $resolvedPath.StartsWith($resolvedRoot, [System.StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $resolvedPath -PathType Leaf)) {
        Send-Response $client 404 "text/plain; charset=utf-8" ([Text.Encoding]::UTF8.GetBytes("Not found"))
      } else {
        $bytes = [System.IO.File]::ReadAllBytes($resolvedPath)
        Send-Response $client 200 (Get-ContentType $resolvedPath) $bytes
      }
    } catch {
      try {
        Send-Response $client 500 "text/plain; charset=utf-8" ([Text.Encoding]::UTF8.GetBytes($_.Exception.Message))
      } catch {}
    } finally {
      $client.Close()
    }
  }
} finally {
  if ($listener -ne $null) {
    $listener.Stop()
  }
}
