# Execucao local - Fichas TCM-SP

## Objetivo do projeto

O Fichas TCM-SP digitaliza e organiza o acervo fisico de fichas de processos do TCM-SP. O objetivo operacional e manter uma base digital pesquisavel, segura e compacta, preparada para cerca de 60 mil fichas e anexos armazenados fora do banco.

## Stack detectada

- Backend/UI: Python 3.12, FastAPI, Uvicorn, Jinja2, HTMX e Tailwind CDN.
- Banco: PostgreSQL 16 em Docker Compose.
- ORM/migrations: SQLAlchemy 2 e Alembic.
- Storage: arquivos locais em `data/uploads` ou GCS via variavel.
- Proxy: Nginx no Compose.
- Testes: pytest.
- Frontend separado: nao existe. Nao ha Vite/React/Node como parte da aplicacao.

## Pre-requisitos na maquina

- Windows 11 com PowerShell.
- Git.
- Python 3.12.
- uv.
- Docker Desktop rodando.
- Docker Compose.

Cheque tudo com:

```powershell
.\scripts\check-env.ps1
```

## Configurar `.env`

Na primeira execucao:

```powershell
Copy-Item .env.example .env
```

Ajuste pelo menos:

```text
SECRET_KEY=um-valor-local-grande
ADMIN_SEED_EMAIL=seu-email-admin
ADMIN_SEED_PASSWORD=uma-senha-local
```

Valores importantes:

```text
APP_ENV=development
APP_HOST=0.0.0.0
APP_PORT=8080
PORT=8080
APP_BASE_PATH=/fichas
DATABASE_URL=postgresql+psycopg://fichas:fichas@db:5432/fichas
DATA_DIR=./data
UPLOAD_DIR=./data/uploads
EXPORT_DIR=./data/exports
LOCAL_STORAGE_PATH=./data/uploads
NGINX_HTTP_PORT=80
```

O `.env` nao deve ser versionado.

## Rodar com Docker

Com logs no terminal:

```powershell
.\scripts\docker-up.ps1
```

Em segundo plano:

```powershell
.\scripts\docker-up.ps1 -Detached
```

Com Docker Compose diretamente:

```powershell
docker compose up --build
```

O Compose sobe PostgreSQL, aplica migrations, roda seed idempotente e inicia a aplicacao.

URL padrao:

```text
http://localhost/fichas
```

Se `APP_BASE_PATH=` estiver vazio, use:

```text
http://localhost/
```

## Publicar em `https://www.raphaelhendrigo.com.br/`

O dominio `www.raphaelhendrigo.com.br` deve apontar para o Cloudflare Tunnel ou para o IP publico da maquina/VM. O caminho recomendado para esta maquina e Cloudflare Tunnel, sem abrir portas no roteador.

Quando `.secrets/tunnel_token.txt` ja existir:

```powershell
.\scripts\publish-www.ps1
```

Esse comando usa `docker-compose.www.yml` para servir a aplicacao na raiz do dominio, com:

```text
APP_BASE_PATH=
SERVER_NAME=www.raphaelhendrigo.com.br
COOKIE_SECURE=true
```

Validacao esperada:

```powershell
Invoke-WebRequest https://www.raphaelhendrigo.com.br/ -UseBasicParsing
```

Se o token do tunnel nao existir, gere com as variaveis Cloudflare apropriadas:

```powershell
$env:CLOUDFLARE_ACCOUNT_ID="..."
$env:CLOUDFLARE_ZONE_ID="..."
$env:CLOUDFLARE_ZONE_NAME="raphaelhendrigo.com.br"
$env:CLOUDFLARE_RECORD_NAME="www"
$env:CLOUDFLARE_TUNNEL_NAME="raphaelhendrigo-fichas"
$env:CLOUDFLARE_PROXIED="true"
.\scripts\tunnel_cloudflare.ps1
.\scripts\publish-www.ps1
```

Para nao gravar o token no `.env`, salve-o em arquivo local ignorado pelo Git:

```powershell
.\scripts\set-cloudflare-token.ps1
.\scripts\check-cloudflare-token.ps1
.\scripts\check-cloudflare-network.ps1
.\scripts\publish-www.ps1
```

