# Development Environment and Commands

This document must contain only commands verified against the actual repository and machine. Replace pending values after setup.

Beginner, step-by-step version with one-click scripts and troubleshooting: [`docs/RUN_GUIDE.md`](../RUN_GUIDE.md). The scripts are in `scripts/windows/` (`setup.ps1`, `start.ps1`, `status.ps1`, `stop.ps1`), run by the `.bat` files in the repository root; verified 2026-12-19 (stop, start from stopped, start while running, setup on a set-up machine, fresh `.env` generation on a scratch copy).

## Environment baseline

- OS: Windows 11 (verified)
- Java: JDK 21.0.12.1 at `C:\Program Files\Java\jdk-21.0.12.1` (verified). `JAVA_HOME` must point at it; the Maven Wrapper refuses to start otherwise.
- Maven: 3.9.16 via the Maven Wrapper in `backend/` (no system Maven needed; download verified by SHA-256)
- Spring Boot: 4.1.2 (see ADR-0002)
- Node/npm/Angular CLI: inspect and pin compatible versions
- Python: 3.12.0 (verified), virtual environment at `ml-service/.venv`
- PostgreSQL: 17.12 + pgvector 0.8.7 in Docker (verified)
- Docker: Docker Desktop 29.9.3, Compose v5.7.0 (verified). Required for the local database and backend integration tests.

## Initial inspection (Windows PowerShell)

```powershell
Get-Location
git status --short --branch
git --version
node --version
npm --version
ng version
java -version
mvn -version
python --version
pip --version
docker --version
```

A missing command should be recorded as unavailable; do not silently install system-wide tools.

## Environment variables

Maintain `.env.example` with variable names and safe placeholders. Keep actual `.env` files out of Git. Document where each variable is consumed and never print secret values in diagnostic output.

### Local PostgreSQL (root `.env.example`)

Consumed by `infra/docker-compose.yml` (PostgreSQL 17 + pgvector 0.8.7). `POSTGRES_DB`, `POSTGRES_USER` and `POSTGRES_PASSWORD` are required; compose stops with a clear error if one is missing. The Spring Boot `DB_*` values must match them (`DB_NAME` = `POSTGRES_DB`, `DB_USERNAME` = `POSTGRES_USER`, `DB_PASSWORD` = `POSTGRES_PASSWORD`, `DB_PORT` = `POSTGRES_PORT`).

| Variable | Example | Purpose |
|---|---|---|
| `POSTGRES_DB` | `agrigenius` | Database created on first start of an empty volume |
| `POSTGRES_USER` | `agrigenius_app` | Database owner created on first start |
| `POSTGRES_PASSWORD` | placeholder | Local password only; never commit a real value |
| `POSTGRES_PORT` | `5432` | Host port, bound to `127.0.0.1` only |

Validate the compose file without printing secrets (from the repo root):

```powershell
docker compose --env-file .env -f infra/docker-compose.yml config --quiet
```

The `POSTGRES_*` values only take effect when the data volume is empty. Changing them later does not change the existing database user or password.

### Spring Boot backend (root `.env.example`)

Consumed by `backend/src/main/resources/application.yml`, which imports the root `.env` as a properties file (`optional:file:.env`, `optional:file:../.env`). Real environment variables override `.env`. Settings are validated at startup.

