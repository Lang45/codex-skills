[CmdletBinding()]
param(
  [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$codexHome = if ($env:CODEX_HOME) {
  $env:CODEX_HOME
} else {
  Join-Path $env:USERPROFILE '.codex'
}

$configPath = Join-Path $codexHome 'config.toml'
if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
  throw "Codex config.toml was not found at '$configPath'."
}

$text = [System.IO.File]::ReadAllText($configPath)
$newline = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }

$providerMatches = [regex]::Matches($text, '(?m)^\s*model_provider\s*=\s*"([^"]+)"\s*$')
if ($providerMatches.Count -gt 1) {
  throw 'Multiple top-level model_provider keys were found. Resolve the duplicate manually; no changes were made.'
}
if ($providerMatches.Count -eq 1 -and $providerMatches[0].Groups[1].Value -ne 'openai_http') {
  throw "An existing model_provider is '$($providerMatches[0].Groups[1].Value)'. The script will not replace it automatically."
}

$providerBlockPattern = '(?ms)^\[model_providers\.openai_http\]\s*$.*?(?=^\[|\z)'
$providerBlockMatches = [regex]::Matches($text, $providerBlockPattern)
if ($providerBlockMatches.Count -gt 1) {
  throw 'Multiple [model_providers.openai_http] tables were found. Resolve the duplicate manually; no changes were made.'
}

$requiredLines = @(
  'wire_api\s*=\s*"responses"',
  'requires_openai_auth\s*=\s*true',
  'supports_websockets\s*=\s*false'
)
if ($providerBlockMatches.Count -eq 1) {
  $block = $providerBlockMatches[0].Value
  foreach ($requiredLine in $requiredLines) {
    if ($block -notmatch $requiredLine) {
      throw 'An existing openai_http provider is incompatible with the required HTTP fallback. No changes were made.'
    }
  }
}

$updatedText = $text
if ($providerMatches.Count -eq 0) {
  $topLevelLine = 'model_provider = "openai_http"' + $newline + $newline
  $firstTable = [regex]::Match($updatedText, '(?m)^\s*\[')
  if ($firstTable.Success) {
    $updatedText = $updatedText.Insert($firstTable.Index, $topLevelLine)
  } else {
    $updatedText = $topLevelLine + $updatedText
  }
}

if ($providerBlockMatches.Count -eq 0) {
  $providerBlock = @(
    '',
    '[model_providers.openai_http]',
    'name = "OpenAI HTTP"',
    'wire_api = "responses"',
    'requires_openai_auth = true',
    'supports_websockets = false'
  ) -join $newline
  if (-not $updatedText.EndsWith($newline)) {
    $updatedText += $newline
  }
  $updatedText += $providerBlock + $newline
}

if ($updatedText -eq $text) {
  Write-Output "HTTP fallback is already configured in $configPath."
  exit 0
}

Write-Output "Config: $configPath"
Write-Output 'Planned changes: select openai_http and disable Responses WebSocket transport.'

if ($DryRun) {
  Write-Output 'Dry run only; no files were changed.'
  exit 0
}

$backupPath = "$configPath.backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
Copy-Item -LiteralPath $configPath -Destination $backupPath -ErrorAction Stop

$tempPath = Join-Path (Split-Path -Parent $configPath) ('.config.toml.tmp-' + [guid]::NewGuid().ToString('N'))
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try {
  [System.IO.File]::WriteAllText($tempPath, $updatedText, $utf8NoBom)
  try {
    [System.IO.File]::Replace($tempPath, $configPath, $null)
  } catch {
    Move-Item -LiteralPath $tempPath -Destination $configPath -Force
  }
} finally {
  if (Test-Path -LiteralPath $tempPath) {
    Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
  }
}

Write-Output "Updated: $configPath"
Write-Output "Backup: $backupPath"
Write-Output 'Restart Codex and create a new task before judging the transport change.'

