$ErrorActionPreference = "Stop"

$root = Resolve-Path (Join-Path $PSScriptRoot "..")
$venvPython = Join-Path $root ".venv\Scripts\python.exe"

if (-not (Test-Path $venvPython)) {
  & (Join-Path $PSScriptRoot "install-local.ps1")
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Push-Location (Join-Path $root "app")
try {
  & $venvPython -m pytest -q
  exit $LASTEXITCODE
}
finally {
  Pop-Location
}
