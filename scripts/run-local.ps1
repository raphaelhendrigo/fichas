param(
  [switch]$NoDockerDb,
  [int]$Port = 8080
)

$ErrorActionPreference = "Stop"

$root = Resolve-Path (Join-Path $PSScriptRoot "..")
$python = Join-Path $root ".venv\Scripts\python.exe"

& (Join-Path $PSScriptRoot "install-local.ps1")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if (-not $NoDockerDb) {
  Write-Host "Subindo somente o PostgreSQL via Docker Compose..."
  & docker compose -f (Join-Path $root "docker-compose.yml") -f (Join-Path $root "docker-compose.dev.yml") up -d db
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  $env:DATABASE_URL = "postgresql+psycopg://fichas:fichas@localhost:5432/fichas"
} elseif (-not $env:DATABASE_URL) {
  throw "Defina DATABASE_URL ou rode sem -NoDockerDb para usar o Postgres do Compose."
}

if (-not $env:SECRET_KEY) { $env:SECRET_KEY = "dev-local-secret-change-me" }
if (-not $env:APP_BASE_PATH) { $env:APP_BASE_PATH = "/fichas" }
$env:PORT = [string]$Port
$env:LOCAL_STORAGE_PATH = Join-Path $root "data\uploads"

Push-Location (Join-Path $root "app")
try {
  & $python -m alembic upgrade head
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  & $python scripts\seed_admin_and_templates.py
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  Write-Host ("Aplicacao local em http://localhost:{0}{1}" -f $Port, $env:APP_BASE_PATH)
  & $python -m uvicorn fichas.main:app --host 0.0.0.0 --port $Port --reload
  exit $LASTEXITCODE
}
finally {
  Pop-Location
}
