$ErrorActionPreference = "Stop"

function Test-Admin {
  $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $principal = [Security.Principal.WindowsPrincipal]::new($identity)
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-Admin)) {
  throw "Execute este script em um PowerShell aberto como Administrador."
}

$rules = @(
  @{
    Name = "Fichas TCM Cloudflare Tunnel TCP 7844 Out"
    Protocol = "TCP"
  },
  @{
    Name = "Fichas TCM Cloudflare Tunnel UDP 7844 Out"
    Protocol = "UDP"
  }
)

foreach ($rule in $rules) {
  $existing = Get-NetFirewallRule -DisplayName $rule.Name -ErrorAction SilentlyContinue
  if ($existing) {
    Set-NetFirewallRule -DisplayName $rule.Name -Enabled True -Direction Outbound -Action Allow -Profile Any
    Write-Host "Regra atualizada: $($rule.Name)"
  } else {
    New-NetFirewallRule `
      -DisplayName $rule.Name `
      -Direction Outbound `
      -Action Allow `
      -Protocol $rule.Protocol `
      -RemotePort 7844 `
      -Profile Any | Out-Null
    Write-Host "Regra criada: $($rule.Name)"
  }
}

Write-Host "Regras locais criadas. Agora rode: .\scripts\check-cloudflare-network.ps1"
