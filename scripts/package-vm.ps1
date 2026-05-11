param(
  [string]$OutputPath = ".deploy\fichas-vm-deploy.zip",
  [switch]$IncludeCloudflaredCredentials
)

$ErrorActionPreference = "Stop"

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$deployDir = Join-Path $root ".deploy"
$stage = Join-Path $deployDir "stage"
$zipPath = Join-Path $root $OutputPath

if (Test-Path $stage) {
  Remove-Item -LiteralPath $stage -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $stage | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $zipPath) | Out-Null

$excludeDirs = @(
  ".git",
  ".venv",
  ".deploy",
  ".mypy_cache",
  ".pytest_cache",
  "__pycache__",
  "data",
  "dist",
  "build",
  "htmlcov",
  "node_modules",
  "certs",
  "certbot"
)

$excludeFiles = @(
  ".env",
  "*.pyc",
  "*.pyo",
  "*.pyd",
  "*.log",
  "*.db",
  "*.sqlite"
)

Get-ChildItem -LiteralPath $root -Force | Where-Object {
  $name = $_.Name
  if ($excludeDirs -contains $name) { return $false }
  if ($name -eq ".cloudflared" -and -not $IncludeCloudflaredCredentials) { return $false }
  if ($name -eq ".secrets") { return $false }
  return $true
} | ForEach-Object {
  Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $stage $_.Name) -Recurse -Force
}

Get-ChildItem -LiteralPath $stage -Recurse -Force -File -ErrorAction SilentlyContinue |
  Where-Object {
    $fileName = $_.Name
    foreach ($pattern in $excludeFiles) {
      if ($fileName -like $pattern) { return $true }
    }
    return $false
  } |
  Remove-Item -Force

foreach ($dirName in $excludeDirs) {
  Get-ChildItem -LiteralPath $stage -Recurse -Force -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -eq $dirName } |
    Remove-Item -Recurse -Force
}

New-Item -ItemType Directory -Force -Path (Join-Path $stage "data\uploads") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $stage "data\exports") | Out-Null

if ($IncludeCloudflaredCredentials) {
  $cfDir = Join-Path $root ".cloudflared"
  if (-not (Test-Path (Join-Path $cfDir "config.yml"))) {
    throw "Credenciais/config do cloudflared nao encontradas em .cloudflared. Rode o login/criacao do tunnel antes de empacotar com credenciais."
  }
  Write-Host "Incluindo .cloudflared no pacote. Esse ZIP contem credenciais do tunnel; trate como segredo."
}

if (Test-Path $zipPath) {
  Remove-Item -LiteralPath $zipPath -Force
}

Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $zipPath -Force

$zip = Get-Item -LiteralPath $zipPath
Write-Host "Pacote criado: $($zip.FullName)"
Write-Host "Tamanho: $([math]::Round($zip.Length / 1MB, 2)) MB"
if ($IncludeCloudflaredCredentials) {
  Write-Host "ATENCAO: pacote contem credenciais do Cloudflare Tunnel."
}