| Variable | Default | Purpose |
|---|---|---|
| `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_PORT` | required (port 5432) | Database and **schema owner**, shared with Docker Compose. Flyway connects as this owner to run migrations. |
| `DB_USERNAME` | `agrigenius_app` | **Least-privilege role** the running backend connects as. Must differ from `POSTGRES_USER`. |
| `DB_PASSWORD` | **required** | Password for `DB_USERNAME`: 16–128 characters of `A-Z a-z 0-9 + / = _ . -`. No longer falls back to `POSTGRES_PASSWORD`. Generate: `openssl rand -base64 24`. |
| `DB_HOST`, `DB_PORT`, `DB_NAME` | `localhost` / `POSTGRES_PORT` / `POSTGRES_DB` | Optional overrides for a different database |
| `DB_MANAGE_APP_ROLE` | `true` | When `true`, Flyway's `afterMigrate.sql` creates/updates the `DB_USERNAME` role and grants data-only access after every migration. Set `false` where roles are provisioned outside the app. |
| `JWT_SECRET` | **required** | HS256 signing key: base64 of at least 32 random bytes. Startup fails if missing, short, not base64 or the placeholder. See below to generate. |
| `JWT_ISSUER` | `agrigenius` | `iss` claim written and checked |
| `JWT_ACCESS_TOKEN_MINUTES` | `30` | Access-token lifetime, 1–120 minutes |
| `JWT_REFRESH_TOKEN_DAYS` | — | Unused until refresh tokens are implemented (deferred, D1) |
| `SERVER_PORT` | `8080` | HTTP port |
| `CORS_ALLOWED_ORIGINS` | `http://localhost:4200` | Comma-separated browser origins for `/api/**`; `*` is rejected |
| `ML_SERVICE_API_KEY` | required | Sent as `X-Internal-Api-Key` to the ML service (ADR-0004). **Must equal `ML_INTERNAL_API_KEY`** in `ml-service/.env`; at least 32 characters. Generate: `openssl rand -base64 48` |
| `ML_SERVICE_BASE_URL` | `http://localhost:8001` | Private ML service; never sent to the browser |
| `ML_SERVICE_CONNECT_TIMEOUT`, `ML_SERVICE_READ_TIMEOUT` | `2s`, `5s` | ML service HTTP timeouts |
| `SPRING_PROFILES_ACTIVE` | none | **Not read from `.env`** (verified). Set it as a real environment variable or with `-Dspring-boot.run.profiles=local`. `local` enables Swagger UI; `prod` uses JSON logs. |

Generate `JWT_SECRET` (48 random bytes, base64):

- Git Bash: `openssl rand -base64 48`
- PowerShell 7: `[Convert]::ToBase64String([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(48))`
- Windows PowerShell 5.1: `[Convert]::ToBase64String((1..48 | ForEach-Object { Get-Random -Maximum 256 }))` works but `Get-Random` is **not** cryptographically secure; prefer one of the above.

**Upgrading your local `.env` (Milestone 2).** Before starting the backend, add `JWT_SECRET`, `DB_USERNAME` (for example `agrigenius_app`) and `DB_PASSWORD` to the root `.env`. `DB_USERNAME` must not be the same as `POSTGRES_USER`. On the next start, Flyway (as `POSTGRES_USER`) creates the `DB_USERNAME` role with that password and grants it data-only access; the backend then connects as that role. Changing `DB_PASSWORD` later updates the role's password on the next start.

### Agriculture chatbot (optional LLM provider; ADR-0006)

The chatbot uses **OpenAI (ChatGPT)** and is **off** unless `CHAT_PROVIDER=openai` and `OPENAI_API_KEY` are set: chat endpoints then return `503 CHAT_DISABLED` and everything else works. The key is read only by the backend; never put it in Angular config, logs or committed files.

