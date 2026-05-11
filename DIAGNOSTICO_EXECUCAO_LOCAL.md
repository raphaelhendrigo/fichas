# Diagnostico de execucao local - Fichas TCM-SP

Data do diagnostico: 2026-05-07
Branch de trabalho: `feature/rodar-fichas-local-docker`

## Stack identificada

O repositorio e um monolito web Python. Nao ha frontend Node/Vite/React separado.

- Aplicacao: FastAPI executada por Uvicorn.
- UI: Jinja2 server-side templates com HTMX e Tailwind CDN.
- ORM e migrations: SQLAlchemy 2 e Alembic.
- Banco esperado: PostgreSQL.
- Proxy local: Nginx.
- Storage de anexos: arquivos em disco, por padrao `data/uploads`.
- Testes: pytest com SQLite em memoria.
- Empacotamento: `app/pyproject.toml`.
- Lock de runtime: `app/requirements.lock`.
- Containerizacao: `Dockerfile`, `nginx/Dockerfile`, `docker-compose.yml`.

## Linguagens usadas

- Python 3.12 no backend e scripts de aplicacao.
- HTML/Jinja2 nos templates.
- PowerShell nos scripts de operacao local.
- Shell POSIX no entrypoint do Nginx.
- YAML para Compose/Alembic/configuracoes.

Node, npm, pnpm e yarn estao disponiveis na maquina, mas nao sao parte da stack real do projeto.

## Frameworks usados

- FastAPI
- Starlette
- Uvicorn
- SQLAlchemy
- Alembic
- Pydantic / pydantic-settings
- Jinja2
- HTMX
- passlib + bcrypt
- pdfplumber para extracao de modelos a partir de PDFs

## Banco de dados usado ou esperado

O banco esperado em execucao real/local Docker e PostgreSQL 16.

URL padrao no Compose:

```text
postgresql+psycopg://fichas:fichas@db:5432/fichas
```

Os testes usam SQLite em memoria por isolamento e para evitar limpar o PostgreSQL local.

## Servicos necessarios

Para execucao Docker:

- `db`: PostgreSQL 16 com volume persistente `db_data`.
- `app`: FastAPI/Uvicorn, aplica migrations e seed ao iniciar.
- `nginx`: proxy reverso local, expondo HTTP e opcionalmente HTTPS.
- `certbot`: perfil opcional para certificados.

Para desenvolvimento local:

- `.venv` com Python 3.12.
- PostgreSQL do Compose ou outro PostgreSQL configurado via `DATABASE_URL`.

## Como o projeto deveria rodar

Fluxo recomendado:

```powershell
.\scripts\check-env.ps1
.\scripts\docker-up.ps1 -Detached
```

Ou diretamente:

```powershell
docker compose up --build
```

Acesso local padrao:

```text
http://localhost/fichas
```

Publicacao no dominio raiz:

```powershell
.\scripts\publish-www.ps1
```

URL publica desejada:

```text
https://www.raphaelhendrigo.com.br/
```

## Problemas encontrados

- `.venv` existente apontava para um Python em `D:\Python\Python312\python.exe`, inexistente nesta maquina.
- A assinatura antiga de `Jinja2Templates.TemplateResponse` quebrou com Starlette atual.
- O Compose subia a app sem garantir migrations e seed automaticamente.
- O healthcheck da app usava `/login`; agora existe `/healthz`.
- `pydantic-settings` rejeitava variaveis extras do `.env` usadas por Docker/Nginx.
- `passlib` emitia aviso com `bcrypt` novo; o projeto foi travado em `bcrypt>=4.0.1,<4.1`.
- Testes podiam herdar `DATABASE_URL` do ambiente Docker e afetar PostgreSQL local; agora forcam SQLite em memoria.
- Listagens tinham risco de N+1 queries ao renderizar ficha com processo/template.

## Dependencias ausentes

Nao foram encontradas dependencias externas ausentes na maquina. O ambiente tem Python 3.12, uv, Docker, Docker Compose e Git.

Foi criado `app/requirements.lock` para builds e ambientes locais mais reprodutiveis.

## Arquivos de configuracao ausentes

Foram adicionados:

- `.dockerignore`
- `.vscode/settings.json`
- `DIAGNOSTICO_EXECUCAO_LOCAL.md`
- `README_EXECUCAO_LOCAL.md`
- `app/requirements.lock`
- `docker-compose.www.yml`
- scripts PowerShell operacionais

## Riscos de performance

Para aproximadamente 60 mil fichas, os principais riscos sao:

- Consultas sem paginacao.
- Busca textual com `ILIKE '%termo%'` sem indice apropriado.
- N+1 queries entre fichas, processos e templates.
- Importacoes grandes sem lotes/transacoes.
- Anexos grandes armazenados dentro do banco.
- Falta de normalizacao/deduplicacao em importacoes futuras.

Mitigacoes aplicadas:

- `PAGINATION_MAX_PAGE_SIZE` limita tamanho maximo de pagina.
- Listagens usam paginacao e `selectinload`.
- Migration `0003_performance_indexes` adiciona indices B-tree e GIN/trigram com `pg_trgm`.
- Anexos seguem fora do banco, em storage local ou GCS.

## Melhor estrategia para rodar localmente

Usar Docker Compose para PostgreSQL/Nginx/app:

