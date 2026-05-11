# Fichas TCM-SP (MVP)

MVP para cadastro de fichas de processos com FastAPI, Postgres e HTMX.
Foco em performance para ~60k fichas, multi-templates e anexos.

## Stack
- Python 3.12 + FastAPI
- SQLAlchemy 2 + Alembic
- Postgres (padrao)
- Jinja2 + HTMX + Tailwind CDN
- Docker + Docker Compose

## Rodar local (PowerShell + Docker)
Guia detalhado: `README_EXECUCAO_LOCAL.md`.

1) Copie o arquivo de ambiente:
   Copy-Item .env.example .env
2) Ajuste no `.env`:
   - SECRET_KEY (obrigatorio)
   - APP_BASE_PATH=/fichas (ou vazio para raiz/subdominio)
3) Suba os containers:
   .\scripts\up.ps1

O Compose roda migrations e seed automaticamente por padrao (`RUN_MIGRATIONS=true`, `RUN_SEED=true`).

Acesse:
- HTTP: http://localhost/fichas (ou / se APP_BASE_PATH vazio)
- HTTPS (Nginx, se ENABLE_HTTPS=true): https://localhost/fichas
Login: use ADMIN_SEED_EMAIL / ADMIN_SEED_PASSWORD do .env

## Rodar app local com banco no Docker
```
.\scripts\install-local.ps1
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d db
$env:DATABASE_URL="postgresql+psycopg://fichas:fichas@localhost:5432/fichas"
$env:SECRET_KEY="dev-local-secret"
$env:APP_BASE_PATH="/fichas"
cd app
..\.venv\Scripts\python.exe -m alembic upgrade head
..\.venv\Scripts\python.exe scripts\seed_admin_and_templates.py
..\.venv\Scripts\python.exe -m uvicorn fichas.main:app --host 0.0.0.0 --port 8080 --reload
```

## Templates a partir de PDFs
1) Extrair drafts:
```
python tools/extract_pdf_templates.py --input exemplos --output templates_draft
```
2) Ajustar manualmente (opcional):
```
python tools/map_template.py templates_draft/SEU_ARQUIVO.json
```
3) Importar no banco:
```
python tools/import_templates.py --path templates_draft
```
Ou dentro do container:
```
docker compose exec app python /app/tools/import_templates.py --path /app/templates_draft
```
Opcional (seed automatico):
```
$env:IMPORT_DRAFT_TEMPLATES="true"
docker compose exec app python scripts/seed_admin_and_templates.py
```

## Tests
```
.\scripts\test.ps1
docker compose exec app pytest -q
```

## Hospedagem local com HTTPS
Veja `README_LOCAL.md` para Nginx + HTTPS e Cloudflare Tunnel.

## Variaveis de ambiente
- DATABASE_URL=postgresql+psycopg://fichas:fichas@db:5432/fichas
- SECRET_KEY=... (obrigatorio)
- STORAGE_BACKEND=local|gcs
- LOCAL_STORAGE_PATH=./data/uploads
- GCS_BUCKET=nome-do-bucket
- ADMIN_SEED_EMAIL=...
- ADMIN_SEED_PASSWORD=...
- APP_BASE_PATH=/fichas (ou vazio)
- IMPORT_DRAFT_TEMPLATES=true|false

## Deploy no GCP (Cloud Run + Cloud SQL)
Requisitos: gcloud instalado e logado, projeto ativo, billing habilitado.

1) Entre na pasta cloudrun:
   cd cloudrun
2) Execute o script de deploy (exemplo):
   .\deploy.ps1 -ProjectId <seu-projeto> -Region us-central1 -GcsBucket <bucket>
   O script cria/ajusta Cloud SQL, bucket (se informado) e faz deploy no Cloud Run.

3) Rode migrations e seed via Cloud SQL Auth Proxy:
   gcloud sql instances describe fichas-postgres --format="value(connectionName)"
   # Em outro terminal:
   cloud-sql-proxy <connectionName> --port 5432
   # Em PowerShell:
   $env:DATABASE_URL="postgresql+psycopg://fichas:<senha>@localhost:5432/fichas"
   cd ..\app
   alembic upgrade head
   python scripts/seed_admin_and_templates.py

## Migrar para on-prem
1) Copie o projeto para o servidor.
2) Ajuste DATABASE_URL e STORAGE_BACKEND=local no .env.
3) docker compose up --build
4) Rode migrations e seed (mesmos comandos acima).
