$ErrorActionPreference = "Continue"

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

function Get-EnvValue {
  param(
    [string]$Name,
    [string]$Default = ""
  )

  if (Test-Path ".env") {
    $line = Get-Content ".env" | Where-Object { $_ -match ("^\s*{0}=" -f [regex]::Escape($Name)) } | Select-Object -First 1
    if ($line -match "^\s*[^=]+=(.*)$") {
      return $matches[1].Trim()
    }
  }
  return $Default
}

function Test-CommandVersion {
  param(
    [string]$Name,
    [scriptblock]$VersionCommand,
    [bool]$Required = $true
  )

  if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
    Write-Check $Name (-not $Required) "nao encontrado"
    return -not $Required
  }

  try {
    $version = & $VersionCommand 2>$null | Select-Object -First 1
    Write-Check $Name $true ($version -join " ")
    return $true
  } catch {
    Write-Check $Name (-not $Required) "encontrado, mas versao nao pode ser lida"
    return -not $Required
  }
}

function Test-Port {
  param([int]$Port)

  if ($Port -le 0) { return }
  try {
    $listeners = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    if ($listeners) {
      $pids = ($listeners | Select-Object -ExpandProperty OwningProcess -Unique) -join ","
      Write-Check ("porta {0}" -f $Port) $true ("em uso por PID(s) {0}; normal se o projeto ja estiver rodando" -f $pids)
    } else {
      Write-Check ("porta {0}" -f $Port) $true "livre"
    }
  } catch {
    Write-Check ("porta {0}" -f $Port) $true "nao foi possivel consultar"
  }
}

$ok = $true

$ok = (Test-CommandVersion "docker" { docker --version }) -and $ok
if (Get-Command docker -ErrorAction SilentlyContinue) {
  try {
    $composeVersion = docker compose version
    Write-Check "docker compose" $true ($composeVersion -join " ")
  } catch {
    Write-Check "docker compose" $false "nao respondeu"
    $ok = $false
  }
}

$ok = (Test-CommandVersion "python" { python --version }) -and $ok
$ok = (Test-CommandVersion "py" { py --version }) -and $ok
$ok = (Test-CommandVersion "uv" { uv --version }) -and $ok
$ok = (Test-CommandVersion "git" { git --version }) -and $ok

Test-CommandVersion "node" { node --version } $false | Out-Null
Test-CommandVersion "npm" { npm --version } $false | Out-Null
Test-CommandVersion "pnpm" { pnpm --version } $false | Out-Null
Test-CommandVersion "yarn" { yarn --version } $false | Out-Null

if (Test-Path ".env") {
  Write-Check ".env" $true "existe"
} else {
  Write-Check ".env" $true "nao existe; docker compose usa defaults, e scripts/up.ps1 pode criar a partir de .env.example"
}
Write-Check ".env.example" (Test-Path ".env.example")

$dirs = @("data", "data\uploads", "data\exports")
foreach ($dir in $dirs) {
  if (-not (Test-Path $dir)) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Write-Check $dir $true "criado"
  } else {
    Write-Check $dir $true "existe"
  }
}

$ports = @(
  [int](Get-EnvValue "NGINX_HTTP_PORT" "80"),
  [int](Get-EnvValue "NGINX_HTTPS_PORT" "443"),
  [int](Get-EnvValue "PORT" "8080"),
  [int](Get-EnvValue "POSTGRES_PORT" "5432")
) | Select-Object -Unique
foreach ($port in $ports) {
  Test-Port $port
}

try {
  docker info *> $null
  Write-Check "Docker daemon" ($LASTEXITCODE -eq 0) "acessivel"
  if ($LASTEXITCODE -ne 0) { $ok = $false }
} catch {
  Write-Check "Docker daemon" $false "Docker Desktop nao respondeu"
  $ok = $false
}

if ($ok) {
  Write-Host "Ambiente basico OK para Fichas TCM-SP."
  exit 0
}

Write-Error "Ambiente com pendencias. Veja os itens ERRO acima."
exit 1
