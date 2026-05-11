param(
  [switch]$NoTunnel,
  [switch]$SkipBuild
)

$ErrorActionPreference = "Stop"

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

if (-not (Test-Path ".env") -and (Test-Path ".env.example")) {
  Copy-Item ".env.example" ".env"
  Write-Host "Arquivo .env criado a partir de .env.example. Ajuste SECRET_KEY e ADMIN_SEED_PASSWORD quando necessario."
}

Import-DotEnv

if (-not $env:CLOUDFLARE_API_TOKEN -and (Test-Path ".secrets\cloudflare_api_token.txt")) {
  $token = (Get-Content ".secrets\cloudflare_api_token.txt" -Raw).Trim()
  if ($token -match '^[0-9a-fA-F]{32}$') {
    throw ".secrets\cloudflare_api_token.txt parece conter o ID do token, nao o segredo do token. Rode scripts\set-cloudflare-token.ps1 e cole o valor secreto exibido ao criar/regenerar o token."
  }
  [Environment]::SetEnvironmentVariable("CLOUDFLARE_API_TOKEN", $token, "Process")
}

$files = @("docker-compose.yml", "docker-compose.www.yml")
if (-not $NoTunnel) {
  $tokenLooksValid = $false
  if (Test-Path ".secrets\tunnel_token.txt") {
    $tokenLength = (Get-Item ".secrets\tunnel_token.txt").Length
    $tokenLooksValid = $tokenLength -gt 100
  }

  $localTunnelConfigLooksValid = (Test-Path ".cloudflared\config.yml") -and (Get-ChildItem ".cloudflared" -Filter "*.json" -ErrorAction SilentlyContinue | Select-Object -First 1)

  if ((-not $tokenLooksValid) -and (-not $localTunnelConfigLooksValid)) {
    $required = @("CLOUDFLARE_API_TOKEN", "CLOUDFLARE_ACCOUNT_ID", "CLOUDFLARE_ZONE_ID", "CLOUDFLARE_RECORD_NAME")
    $missing = @()
    foreach ($name in $required) {
      if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name, "Process"))) {
        $missing += $name
      }
    }

    if ($missing.Count -eq 0) {
      Write-Host "Token do tunnel ausente/invalido. Gerando novo token e configurando rota Cloudflare..."
      & (Join-Path $PSScriptRoot "tunnel_cloudflare.ps1")
      if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    } else {
      throw "Token do Cloudflare Tunnel ausente/invalido. Variaveis faltando: $($missing -join ', '). Rode scripts\set-cloudflare-token.ps1 para gravar o API token em .secrets\cloudflare_api_token.txt."
    }
  }
  $files += "docker-compose.tunnel.yml"
}

$args = @("compose")
foreach ($file in $files) { $args += @("-f", $file) }
$args += "up"
if (-not $SkipBuild) { $args += "--build" }
$args += "-d"

& docker @args
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if (-not $NoTunnel) {
  Start-Sleep -Seconds 8
  $psArgs = @("compose")
  foreach ($file in $files) { $psArgs += @("-f", $file) }
  $runningId = & docker @($psArgs + @("ps", "--status", "running", "cloudflared", "-q"))
  if (-not $runningId) {
    Write-Host "Cloudflare Tunnel nao ficou em execucao. Ultimos logs:"
    & docker @($psArgs + @("logs", "cloudflared", "--tail", "40"))
    & docker @($psArgs + @("stop", "cloudflared")) | Out-Null
    Write-Error "Publicacao externa nao concluida. Verifique se .secrets\tunnel_token.txt contem um token valido do Cloudflare Tunnel."
    exit 1
  }
}

Write-Host "Publicacao solicitada para: https://www.raphaelhendrigo.com.br/"
Write-Host "Validacao local: http://localhost/"
Write-Host "Status: docker compose -f docker-compose.yml -f docker-compose.www.yml -f docker-compose.tunnel.yml ps"