O valor correto a colar no prompt e o segredo do token de API. O ID do token, por exemplo um valor hexadecimal de 32 caracteres exibido no resumo/JSON do painel, nao autentica chamadas na API. Se o token antigo ja existe e o Cloudflare nao mostra mais o segredo, crie/regere um token com `DNS Read`, `DNS Write` para a zona `raphaelhendrigo.com.br` e `Cloudflare Tunnel Write` para a conta, copie o valor exibido uma unica vez e rode `.\scripts\set-cloudflare-token.ps1`.

Se `.\scripts\check-cloudflare-token.ps1` autenticar o token, mas falhar em `DNS records da zona` ou `Cloudflare Tunnel da conta`, o token ainda esta com escopo/permissao insuficiente. No painel Cloudflare, a permissao precisa ser de registros DNS da zona e Tunnel da conta; permissoes como `DNS View` ou `Account DNS Settings` nao bastam para criar CNAME e tunnel.

Se `.\scripts\publish-www.ps1` mostrar `Provided Tunnel token is not valid`, remova/substitua `.secrets\tunnel_token.txt` por um token valido gerado no painel Cloudflare Zero Trust ou pelo script `tunnel_cloudflare.ps1` com credenciais Cloudflare validas. Enquanto isso nao for feito, o dominio pode continuar retornando erro Cloudflare 530.

Se `cloudflared` iniciar mas o dominio continuar com erro `530` e os logs mostrarem timeout em `:7844`, a rede/firewall da maquina esta bloqueando a saida para Cloudflare Tunnel. Valide com:

```powershell
.\scripts\check-cloudflare-network.ps1
```

Cloudflare Tunnel exige saida para a porta `7844` usando TCP no protocolo `http2` ou UDP no protocolo `quic`. Se essa porta estiver bloqueada, libere outbound TCP 7844 para os endpoints `region1.v2.argotunnel.com` e `region2.v2.argotunnel.com`, ou rode o tunnel em uma VM/rede onde essa saida seja permitida.

Para tentar liberar o Windows Firewall local, abra o PowerShell como Administrador e rode:

```powershell
.\scripts\allow-cloudflare-firewall.ps1
.\scripts\check-cloudflare-network.ps1
.\scripts\publish-www.ps1 -SkipBuild
```

Se `check-cloudflare-network.ps1` continuar falhando depois disso, o bloqueio esta fora do Windows local, provavelmente no firewall/proxy da rede.

Estado da configuracao feita nesta maquina:

```text
Tunnel: raphaelhendrigo-fichas
Tunnel ID: 0b9e5ac5-7632-4a14-8227-746b874044c2
Hostname: www.raphaelhendrigo.com.br
Origem local: http://nginx:80
Config local: .cloudflared/config.yml
```

Os arquivos `.cloudflared/` e `.secrets/` contem credenciais locais e sao ignorados pelo Git.

## Rodar localmente sem container da aplicacao

Este modo roda a app no Windows usando `.venv`. Por padrao ele ainda sobe somente o PostgreSQL via Docker, porque a stack real espera PostgreSQL.

```powershell
.\scripts\run-local.ps1
```

URL:

```text
http://localhost:8080/fichas
```

Se voce ja tiver um PostgreSQL local e quiser evitar Docker para o banco:

```powershell
$env:DATABASE_URL="postgresql+psycopg://usuario:senha@localhost:5432/fichas"
.\scripts\run-local.ps1 -NoDockerDb
```

## Parar o projeto

```powershell
.\scripts\docker-down.ps1
```

Ou:

```powershell
docker compose down
```

Para apagar tambem o volume do PostgreSQL local:

```powershell
.\scripts\docker-down.ps1 -Volumes
```

Use `-Volumes` com cuidado, pois remove os dados locais do banco Docker.

## Rodar testes

Ambiente local:

```powershell
.\scripts\test.ps1
```

Dentro do container:

```powershell
docker compose exec app pytest -q
```

Os testes forcam SQLite em memoria para nao limpar o PostgreSQL local.