```powershell
.\scripts\docker-up.ps1 -Detached
```

Para depuracao da aplicacao Python:

```powershell
.\scripts\run-local.ps1
```

Nesse modo, a app roda no Windows via `.venv` e o PostgreSQL fica no Compose.

## Melhor estrategia para rodar via Docker

Usar `docker compose up --build` na raiz, com `.env` baseado em `.env.example`.

O Compose:

- Nao depende de caminhos absolutos.
- Monta `./data` em `/app/data`.
- Usa volume nomeado para o PostgreSQL.
- Carrega `.env` quando existir e usa defaults quando nao existir.
- Aplica Alembic e seed no boot por padrao.
- Funciona no Docker Desktop/Windows e tambem em VM Linux com ajustes pequenos de DNS/portas/segredos.

## Funcionalidades verificadas

- Login.
- Listagem/tela de login via Nginx.
- API de templates.
- Criacao de processo via API.
- Criacao de ficha via formulario.
- Busca por ficha criada.
- Testes locais e dentro do container.
- Aplicacao respondendo na raiz local `http://localhost/` com `docker-compose.www.yml`.

## Status da publicacao em www

O dominio `www.raphaelhendrigo.com.br` resolve para Cloudflare, mas no momento da validacao externa retornou erro 530. A tentativa de subir `cloudflared` encontrou o erro:

```text
Provided Tunnel token is not valid.
```

Portanto, a configuracao Docker/app/Nginx para publicar em `https://www.raphaelhendrigo.com.br/` esta pronta, mas a publicacao externa depende de substituir `.secrets/tunnel_token.txt` por um token valido de Cloudflare Tunnel ou gerar um novo token via `scripts/tunnel_cloudflare.ps1` com credenciais Cloudflare validas.

As informacoes conferidas no painel Cloudflare indicam conta `0f2a3cdf84f22fb2c5346ad04005b6cf`, zona `39829182abed87202cca1b3fbdb61a54` e permissao adequada para DNS/Tunnel. O valor ainda ausente e o segredo do API token. O ID do token exibido no resumo/JSON do painel nao serve para autenticar a API; se o segredo antigo nao estiver mais visivel, e necessario criar/regenerar o token e salva-lo localmente com `scripts\set-cloudflare-token.ps1`.

Validacao posterior: o segredo salvo em `.secrets\cloudflare_api_token.txt` autentica como token de conta, mas a API retornou `403 Proibido` para listar Cloudflare Tunnels da conta e tambem falhou ao acessar registros DNS da zona. Isso indica token com escopo insuficiente para publicacao. Foi criado `scripts\check-cloudflare-token.ps1` para validar explicitamente autenticacao, DNS Records da zona e Cloudflare Tunnel antes de executar `scripts\publish-www.ps1`.

Validacao com login interativo do `cloudflared`: foi criado o tunnel `raphaelhendrigo-fichas` com ID `0b9e5ac5-7632-4a14-8227-746b874044c2`, e o DNS `www.raphaelhendrigo.com.br` foi sobrescrito para apontar para esse tunnel. A configuracao local `.cloudflared\config.yml` aponta o hostname para `http://nginx:80` e forca `protocol: http2`.

Bloqueio restante: o container `cloudflared` consegue iniciar, mas nao consegue estabelecer conexao com a borda Cloudflare porque a saida TCP para `:7844` esta bloqueada/sem resposta nesta rede. Testes com `Test-NetConnection` tambem falharam para `region1.v2.argotunnel.com:7844`, enquanto `api.cloudflare.com:443` funciona. Foi criado `scripts\check-cloudflare-network.ps1` para validar esse requisito.

Tambem foi criado `scripts\allow-cloudflare-firewall.ps1` para cadastrar regras de saida TCP/UDP 7844 no Windows Firewall quando executado em PowerShell como Administrador. A tentativa no PowerShell atual retornou `Acesso negado`, portanto nao foi possivel aplicar a regra local nesta sessao.

## Estrategia de VM

A VM institucional `10.20.1.214` foi testada a partir desta maquina. RDP `3389` respondeu, SSH `22` nao respondeu. Portanto, a implantacao automatizada via `scp/ssh` nao esta disponivel agora, mas a implantacao por RDP e viavel.

Foram criados:

- `README_DEPLOY_VM.md`
- `scripts\check-vm.ps1`
- `scripts\package-vm.ps1`

Pacotes gerados:

```text
.deploy\fichas-vm-deploy.zip
.deploy\fichas-vm-deploy-com-cloudflared.zip
```

O segundo pacote contem as credenciais `.cloudflared` do tunnel `raphaelhendrigo-fichas` e deve ser tratado como segredo.

## Pendencias e proximos passos recomendados

- Gerar/substituir o token valido do Cloudflare Tunnel para concluir a publicacao externa em `https://www.raphaelhendrigo.com.br/`.
- Implementar importacao em massa orientada a lotes para o acervo completo.
- Definir modelo oficial de campos para localizacao fisica dos arquivos/ficharios, se ainda nao estiver completo.
- Criar exportacao CSV/Excel se for requisito operacional.
- Avaliar exclusao logica para processos/fichas, caso a politica institucional exija historico completo.
- Medir consultas com dados sinteticos proximos de 60 mil fichas e ajustar indices conforme os filtros reais.
