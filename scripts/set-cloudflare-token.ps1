param(
  [switch]$SkipVerify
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

function Test-CloudflareToken {
  param(
    [string]$Token,
    [string]$AccountId,
    [string]$ZoneId
  )

  $headers = @{ Authorization = "Bearer $Token" }
  $base = "https://api.cloudflare.com/client/v4"
  $uris = @()
  if (-not [string]::IsNullOrWhiteSpace($AccountId)) {
    $uris += "$base/accounts/$AccountId/tokens/verify"
  }
  $uris += "$base/user/tokens/verify"

  foreach ($uri in $uris) {
    try {
      $verify = Invoke-RestMethod -Method Get -Uri $uri -Headers $headers
      if ($verify.success) {
        $checks = @()
        if (-not [string]::IsNullOrWhiteSpace($ZoneId)) {
          $checks += @{
            name = "DNS da zona"
            uri = "$base/zones/$ZoneId/dns_records?per_page=1"
          }
        }
        if (-not [string]::IsNullOrWhiteSpace($AccountId)) {
          $checks += @{
            name = "Cloudflare Tunnel da conta"
            uri = "$base/accounts/$AccountId/cfd_tunnel?per_page=1"
          }
        }

        foreach ($check in $checks) {
          try {
            $resp = Invoke-RestMethod -Method Get -Uri $check.uri -Headers $headers
            if (-not $resp.success) { return $false }
          } catch {
            Write-Host "Token autenticou, mas falhou na permissao: $($check.name)."
            return $false
          }
        }

        return $true
      }
    } catch {
      # Tenta o proximo endpoint antes de falhar.
    }
  }

  return $false
}

Import-DotEnv

New-Item -ItemType Directory -Force -Path ".secrets" | Out-Null

$secure = Read-Host "Cole o valor SECRETO do Cloudflare API Token (nao cole o ID/resumo do token)" -AsSecureString
$plain = [System.Net.NetworkCredential]::new("", $secure).Password

if ([string]::IsNullOrWhiteSpace($plain)) {
  throw "Token vazio. Nada foi salvo."
}

$plain = $plain.Trim()

if ($plain -match '^[0-9a-fA-F]{32}$') {
  throw "O valor informado parece ser o ID do token, nao o segredo do token. No Cloudflare, crie/regere o token e copie o valor exibido uma unica vez."
}

if (-not $SkipVerify) {
  $valid = Test-CloudflareToken -Token $plain -AccountId $env:CLOUDFLARE_ACCOUNT_ID -ZoneId $env:CLOUDFLARE_ZONE_ID
  if (-not $valid) {
    throw "Token nao tem as permissoes necessarias. Nada foi salvo. Use um token com DNS Read/Write para a zona e Cloudflare Tunnel Write para a conta."
  }
}

$plain | Set-Content -Path ".secrets\cloudflare_api_token.txt" -NoNewline -Encoding ascii

Write-Host "Token salvo em .secrets\cloudflare_api_token.txt"
Write-Host "Agora rode: .\scripts\publish-www.ps1"
