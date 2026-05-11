param(
  [switch]$Dev,
  [switch]$Tunnel
)

if (-not (Test-Path ".env")) {
  Copy-Item ".env.example" ".env"
  Write-Host "Arquivo .env criado a partir de .env.example. Ajuste SECRET_KEY e ADMIN_SEED_PASSWORD quando necessario."
}

$files = @("docker-compose.yml")
if ($Dev) { $files += "docker-compose.dev.yml" }
if ($Tunnel) { $files += "docker-compose.tunnel.yml" }

$args = @("compose")
foreach ($file in $files) { $args += @("-f", $file) }
$args += @("up", "-d", "--build")

& docker @args
exit $LASTEXITCODE
