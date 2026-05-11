$ErrorActionPreference = "Continue"

function Import-DotEnv {
  param([string]$Path = ".env")
  if (-not (Test-Path $Path)) { return }
  Get-Content $Path | ForEach-Object {
    if ($_ -match '^\s*#') { return }
    if ($_ -match '^\s*([^=]+)=(.*)$') {
      $name = $matches[1].Trim()
      $value = $matches[2].Trim()
      $current = [Environment]::GetEnvironmentVariable($name, "Process")
      if ($name -and [string]::IsNullOrWhiteSpace($current)) {
        [Environment]::SetEnvironmentVariable($name, $value, "Process")
      }
    }
  }
}

function Write-Check {
  param(
    [string]$Name,
    [bool]$Ok,
    [string]$Detail = ""
  )

  $status = if ($Ok) { "OK" } else { "ERRO" }
  if ($Detail) {
    Write-Host ("[{0}] {1}: {2}" -f $status, $Name, $Detail)
  } else {
    Write-Host ("[{0}] {1}" -f $status, $Name)
  }
}

function Get-CloudflareErrorMessage {
  param([System.Management.Automation.ErrorRecord]$ErrorRecord)

  try {
    $stream = $ErrorRecord.Exception.Response.GetResponseStream()
    if ($stream) {
      $reader = New-Object IO.StreamReader($stream)
      $body = $reader.ReadToEnd()
      if ($body) { return $body }
    }
  } catch {}

  return $ErrorRecord.Exception.Message
}

function Test-CloudflareGet {
  param(
    [string]$Name,
    [string]$Uri,
    [hashtable]$Headers
  )

  try {
    $response = Invoke-RestMethod -Method Get -Uri $Uri -Headers $Headers -TimeoutSec 30
    Write-Check $Name ([bool]$response.success)
    return [bool]$response.success
  } catch {
    Write-Check $Name $false (Get-CloudflareErrorMessage $_)
    return $false
  }
}

Import-DotEnv

$tokenPath = ".secrets\cloudflare_api_token.txt"
if (-not (Test-Path $tokenPath)) {
  Write-Check "cloudflare_api_token.txt" $false "arquivo nao encontrado"
  exit 1
}

$token = (Get-Content $tokenPath -Raw).Trim()
if ([string]::IsNullOrWhiteSpace($token)) {
  Write-Check "cloudflare_api_token.txt" $false "arquivo vazio"
  exit 1
}

if ($token -match '^[0-9a-fA-F]{32}$') {
  Write-Check "cloudflare_api_token.txt" $false "parece ser ID do token, nao segredo"
  exit 1
}

$required = @("CLOUDFLARE_ACCOUNT_ID", "CLOUDFLARE_ZONE_ID", "CLOUDFLARE_ZONE_NAME", "CLOUDFLARE_RECORD_NAME")
$missing = @()
foreach ($name in $required) {
  if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name, "Process"))) {
    $missing += $name
  }
}

if ($missing.Count -gt 0) {
  Write-Check "variaveis Cloudflare" $false ("faltando: {0}" -f ($missing -join ", "))
  exit 1
}

$headers = @{ Authorization = "Bearer $token" }
$base = "https://api.cloudflare.com/client/v4"
$ok = $true

try {
  $accountResponse = Invoke-RestMethod -Method Get -Uri "$base/accounts/$env:CLOUDFLARE_ACCOUNT_ID/tokens/verify" -Headers $headers -TimeoutSec 30
  $accountVerify = [bool]$accountResponse.success
} catch {
  $accountVerify = $false
}

if ($accountVerify) {
  Write-Check "autenticacao Cloudflare" $true "token de conta"
} else {
  try {
    $userResponse = Invoke-RestMethod -Method Get -Uri "$base/user/tokens/verify" -Headers $headers -TimeoutSec 30
    $userVerify = [bool]$userResponse.success
  } catch {
    $userVerify = $false
  }

  if ($userVerify) {
    Write-Check "autenticacao Cloudflare" $true "token de usuario"
  } else {
    Write-Check "autenticacao Cloudflare" $false "token nao validado como token de conta nem de usuario"
    $ok = $false
  }
}

$ok = (Test-CloudflareGet "DNS records da zona" "$base/zones/$env:CLOUDFLARE_ZONE_ID/dns_records?per_page=1" $headers) -and $ok
$ok = (Test-CloudflareGet "Cloudflare Tunnel da conta" "$base/accounts/$env:CLOUDFLARE_ACCOUNT_ID/cfd_tunnel?per_page=1" $headers) -and $ok

if ($ok) {
  Write-Host "Token Cloudflare OK para publicar www."
  exit 0
}

Write-Error "Token Cloudflare sem as permissoes necessarias para publicacao."
exit 1
