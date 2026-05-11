param(
  [string]$PythonVersion = "3.12"
)

$ErrorActionPreference = "Stop"

$root = Resolve-Path (Join-Path $PSScriptRoot "..")
$venvPython = Join-Path $root ".venv\Scripts\python.exe"

$venvOk = $false
if (Test-Path $venvPython) {
  & $venvPython --version *> $null
  $venvOk = ($LASTEXITCODE -eq 0)
}

if (-not $venvOk) {
  Write-Host "Criando .venv com Python $PythonVersion..."
  & py "-$PythonVersion" -m venv --clear (Join-Path $root ".venv")
}

Write-Host "Instalando dependencias travadas..."
& uv pip install --python $venvPython -r (Join-Path $root "app\requirements.lock")
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Instalando pacote local em modo editavel..."
& uv pip install --python $venvPython --no-deps -e (Join-Path $root "app")
exit $LASTEXITCODE
