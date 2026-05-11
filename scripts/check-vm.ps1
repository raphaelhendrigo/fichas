param(
  [string]$VmHost = "10.20.1.214"
)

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

function Test-Tcp {
  param(
    [string]$HostName,
    [int]$Port,
    [int]$TimeoutMilliseconds = 5000
  )

  $client = $null
  try {
    $client = [System.Net.Sockets.TcpClient]::new()
    $task = $client.ConnectAsync($HostName, $Port)
    $ok = $task.Wait($TimeoutMilliseconds) -and $client.Connected
    $detail = if ($ok) { "conexao TCP aberta" } else { "timeout apos $TimeoutMilliseconds ms" }
    Write-Check ("{0}:{1}" -f $HostName, $Port) $ok $detail
    return $ok
  } catch {
    Write-Check ("{0}:{1}" -f $HostName, $Port) $false $_.Exception.Message
    return $false
  } finally {
    if ($client) { $client.Dispose() }
  }
}

$ok = $true
$ok = (Test-Tcp $VmHost 3389) -and $ok
Test-Tcp $VmHost 22 | Out-Null

if ($ok) {
  Write-Host "VM alcancavel por RDP. Use mstsc /v:$VmHost para implantar por interface remota."
  exit 0
}

Write-Error "VM nao esta alcancavel por RDP a partir desta maquina."
exit 1
