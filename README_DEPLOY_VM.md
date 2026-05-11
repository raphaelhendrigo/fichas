# Deploy em VM

Este documento descreve a publicacao do projeto Fichas/TCM em uma VM, preservando o mesmo Docker Compose usado localmente.

## Quando usar VM

Use VM quando a maquina de trabalho nao consegue estabelecer Cloudflare Tunnel por bloqueio de rede/firewall. Nesta maquina, o app local funciona, o DNS/tunnel foram criados, mas a saida TCP `7844` para Cloudflare Tunnel esta bloqueada.

## VM conhecida

```text
WKS-RAMON: 10.20.1.214
RDP: 3389
SSH: 22 nao respondeu no teste local
```

Valide a partir da raiz do repo:

```powershell
.\scripts\check-vm.ps1
```

## Pre-requisitos na VM

- Docker Desktop, Docker Engine ou Docker + Compose equivalente.
- Saida para internet.
- Saida TCP `7844` para `region1.v2.argotunnel.com` e `region2.v2.argotunnel.com`.
- Opcionalmente UDP `7844` se quiser usar QUIC. O Compose atual usa `http2`, portanto TCP `7844` e suficiente.

Na VM, depois de descompactar o projeto:

```powershell
.\scripts\check-env.ps1
.\scripts\check-cloudflare-network.ps1
```

## Gerar pacote para a VM

Pacote sem credenciais Cloudflare:

```powershell
.\scripts\package-vm.ps1
```

Pacote com credenciais locais do Cloudflare Tunnel ja criado:

```powershell
.\scripts\package-vm.ps1 -IncludeCloudflaredCredentials
```

O pacote e criado em:

```text
.deploy\fichas-vm-deploy.zip
```

Nesta maquina tambem foi gerado o pacote com credenciais do tunnel:

```text
.deploy\fichas-vm-deploy-com-cloudflared.zip
```

Atencao: quando criado com `-IncludeCloudflaredCredentials`, o ZIP contem `.cloudflared/config.yml` e credenciais do tunnel. Trate esse arquivo como segredo e nao envie para repositorio, e-mail aberto ou pasta publica.

## Implantar por RDP

1. Abrir a VM:

```powershell
mstsc /v:10.20.1.214
```

2. Copiar `.deploy\fichas-vm-deploy.zip` para a VM.

Se a intencao for reaproveitar o tunnel `raphaelhendrigo-fichas` ja criado, copie o pacote:

```text
.deploy\fichas-vm-deploy-com-cloudflared.zip
```

3. Descompactar em uma pasta, por exemplo:

```powershell
C:\Fichas
```

4. Na VM, abrir PowerShell na pasta do projeto:

```powershell
cd C:\Fichas
```

5. Criar `.env` a partir do exemplo se ainda nao existir:

```powershell
Copy-Item .env.example .env
```

6. Ajustar `.env` para producao/VM:

```text
APP_BASE_PATH=
SERVER_NAME=www.raphaelhendrigo.com.br
COOKIE_SECURE=true
SECRET_KEY=<valor forte>
ADMIN_SEED_PASSWORD=<senha forte>
```

7. Subir:

```powershell
.\scripts\check-env.ps1
.\scripts\check-cloudflare-network.ps1
.\scripts\publish-www.ps1 -SkipBuild
```

Se a VM nao tiver as credenciais `.cloudflared`, rode primeiro o fluxo de login/criacao do tunnel nessa VM ou copie a pasta `.cloudflared` segura criada nesta maquina.

## Validacao

Na VM:

```powershell
Invoke-WebRequest http://localhost/healthz -UseBasicParsing
```

De qualquer maquina:

```powershell
Invoke-WebRequest https://www.raphaelhendrigo.com.br/healthz -UseBasicParsing
```

Resultado esperado:

```text
StatusCode 200
```

## Parar

```powershell
.\scripts\docker-down.ps1
```

Ou, se estiver usando os arquivos de publicacao:

```powershell
docker compose -f docker-compose.yml -f docker-compose.www.yml -f docker-compose.tunnel.yml down
```

## Observacoes

- Nao e recomendado tentar burlar firewall institucional. A opcao segura e liberar explicitamente a saida `7844` ou executar `cloudflared` em uma rede onde isso seja permitido.
- O banco PostgreSQL roda em container com volume Docker persistente.
- Os uploads ficam em `data/uploads`.
- O Compose nao depende de caminho absoluto do computador local.