## Portas utilizadas

- `80`: Nginx HTTP local, configuravel por `NGINX_HTTP_PORT`.
- `443`: mapeada para HTTPS quando `ENABLE_HTTPS=true`.
- `8080`: Uvicorn dentro do container e app local em modo desenvolvimento.
- `5432`: PostgreSQL exposto somente no override `docker-compose.dev.yml`.

## Pastas importantes

- `app/src/fichas`: codigo da aplicacao.
- `app/tests`: testes pytest.
- `app/alembic/versions`: migrations.
- `data/uploads`: anexos locais.
- `data/exports`: saidas/exportacoes futuras.
- `templates_draft`: drafts de templates importaveis.
- `tools`: utilitarios para extrair/importar templates.
- `scripts`: automacao PowerShell.
- `nginx`: proxy local.

## Importar dados/templates

Extrair drafts a partir dos PDFs de exemplo:

```powershell
.\.venv\Scripts\python.exe tools\extract_pdf_templates.py --input exemplos --output templates_draft
```

Importar drafts no banco pelo container:

```powershell
docker compose exec app python /app/tools/import_templates.py --path /app/templates_draft
```

Ou ativar importacao no seed:

```powershell
$env:IMPORT_DRAFT_TEMPLATES="true"
docker compose exec app python scripts/seed_admin_and_templates.py
```

Para importacao em massa das fichas reais, a recomendacao e implementar lotes transacionais, validacao, deduplicacao e logs de progresso antes de carregar o acervo completo.

## Erros comuns

### Porta 80 ocupada

Altere no `.env`:

```text
NGINX_HTTP_PORT=8000
```

Suba novamente e acesse:

```text
http://localhost:8000/fichas
```

### `.venv` aponta para Python inexistente

Recrie com:

```powershell
.\scripts\install-local.ps1
```

### Docker nao responde

Abra o Docker Desktop e rode:

```powershell
docker run hello-world
.\scripts\check-env.ps1
```

### Login nao funciona

Confira no `.env`:

```text
ADMIN_SEED_EMAIL=
ADMIN_SEED_PASSWORD=
RUN_SEED=true
```

Depois rode:

```powershell
.\scripts\seed.ps1
```

### Migrations pendentes

```powershell
.\scripts\migrate.ps1
```

## Observacoes para futura VM WKS-RAMON

A VM institucional informada e `10.20.1.214`, mas este projeto nao deve hardcodar esse IP. Para futura implantacao:

- Manter configuracao por `.env`.
- Trocar senhas e `SECRET_KEY`.
- Revisar portas liberadas no firewall.
- Preferir volume persistente Linux para PostgreSQL e uploads.
- Executar `docker compose up --build -d`.
- Rodar backup do volume/banco antes de atualizacoes.
- Configurar DNS/proxy institucional conforme politica interna.
- Nao versionar `.env`, certificados ou credenciais.

## Checklist de validacao

```powershell
.\scripts\check-env.ps1
.\scripts\docker-up.ps1 -Detached
.\scripts\health.ps1
docker compose ps
docker compose exec app alembic current
docker compose exec app pytest -q
```

Validacoes funcionais esperadas:

- Abrir `http://localhost/fichas`.
- Fazer login com `ADMIN_SEED_EMAIL` e `ADMIN_SEED_PASSWORD`.
- Consultar templates.
- Criar processo.
- Criar ficha.
- Buscar ficha criada.
- Parar com `.\scripts\docker-down.ps1`.

## Performance para 60 mil fichas

Ja aplicado:

- Paginacao no servidor.
- Limite maximo de pagina por `PAGINATION_MAX_PAGE_SIZE`.
- `selectinload` em listagens para evitar N+1.
- Indices por data, status, template e busca textual.
- `pg_trgm` no PostgreSQL para melhorar buscas com `ILIKE`.
- Anexos fora do banco.

Proxima etapa recomendada:

- Carga sintetica de 60 mil fichas.
- Medicao de tempo das consultas reais.
- Importador em lote com transacoes, deduplicacao e log de progresso.
- Politica de exclusao logica se exigida pelo processo institucional.