| Variable | Default | Purpose |
|---|---|---|
| `CHAT_PROVIDER` | `none` | `openai` turns the chatbot on |
| `CHAT_BASE_URL` | `https://api.openai.com/v1` | Any OpenAI-compatible API. **Free option:** Google Gemini, `https://generativelanguage.googleapis.com/v1beta/openai` with a free key from aistudio.google.com/apikey, `CHAT_MODEL=gemini-3.5-flash-lite`, `CHAT_EFFORT=none` (free tier: daily limits; Google may use free-tier prompts to improve its products). |
| `CHAT_API_KEY` | empty | Key for the provider at `CHAT_BASE_URL`; falls back to `OPENAI_API_KEY`. Backend only. |
| `OPENAI_API_KEY` | empty (chat disabled) | OpenAI API key (from platform.openai.com/api-keys) used by Spring AI. Backend only. |
| `CHAT_MODEL` | `gpt-5.4-mini` | OpenAI model id; any chat model with tool calling works (owner's choice, ADR-0006). |
| `CHAT_EFFORT` | `low` | Reasoning effort (`none`, `minimal`, `low`, `medium`, `high`); use `none` for models without reasoning effort |
| `CHAT_MAX_OUTPUT_TOKENS` | `1024` | Maximum tokens per answer |
| `CHAT_MESSAGES_PER_10_MIN` | `20` | Per-farmer short-term limit (429 `TOO_MANY_REQUESTS`) |
| `CHAT_DAILY_MESSAGE_LIMIT` | `40` | Per-farmer daily limit (429 `CHAT_DAILY_LIMIT_REACHED`) |
| `CHAT_DAILY_TOKEN_BUDGET` | `2000000` | Global input + output tokens per day; when spent, chat returns 503 until the next day |
| `CHAT_SIMILARITY_THRESHOLD` | to be tuned on the gold-question set | Minimum cosine similarity for a retrieved chunk; below it the answer is `NO_SOURCES` |
| `EMBEDDING_MODEL_CACHE_DIR` | `${user.home}/.agrigenius/models` | Where the ONNX embedding model (`intfloat/multilingual-e5-small`) is cached. **The first start downloads it** (roughly 120–470 MB depending on the variant); later starts use the cache. |

Knowledge ingestion (verified 2026-12-19: 34 documents, 976 chunks, about 2 minutes): reads `knowledge/manifest.yaml`, refuses unlisted licences and checksum mismatches, and is idempotent (a second run reports every document `unchanged`). Run it once on each new database, and again after `knowledge/` changes; the running backend picks up the new chunks without a restart. Needs `EMBEDDING_PROVIDER=e5-onnx` and `VECTOR_STORE_TYPE=pgvector`. The corpus is refreshed with `python scripts/knowledge/fetch_wikipedia.py` (see `knowledge/README.md`).

```powershell
cd backend; ./mvnw spring-boot:run "-Dspring-boot.run.profiles=local,ingest"
```

Live-model tests are **opt-in** (JUnit tag `live-llm`), excluded from `./mvnw verify` and CI, need `OPENAI_API_KEY`, and **cost money** (about $1 approved for the first spike and evaluation, decision C8). Run them only with the owner's approval.

### Reminders scheduler (optional overrides)

The due-reminder scanner runs inside the backend; no extra service or secret is needed (details: `docs/AGRI_GENIUS_ALARM_SYSTEM.md`).

| Variable | Default | Purpose |
|---|---|---|
| `REMINDER_SCANNER_ENABLED` | `true` | Turns the scheduled due-reminder scan on or off (tests turn it off) |
| `REMINDER_SCAN_INTERVAL` | `PT1M` | Delay between scans (ISO-8601 duration) |
| `REMINDER_DEFAULT_TIME_ZONE` | `Asia/Kolkata` | Zone used when a request has no `timeZone` |

### ML service (`ml-service/.env.example`)

Consumed by `ml-service/app/core/config.py`. All use the `ML_` prefix and are validated at startup.

| Variable | Default | Purpose |
|---|---|---|
| `ML_APP_ENV` | `local` | `local` / `test` / `staging` / `production` |
| `ML_SERVICE_NAME` | `agrigenius-ml-service` | Reported by `/health` |
| `ML_SERVICE_VERSION` | `0.1.0` | Reported by `/health` |
| `ML_HOST` | `127.0.0.1` | Bind address; keep loopback unless network-isolated |
| `ML_PORT` | `8001` | Must match root `ML_SERVICE_BASE_URL` |
| `ML_LOG_LEVEL` | `INFO` | Python log level |
| `ML_DOCS_ENABLED` | unset | Unset → OpenAPI docs on except in production |
| `ML_INTERNAL_API_KEY` | required | Shared secret required on `/v1/**` (ADR-0004); same value as the backend's `ML_SERVICE_API_KEY`, at least 32 characters. The service refuses to start without it. |
| `ML_MODEL_DIR` | `models/crop_recommendation` | Directory containing versioned crop model artifacts |
| `ML_CROP_MODEL_VERSION` | `1.0.0` | Artifact version to load (`<ML_MODEL_DIR>/<version>/model.joblib` + `metadata.json`) |

Verified health check while the service runs: `Invoke-RestMethod http://127.0.0.1:8001/health`.

### Crop model training (ML service)

Verified 2026-11-17 (training takes ~17 s; the artifact is ~51 MB and gitignored). From `ml-service/`:

```powershell
# Train and write models/crop_recommendation/1.0.0/{model.joblib,metadata.json}
.\.venv\Scripts\python.exe -m training.train_crop_model --csv data/raw/Crop_recommendation.csv --out models/crop_recommendation --version 1.0.0 --data-label DEMO_PUBLIC_DATASET --seed 42

# Readiness: 200 when the model is loaded and its SHA-256 verified, 503 otherwise
Invoke-RestMethod http://127.0.0.1:8001/health/ready
```

- The dataset is committed (`data/raw/Crop_recommendation.csv`, Apache 2.0, SHA-256 in `data/raw/NOTICE.md`). Train once after cloning; the service reports `not_ready` until the artifact exists. Unit tests use a small synthetic fixture instead.
- **Smoke-testing alongside your own running backend:** the `afterMigrate` callback sets the `DB_USERNAME` role's password to the `DB_PASSWORD` of whichever backend starts. Always start extra instances with the same `.env` values (only change `SERVER_PORT`), otherwise the role password changes underneath the other instance.
- `ML_INTERNAL_API_KEY` (ML service) and `ML_SERVICE_API_KEY` (backend) must hold the **same** value; generate it once with `openssl rand -base64 48`. Both services refuse to start without it.

## Verified commands

| Component | Install/build | Run | Test | Port |
|---|---|---|---|---|
| Angular (planned, verify) | `cd frontend; npm ci` | `npx ng serve` (proxies `/api` to `http://localhost:8080`) | `npx ng test --watch=false`; `npx ng build` | 4200 |
| Spring Boot | `cd backend; ./mvnw -B verify` (Docker must be running) | `./mvnw spring-boot:run -Dspring-boot.run.profiles=local` (see the JVM socket troubleshooting entry on this machine) | `./mvnw -B verify` → 36 tests; `curl http://localhost:8080/actuator/health` → `{"status":"UP"}` | 8080 |
| PostgreSQL | n/a (image `pgvector/pgvector:0.8.7-pg17`) | `docker compose --env-file .env -f infra/docker-compose.yml up -d` (repo root) | `docker compose --env-file .env -f infra/docker-compose.yml config --quiet`; `docker ps` shows `(healthy)` | 5432 (127.0.0.1 only) |
| Python ML | `cd ml-service; .\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt` | `.\.venv\Scripts\python.exe -m app` | `.\.venv\Scripts\python.exe -m pytest -v` | 8001 (127.0.0.1 only) |

## Troubleshooting log

Record the symptom, root cause, exact fix, and verification command for recurring setup problems.

- **`requirements.txt` shows as binary in Git.** Cause: Windows PowerShell 5.1 `pip freeze > requirements.txt` writes UTF-16. Fix: write pins as UTF-8 (e.g. `pip freeze | Out-File -Encoding utf8 requirements.txt`, or edit the file directly). Verify: `git diff` shows text changes.
- **pytest warns `Using httpx with starlette.testclient is deprecated`.** Cause: Starlette 1.10 prefers `httpx2` for `TestClient`. Harmless for now; tests pass. Tracked as a follow-up.
- **`ports are not available ... bind: Only one usage of each socket address` when recreating the Postgres container.** Cause: Docker Desktop had not yet released the previous container's port forward. Fix: wait a few seconds and rerun `docker compose --env-file .env -f infra/docker-compose.yml up -d`. Verify: `docker ps` shows `127.0.0.1:5432->5432/tcp` and `(healthy)`.
- **`./mvnw` fails with `The JAVA_HOME environment variable is not defined correctly`.** Cause: `JAVA_HOME` pointed at `C:\Program Files\Java\jdk-17`, which does not exist. Fix: set the user environment variable `JAVA_HOME` to `C:\Program Files\Java\jdk-21.0.12.1` and open a new terminal. Verify: `./mvnw -v` shows Maven 3.9.16 and Java 21.0.12.1.
- **Backend fails to start with `Connector ... failed to start` / `java.io.IOException: Unable to establish loopback connection` / `SocketException: Invalid argument: connect`.** Cause: on this machine the JVM cannot create the Unix-domain socket files that NIO selectors need when they live under `C:\Users\<user>\AppData\Local` (where `%TEMP%` is). Tomcat, the JDK `HttpClient` and the JDK `HttpServer` are all affected; it also happens outside Claude's sandbox. The same probe succeeds with the socket directory under `C:\dev` or the user profile root, so something on this machine (often Windows Defender Controlled Folder Access or another security tool) blocks socket files in `AppData\Local`. Workaround: point the JVM at another folder, e.g. set the user environment variable `JDK_JAVA_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\dev\tmp` (create the folder first), or pass `-Djdk.net.unixdomain.tmpdir=...` to `java`/`spring-boot:run`. Verify: the backend logs `Tomcat started on port 8080`. Tests are unaffected (MockMvc does not start Tomcat; the backend uses the `HttpURLConnection` client).
