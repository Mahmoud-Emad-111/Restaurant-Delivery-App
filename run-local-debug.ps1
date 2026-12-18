param(
  [string] $DeviceId = 'emulator-5554'
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$environmentFile = Join-Path $repositoryRoot '.env'

if (-not (Test-Path -LiteralPath $environmentFile)) {
  throw "Laravel .env file was not found at $environmentFile."
}

function Get-DotEnvValue([string] $name, [string] $defaultValue = '') {
  $line = Get-Content -LiteralPath $environmentFile |
    Where-Object { $_ -match "^$([regex]::Escape($name))=" } |
    Select-Object -First 1

  if ($null -eq $line) {
    return $defaultValue
  }

  return ($line -replace "^$([regex]::Escape($name))=", '').Trim().Trim('"')
}

$reverbAppKey = Get-DotEnvValue 'REVERB_APP_KEY'
if ([string]::IsNullOrWhiteSpace($reverbAppKey)) {
  throw 'REVERB_APP_KEY is missing from the Laravel .env file.'
}

$apiPort = Get-DotEnvValue 'APP_FORWARD_PORT' '8000'
$reverbPort = Get-DotEnvValue 'REVERB_FORWARD_PORT' '8080'
$apiBaseUrl = "http://10.0.2.2:$apiPort/api"

Set-Location -LiteralPath $PSScriptRoot
& flutter run -d $DeviceId `
  "--dart-define=API_BASE_URL=$apiBaseUrl" `
  '--dart-define=REVERB_HOST=10.0.2.2' `
  "--dart-define=REVERB_PORT=$reverbPort" `
  '--dart-define=REVERB_SCHEME=http' `
  '--dart-define=REVERB_ORIGIN=http://localhost' `
  "--dart-define=REVERB_APP_KEY=$reverbAppKey"

exit $LASTEXITCODE
