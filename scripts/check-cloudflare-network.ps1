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

function Test-Port {
  param(
    [string]$HostName,
    [int]$Port,
    [bool]$Required = $true,
    [int]$TimeoutMilliseconds = 5000
  )

  $client = $null
  try {
    $client = [System.Net.Sockets.TcpClient]::new()
    $task = $client.ConnectAsync($HostName, $Port)
    $connected = $task.Wait($TimeoutMilliseconds) -and $client.Connected
    $detail = if ($connected) { "conexao TCP aberta" } else { "timeout apos $TimeoutMilliseconds ms" }
    Write-Check ("{0}:{1}" -f $HostName, $Port) $connected $detail
    if ($Required) { return $connected }
    return $true
  } catch {
    Write-Check ("{0}:{1}" -f $HostName, $Port) (-not $Required) $_.Exception.Message
    return -not $Required
  } finally {
    if ($client) { $client.Dispose() }
  }
}

$ok = $true

$ok = (Test-Port "api.cloudflare.com" 443 $true) -and $ok
$ok = (Test-Port "region1.v2.argotunnel.com" 7844 $true) -and $ok
$ok = (Test-Port "region2.v2.argotunnel.com" 7844 $true) -and $ok

if ($ok) {
  Write-Host "Rede OK para Cloudflare Tunnel."
  exit 0
}

Write-Error "Rede sem saida TCP 7844 para Cloudflare Tunnel. Libere outbound TCP 7844 para region1.v2.argotunnel.com e region2.v2.argotunnel.com, ou execute o tunnel em outra rede/VM com essa saida liberada."
exit 1
