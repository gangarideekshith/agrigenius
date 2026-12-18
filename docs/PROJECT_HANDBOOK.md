# AgriGenius – Project Handbook

> One document with everything built so far: what exists, which versions it runs on, how it fits together, how to run, test and deploy it, and what is left.
> Snapshot of `main` at `090c127` (Merge pull request #9), written 2026-12-19.
> For a short version to give to an AI assistant, see [`AI_CONTEXT.md`](../AI_CONTEXT.md) in the repository root.
> Rules for working on the code are in [`CLAUDE.md`](../CLAUDE.md). Per-topic details are in the documents linked in §15.

---

## 1. What AgriGenius is

AgriGenius is an AI-assisted agriculture web platform for farmers in India. Its languages are English, Hindi, Telugu, Kannada and Tamil.

Farmers can:
- register and manage a profile
- get crop recommendations from a machine-learning model
- ask an agriculture chatbot that answers from trusted documents
- set reminders and alarms for farm jobs, with in-app notifications

The product is planned in three phases (full scope in [`docs/PROJECT_SPEC.md`](PROJECT_SPEC.md)):

| Phase | Scope | Status |
|---|---|---|
| **Phase 1** – Core farmer platform | Registration, profile and farms; AI crop recommendation; AI agriculture chatbot; weather forecast and smart alerts | **Mostly built.** Missing: farms CRUD, password recovery, refresh tokens, weather. The chatbot is built but off until an API key is set. |
| **Phase 2** – Advanced intelligence and farm management | Plant disease detection; soil health and fertilizer; smart irrigation; crop lifecycle and tasks; market prices; expenses and finance | **Locked** (needs owner approval). A reminder system was built at the owner's request and overlaps "crop lifecycle and tasks". |
| **Phase 3** – Complete ecosystem | Government schemes; farmer–buyer marketplace; admin dashboard; expert dashboard; final hardening and deployment | **Locked** |

---

## 2. Progress timeline

Every change reached `main` through a pull request on GitHub (`gangarideekshith/agrigenius`), and CI ran on each one.

| Date | PR | Merge commit | What was delivered |
|---|---|---|---|
| 2026-11-17 | — | `44db594`, `efc808d` | Project documentation, specification, plan, Claude Code setup |
| 2026-11-17 | #1 | `3c628fd` | **ML service foundation**: FastAPI app, settings, `/health`, pytest, CI |
| 2026-11-17 | #2 | `393bde3` | **Spring Boot foundation**: Boot 4.1.2 / Java 21, Flyway V1 (pgvector), deny-by-default security, problem+json errors, actuator health, ML client, CI |
| 2026-11-17 | #3 | `6dd1cea` | **Farmer registration and login**: BCrypt, HS256 JWT, FARMER role, `GET /api/farmers/me`, throttling, Flyway V2, least-privilege DB role |
| 2026-11-17 | #4 | `fbc0681` | **AI crop recommendation**: Random Forest model 1.0.0, private ML predict endpoint with internal API key, recommendation history, Flyway V3 |
| 2026-11-17 | #5 | `b6c1713` | **AI agriculture chatbot + Angular UI**: Spring AI with Claude, RAG over pgvector, multilingual e5 embeddings, chat sessions, Flyway V4; Angular app (auth, dashboard, profile, crop advice, chat) |
| 2026-11-17 | #6 | `74e93f2` | **Stage 1 UI completion**: profile editing (`PUT /api/farmers/me`), dashboard overview, UI fixes, future roadmap document |
| 2026-11-18 | #7 | `4633d66` | Dev-server proxy wired into `angular.json` (`/api` → `:8080`) |
| 2026-11-18 | #8 | `8728964` | **Alarm and reminder system**: reminders, notifications, background due-scanner, notification bell, Flyway V5 |
| 2026-11-18 | #9 | `090c127` | **Vercel hosting fix**: `frontend/vercel.json` (output folder + single-page-app rewrite) |

Last verified test results (reminder work, 2026-11-18):

| Component | Result |
|---|---|
| Backend | 386 tests, 0 failures |
| Frontend | 73 tests passed; production build OK (about 354 kB initial) |
| ML service | 73 tests passed |

All three CI jobs passed on PRs #8 and #9.

---

## 3. Technology stack and versions

### 3.1 Versions pinned in the repository

| Layer | Technology | Version | Where it is set |
|---|---|---|---|
| Backend language | Java | **21** | `backend/pom.xml` (`java.version`) |
| Backend framework | Spring Boot | **4.1.2** | `backend/pom.xml` parent (ADR-0002) |
| AI integration | Spring AI | **2.0.2** (OpenAI starter, pgvector store) | `backend/pom.xml` |
| OpenAI SDK | `openai-java-core` | 4.80.0, pinned by Spring AI | transitive |
| API docs | springdoc-openapi | **3.2.0** | `backend/pom.xml` |
| Build tool | Maven (via Maven Wrapper 3.3.4) | **3.9.16** | `backend/.mvn/wrapper/maven-wrapper.properties` |
| ORM / migrations | Hibernate 7 (JPA, `ddl-auto: validate`), Flyway | managed by Boot 4.1.2 | `application.yml` |
| Security | Spring Security + OAuth2 Resource Server (JWT HS256), BCrypt cost 12 | managed by Boot | `config/SecurityConfig.java` |
| Backend tests | JUnit 6, Mockito, MockMvc, Testcontainers (`pgvector/pgvector:0.8.7-pg17`) | managed by Boot | `backend/src/test` |
| Database | PostgreSQL + pgvector | **17** + **0.8.7** (`pgvector/pgvector:0.8.7-pg17`) | `infra/docker-compose.yml` |
| Embeddings | `intfloat/multilingual-e5-small` ONNX (384 dims), run in-process | pinned HF commit `614241f6`, SHA-256 checked | ADR-0006 |
| Chat model | OpenAI `gpt-5.4-mini`, reasoning effort `low` (configurable via `CHAT_MODEL`, `CHAT_EFFORT`) | — | ADR-0006 |
| Frontend framework | Angular (standalone, signals, OnPush default) | **22.2.6** (CLI/build **22.2.7**) | `frontend/package.json` |
| Frontend language | TypeScript | **6.0.3** | `frontend/package.json` |
| Reactive library | RxJS | **7.8.2** | `frontend/package.json` |
| Frontend tests | Vitest + jsdom | **5.1.0** + **30.1.3** | `frontend/package.json` |
| Formatter | Prettier | **3.10.1** | `frontend/package.json` |
| Package manager | npm | **11.17.0** | `packageManager` in `package.json` |
| ML language | Python | **3.12** | CI + `ml-service/.venv` |
| ML web framework | FastAPI / Starlette / Uvicorn | **0.163.1** / **1.10.0** / **0.54.0** | `ml-service/requirements.txt` |
| ML config | pydantic / pydantic-settings | **2.14.3** / **2.16.3** | `ml-service/requirements.txt` |
| ML libraries | scikit-learn / XGBoost / NumPy / pandas / SciPy / joblib | **1.9.1** / **3.4.1** / **2.5.5** / **3.1.1** / **1.18.1** / **1.6.0** | `ml-service/requirements.txt` |
| ML tests | pytest / httpx | **9.2.0** / **0.28.1** | `ml-service/requirements-dev.txt` |
| CI | GitHub Actions | Java 21, Node 24, Python 3.12 | `.github/workflows/*.yml` |
| Frontend hosting | Vercel (Hobby), framework preset Angular, root `frontend` | — | `frontend/vercel.json` |

### 3.2 Tool versions on the development machine (Windows 11)

| Tool | Version |
|---|---|
| JDK | 21.0.12.1 at `C:\Program Files\Java\jdk-21.0.12.1` |
| Node.js / npm | 24.19.0 / 11.17.0 |
| Python | 3.12.0 (venv at `ml-service/.venv`) |
| Docker Desktop / Compose | 29.9.3 / v5.7.0 |

**Machine quirks:**
- `JAVA_HOME` must point at JDK 21.
- Set `JDK_JAVA_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\dev\tmp`, because the JVM cannot create NIO sockets under `AppData\Local`.
- Use `npm.cmd` / `npx.cmd` in PowerShell.
- Set `NG_CLI_ANALYTICS=false` before running the Angular CLI.

---

## 4. Architecture

```
Browser ── Angular 22 single-page app (frontend/, dev :4200; production on Vercel)
              │ HTTPS JSON, Bearer JWT, calls relative /api/**
              ▼
        Spring Boot 4.1.2 modular monolith (backend/, :8080, Java 21)
        ├─ modules: identity · farmer · recommendation · chat · knowledge · reminder · notification · integration(ml)
        ├─ Spring Security: stateless, deny-by-default, role FARMER, ownership checked in services
        ├─ JPA/Hibernate (validate) + Flyway ──► PostgreSQL 17 + pgvector 0.8.7 (Docker, 127.0.0.1:5432)
        ├─ RestClient + X-Internal-Api-Key ──► FastAPI ML service (ml-service/, 127.0.0.1:8001, private)
        ├─ Spring AI 2.0.2 ──► OpenAI ChatGPT (optional; chat is off without OPENAI_API_KEY)
        │                └─► in-process multilingual-e5-small ONNX embeddings (optional)
        └─ @Scheduled reminder scanner (every minute) ──► notifications table
```

**Trust boundaries:**
- The browser talks only to Spring Boot.
- Only the backend can reach the ML service and the LLM provider.
- Secrets live only in environment variables or the git-ignored `.env`. They are never in source, logs or the browser.

**Architecture decisions** (`docs/architecture/decisions/`):

| ADR | Decision |
|---|---|
| 0001 | Modular monolith, not microservices |
| 0002 | Spring Boot 4.1 (3.x no longer gets open-source fixes) |
| 0003 | JWT authentication: HS256 access tokens, BCrypt, FARMER self-registration |
| 0004 | Backend → ML service authentication: shared `X-Internal-Api-Key` (≥ 32 characters, constant-time check), loopback binding; mTLS later |
| 0005 | Crop model and dataset: public Crop Recommendation dataset (Apache 2.0), Random Forest / XGBoost, `DEMO_PUBLIC_DATASET` label |
| 0006 | LLM provider and RAG: OpenAI via Spring AI (switched from Claude on 2026-12-19); in-process e5 embeddings; pgvector |
| 0007 | Prompt-injection and tool policy: read-only, farmer-scoped tools; retrieved text treated as untrusted |
| 0008 | Angular frontend |

---

## 5. Repository layout

```
agrigenius/
├─ CLAUDE.md                 rules for AI coding sessions (read first)
├─ AI_CONTEXT.md             short, self-contained brief for any AI assistant
├─ README.md, START_HERE.md  overview and starter-pack notes
├─ .env.example              every environment variable name with safe placeholders
├─ .github/workflows/        backend-tests.yml, frontend-tests.yml, ml-service-tests.yml
├─ .claude/                  Claude Code commands and agent definitions
├─ infra/docker-compose.yml  PostgreSQL 17 + pgvector (loopback only)
├─ knowledge/                chatbot knowledge base: manifest + 34 Wikipedia articles (en, te)
├─ backend/                  Spring Boot app (package com.agrigenius)
│  └─ src/main/java/com/agrigenius/
│     ├─ identity/           login, JWT issuing, throttling
│     ├─ farmer/             registration, profile view/edit
│     ├─ recommendation/     crop recommendation requests, results, history
│     ├─ chat/               chat sessions, messages, assistant, tools, limits
│     ├─ knowledge/          document ingestion, chunking, retrieval (pgvector)
│     ├─ reminder/           farm reminders + due-scanner
│     ├─ notification/       in-app notifications
│     ├─ integration/        ML service client
│     ├─ config/             security, CORS, OpenAPI, properties
│     └─ common/             error (ApiException, GlobalExceptionHandler), security, validation
│  └─ src/main/resources/db/migration/  V1–V5 + afterMigrate.sql
├─ frontend/                 Angular app
│  ├─ vercel.json            Vercel output folder + SPA rewrite
│  ├─ proxy.conf.json        dev proxy /api → http://localhost:8080
│  └─ src/app/
│     ├─ core/  api · auth · i18n · notifications · validation
│     ├─ features/  auth · dashboard · profile · recommendations · chat · reminders
│     └─ shared/  field-error · state-views · notification-bell
├─ ml-service/               FastAPI ML service
│  ├─ app/  api · core · crop_recommendation · security
│  ├─ training/              reproducible training script (seed 42)
│  ├─ data/raw/              Crop_recommendation.csv (Apache 2.0, checksum in NOTICE)
│  ├─ models/                generated model artifacts (not committed)
│  └─ tests/
└─ docs/                     specification, status, architecture, API, database, ML, engineering
```

Backend modules follow `api` (controllers, DTOs) → `application` (services) → `domain` (entities) → `infrastructure` (repositories). Modules call each other only through `application` services.

---

## 6. Features in detail

### 6.1 Registration, login and profile — done
- `POST /api/auth/register` creates a FARMER user and a profile in one transaction and returns `201` without a token.
- `POST /api/auth/login` takes an Indian mobile number (normalised to `+91…`) and a password, and returns a 30-minute HS256 JWT.
  - Claims: `iss`, `aud`, `sub` (user UUID), `roles`, `iat`, `nbf`, `exp`, `jti`. No personal data is in the token.
- `GET /api/farmers/me` returns the profile. `PUT /api/farmers/me` edits it; the mobile number cannot change and email must be unique.
- Passwords are stored as BCrypt hashes (cost 12, `{bcrypt}` prefix).
- Throttling: 5 failed logins per number and 20 auth requests per IP per 15 minutes, returning `429` with `Retry-After`.
- The backend connects as a least-privilege role (`DB_USERNAME`) that can only read and write data. Flyway runs as the owner.
- **Not built:** password recovery, refresh tokens (decision D1), farms and plots CRUD (decision Q2).

### 6.2 AI crop recommendation — done
- Endpoints: `POST /api/recommendations`, `GET /api/recommendations/history`, `GET /api/recommendations/{id}`. Owner-only; another farmer's id returns 404.
- Inputs are N, P, K, pH, temperature, humidity and rainfall, validated against the ranges in the API contract.
- **Output:** the top 5 crops, each with:
  - probability, suitability score and confidence (HIGH ≥ 0.60, MEDIUM ≥ 0.30, LOW < 0.30)
  - an explanation and comparisons against the training ranges
  - warnings when inputs fall outside the training range
  - an expert (KVK) advisory when confidence is low
- Economics is reported as unavailable, since there is no verified market data. Results are labelled `DEMO_PUBLIC_DATASET`.
- Every request stores the input snapshot, model name, version and SHA-256, and timestamps.
- **ML model 1.0.0:** Random Forest on the public dataset (2,200 rows, 22 crops, Apache 2.0).
  - CV macro-F1 is 0.9937 and hold-out macro-F1 is 0.9932.
  - It is **not field-validated**, and the near-perfect scores reflect a clean demo dataset.
- **ML service endpoints:** `GET /health`, `GET /health/ready`, `POST /v1/crop-recommendation/predict`, `GET /v1/crop-recommendation/model`.
  - All need the `X-Internal-Api-Key` header.
  - The model file is checksum-verified before loading and is generated locally or in CI, never committed.
- Limit: 30 requests per user per hour.

### 6.3 AI agriculture chatbot — built, off until an API key is set
- Spring AI with OpenAI (`gpt-5.4-mini`, reasoning effort low, at most 1,024 output tokens), using RAG over pgvector with multilingual e5 embeddings.
- Endpoints: `POST/GET /api/chat/sessions`, `GET/DELETE /api/chat/sessions/{id}`, `GET/POST /api/chat/sessions/{id}/messages`. Owner-only.
- **Answer statuses:**

  | Status | When |
  |---|---|
  | OK | Answered with source citations |
  | NO_SOURCES | Nothing relevant was retrieved; the farmer is referred to KVK |
  | REFUSED | The question is out of scope |
  | FAILED | The provider failed; the API returns `503 CHAT_PROVIDER_UNAVAILABLE` |

- **Without `CHAT_PROVIDER=openai` and `OPENAI_API_KEY`, chat returns `503 CHAT_DISABLED` and stores nothing.**
- Tools are read-only and scoped to the farmer. They take no user id. Retrieved text and tool output are wrapped as untrusted data, and the injection test cases pass.
- **Limits:**
  - 20 messages per 10 minutes and 40 per day per farmer
  - a global daily token budget
  - messages of 1–2,000 characters, 200 per session, 50 active sessions
- **Still open:**
  - the live test against the real model (about $1 approved, needs the API key)
  - choosing real knowledge documents (decision C3)
  - tuning `CHAT_SIMILARITY_THRESHOLD` (0.75 is too permissive)

### 6.4 Alarm and reminder system — done
- **Categories:** irrigation, fertilizer, pesticide, weed management, crop inspection, soil testing, harvesting, sowing, general, custom.
- **Each reminder has:** a title, description, crop, date, time and time zone, status (PENDING/COMPLETED/CANCELLED) and priority (LOW/MEDIUM/HIGH).
- **Reminder API:**
  - `POST/GET /api/reminders`
  - `GET /api/reminders/today`, `/upcoming`, `/overdue`, `/summary`
  - `GET/PUT/DELETE /api/reminders/{id}`
  - `POST /api/reminders/{id}/complete`, `/cancel`, `/reopen`
- **Notification API:** `GET /api/notifications`, `GET /api/notifications/unread-count`, `POST /api/notifications/{id}/read`, `POST /api/notifications/read-all`.
- **Background scanner:**
  - runs every minute
  - locks due rows with `FOR UPDATE SKIP LOCKED` and inserts notifications idempotently (one per reminder and time)
  - catches up after a restart
  - never fires for completed or cancelled reminders
- **UI:** a `/reminders` page with counts, tabs, search and filters; create, edit and detail pages; a dashboard card; and a header bell that polls every 60 seconds, with optional browser alerts while the tab is open.
- **Limits:**
  - no alert when the browser is closed (push notifications are not built)
  - up to about 2 minutes of delay
  - no repeating reminders or snooze
  - the crop is free text
  - English-only strings
- Details: [`docs/AGRI_GENIUS_ALARM_SYSTEM.md`](AGRI_GENIUS_ALARM_SYSTEM.md).

### 6.5 Angular UI — done for the features above
- **Routes:**

  | Route | Page |
  |---|---|
  | `/login`, `/register` | Sign in, create account |
  | `/dashboard` | Overview |
  | `/profile` | View and edit profile |
  | `/recommendations`, `/recommendations/new`, `/recommendations/:id` | Crop advice history, form, result |
  | `/chat` | Chatbot |
  | `/reminders`, `/reminders/new`, `/reminders/:id`, `/reminders/:id/edit` | Reminders |

  All routes except login and register need sign-in.
- The token is kept in memory and `sessionStorage`, with automatic sign-out when it expires. An interceptor adds the Bearer header, and a 401 signs the user out.
- Translation runs on signals. English is complete; `hi`, `te`, `kn` and `ta` are drafts that fall back to English and need native review.
- **Design:**
  - dark green, leaf green and white, in plain SCSS (`src/styles.scss`) with no UI library
  - mobile-first and accessible: labels, aria-live and focus handling
  - loading, empty, error and success states on every page

### 6.6 Weather forecast and alerts — not started
Planned for after farms CRUD, since it needs farm coordinates. The plan is in [`docs/AGRI_GENIUS_FUTURE_ROADMAP.md`](AGRI_GENIUS_FUTURE_ROADMAP.md) §11.1.

---

## 7. Database (PostgreSQL 17 + pgvector, Flyway)

| Migration | Tables |
|---|---|
| V1 | `CREATE EXTENSION vector` |
| V2 | `users` (UUID, unique mobile, unique lowercase email, role, status), `farmer_profiles` (1:1) |
| V3 | `crops` (22 seeded), `crop_recommendation_requests`, `crop_recommendation_results` |
| V4 | `chat_sessions`, `chat_messages`, `chat_usage_daily`, `knowledge_documents`, `knowledge_chunks` (vector(384), HNSW index) |
| V5 | `reminders`, `notifications` (unique `(reminder_id, scheduled_for)`) |
| `afterMigrate.sql` | Creates or updates the least-privilege app role and grants data-only access after every migration |

**Rules:**
- Never edit an existing migration. The next one is **V6**.
- Hibernate only validates the schema. Flyway `clean` is disabled.
- Diagram and relationships: [`docs/database/ERD.md`](database/ERD.md).

---

## 8. API conventions

- Base path `/api`; JSON only; Bearer JWT.
- Every API path except register and login needs the FARMER role.
- The user id always comes from the token, never from the request. Another farmer's resource returns `404`.
- Errors are RFC 9457 `application/problem+json`, with a stable `code`, a `requestId` and field errors on validation failures.
- Paged lists return `{ items, page, size, totalItems, totalPages }` (`PageResponse` in `recommendation.api.dto`, reused by other modules), with the page size clamped.
- Operations endpoints:
  - `/actuator/health`, `/actuator/health/liveness`, `/actuator/health/readiness` and `/actuator/info` are public.
  - Swagger UI (`/swagger-ui.html`) is available only in the `local` profile.
- Full contract with every endpoint and error code: [`docs/api/API_CONTRACT.md`](api/API_CONTRACT.md).

---

## 9. Configuration (names only; never commit values)

**Root `.env`** (template in `.env.example`):

| Group | Variables |
|---|---|
| Database | `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_PORT`, `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USERNAME`, `DB_PASSWORD`, `DB_MANAGE_APP_ROLE` |
| Auth | `JWT_ISSUER`, `JWT_SECRET` (required, base64 of ≥ 32 bytes), `JWT_ACCESS_TOKEN_MINUTES`, `JWT_REFRESH_TOKEN_DAYS` (unused) |
| Server | `SERVER_PORT`, `CORS_ALLOWED_ORIGINS`, `SPRING_PROFILES_ACTIVE` (not read from `.env`; pass it on the command line) |
| ML service | `ML_SERVICE_BASE_URL`, `ML_SERVICE_CONNECT_TIMEOUT`, `ML_SERVICE_READ_TIMEOUT`, `ML_SERVICE_API_KEY` (required; must equal `ML_INTERNAL_API_KEY`) |
| Chatbot | `CHAT_PROVIDER`, `OPENAI_API_KEY`, `CHAT_MODEL`, `CHAT_EFFORT`, `CHAT_MAX_OUTPUT_TOKENS`, `CHAT_MESSAGES_PER_10_MIN`, `CHAT_DAILY_MESSAGE_LIMIT`, `CHAT_DAILY_TOKEN_BUDGET`, `CHAT_SIMILARITY_THRESHOLD`, `EMBEDDING_PROVIDER`, `VECTOR_STORE_TYPE`, `EMBEDDING_MODEL_CACHE_DIR` |
| Reminders | `REMINDER_SCANNER_ENABLED`, `REMINDER_SCAN_INTERVAL`, `REMINDER_DEFAULT_TIME_ZONE` |
| Reserved for later | `WEATHER_API_KEY`, `LLM_PROVIDER`, `LLM_API_KEY`, `FIREBASE_CREDENTIALS_PATH` |

**`ml-service/.env`:** `ML_APP_ENV`, `ML_SERVICE_NAME`, `ML_SERVICE_VERSION`, `ML_HOST`, `ML_PORT`, `ML_LOG_LEVEL`, `ML_INTERNAL_API_KEY`, `ML_MODEL_DIR`, `ML_CROP_MODEL_VERSION`.

Each variable's purpose and default is in [`docs/engineering/DEVELOPMENT.md`](engineering/DEVELOPMENT.md).

---

## 10. Running locally (Windows, four terminals from `C:\dev\agrigenius`)

| Part | Port | Command |
|---|---|---|
| Database | 5432 | `docker compose --env-file .env -f infra/docker-compose.yml up -d` |
| ML service | 8001 | `cd ml-service; .venv\Scripts\python.exe -m app` |
| Backend | 8080 | `cd backend; .\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=local"` |
| Website | 4200 | `cd frontend; $env:NG_CLI_ANALYTICS='false'; npx.cmd ng serve`, then open http://localhost:4200 |

The ML model must be trained once:

```
cd ml-service
.venv\Scripts\python.exe -m training.train_crop_model --csv data/raw/Crop_recommendation.csv --out models/crop_recommendation --version 1.0.0 --data-label DEMO_PUBLIC_DATASET --seed 42
```

---

## 11. Tests and CI

| Component | Command | Last result |
|---|---|---|
| Backend (needs Docker for Testcontainers) | `cd backend; .\mvnw.cmd -B verify` | 386 tests, 0 failures |
| Frontend | `cd frontend; npx.cmd ng test --watch=false` and `npx.cmd ng build` | 73 passed; build OK |
| ML service | `cd ml-service; .venv\Scripts\python.exe -m pytest -q` | 73 passed |
| Live LLM evaluation (opt-in, costs money) | tag `live-llm`, excluded from `verify` and CI | not yet run (no key) |

**CI on GitHub Actions** runs on every PR to `main` and every push to `main`:

| Workflow | What it runs |
|---|---|
| `backend-tests.yml` | `mvn verify` on Java 21 |
| `frontend-tests.yml` | `npm ci`, tests and build on Node 24 |
| `ml-service-tests.yml` | pytest on Python 3.12, a dataset checksum check, and retraining with a 0.90 macro-F1 floor |

---

## 12. Deployment status

| Part | Where | Status |
|---|---|---|
| Website (Angular) | Vercel project `agrigenius`, production domain **https://agrigenius-six.vercel.app** | **Live.** Builds from `main` with root directory `frontend`, output `dist/frontend/browser` and every route rewritten to `index.html`. Preview deployments sit behind Vercel login (Deployment Protection). |
| Backend (Spring Boot) | Developer machine only | **Not deployed.** Vercel cannot host it. |
| Database (PostgreSQL + pgvector) | Docker on the developer machine | **Not deployed** |
| ML service (FastAPI) | Developer machine only | **Not deployed** |

**Consequence:** on the Vercel site the pages load, but sign-in and every feature that calls `/api` fail, because no backend is reachable.

To make it work online you need to:
1. Host the backend, PostgreSQL with pgvector, and the ML service on a platform that runs Java, Python and Docker.
2. Point the website at that backend, with a Vercel rewrite of `/api/*` to the backend URL or a configurable API base URL.
3. Add the Vercel domain to `CORS_ALLOWED_ORIGINS`.
4. Set every secret in that platform's environment settings.

---

## 13. Approved decisions (summary)

| Area | Decisions |
|---|---|
| Authentication (D1–D8) | Password recovery and refresh tokens **deferred**; login by mobile number; 30-minute token; one role per user; in-memory throttling, no lockout; register returns 201 without a token; `code` on every error; least-privilege DB role |
| Crop recommendation (Q1–Q8) | Public dataset labelled demo; farms CRUD deferred (`farm_id` nullable); unused inputs stored but listed as not used; weather typed in by the farmer until the weather module exists; no economics; shared internal API key; confidence thresholds 0.60 / 0.30 |
| Chatbot (C1–C9) | OpenAI via Spring AI (`gpt-5.4-mini`, reasoning effort low; switched from Claude 2026-12-19); in-process e5 embeddings; owner chooses knowledge sources with a licence allowlist; non-streaming JSON; only general, sourced fertilizer and market information; weather tool comes with M4; chat text goes to OpenAI (disclosure needed); about $1 approved for live tests; limits 20 per 10 minutes, 40 per day, 1,024 tokens |

Full tables: [`docs/PROJECT_STATUS.md`](PROJECT_STATUS.md).

---

## 14. Known gaps, limitations and next steps

### What is missing or limited
1. **Backend not hosted.** The live website has no working API (§12).
2. **Chatbot is off.** It needs `OPENAI_API_KEY`, a live evaluation, real knowledge documents with approved licences, and a tuned similarity threshold.
3. **Phase 1 items not built:**
   - farms and plots CRUD (needed by weather)
   - password recovery
   - refresh tokens
   - weather forecast and alerts (M4)
4. **Crop model is demo-only.** It was trained on a public dataset and is not field-validated.
5. **Translations.** The `hi`, `te`, `kn` and `ta` strings are drafts. The reminder and notification screens are English-only.
6. **Reminders.** No push notifications when the browser is closed, no repeating reminders or snooze, no link to farms, and no notification clean-up job.
7. **Single-instance assumptions.** Throttles are in memory and would need Redis to scale out.
8. **Testing gaps.** No browser end-to-end suite (Playwright/Cypress), automated accessibility audit or load tests.
9. **Housekeeping:**
   - Old local branches and `worktree-agent-*` worktrees could be cleaned up.
   - `RUN_AGRIGENIUS.txt` is the plain-text copy of `docs/RUN_GUIDE.md` (beginner run guide with one-click scripts).
   - `docs/PROJECT_STATUS.md` needs its stage summary refreshed.

### Recommended next steps
1. Decide where to host the backend, database and ML service, then connect the Vercel site to it.
2. Add `OPENAI_API_KEY`, run the live chatbot check, choose knowledge sources and ingest them.
3. Build farms and plots CRUD, then weather forecast and alerts, which closes Phase 1. Password recovery and refresh tokens follow.
4. Add a browser end-to-end test of the main farmer journey.
5. Hold the Phase 1 exit review with the owner, then follow the Phase 2 plan. Its order is: weather → lifecycle → expenses → soil → irrigation → market → disease.

---

## 15. Where to find more detail

| Topic | Document |
|---|---|
| Product scope (all phases) | [`docs/PROJECT_SPEC.md`](PROJECT_SPEC.md) |
| Milestones and delivery workflow | [`docs/IMPLEMENTATION_PLAN.md`](IMPLEMENTATION_PLAN.md) |
| Status, evidence and decisions | [`docs/PROJECT_STATUS.md`](PROJECT_STATUS.md) |
| Stage 2 and 3 designs | [`docs/AGRI_GENIUS_FUTURE_ROADMAP.md`](AGRI_GENIUS_FUTURE_ROADMAP.md) |
| Reminders and notifications | [`docs/AGRI_GENIUS_ALARM_SYSTEM.md`](AGRI_GENIUS_ALARM_SYSTEM.md) |
| Architecture and trust boundaries | [`docs/architecture/SYSTEM_ARCHITECTURE.md`](architecture/SYSTEM_ARCHITECTURE.md) |
| Architecture decisions | [`docs/architecture/decisions/`](architecture/decisions/) |
| API contract and error codes | [`docs/api/API_CONTRACT.md`](api/API_CONTRACT.md) |
| Backend ↔ ML contract fixtures | [`docs/api/contracts/crop-recommendation/`](api/contracts/crop-recommendation/) |
| Database ERD | [`docs/database/ERD.md`](database/ERD.md) |
| ML model card and dataset | [`docs/ml/MODEL_CARDS.md`](ml/MODEL_CARDS.md) |
| Knowledge-source candidates | [`docs/knowledge/CANDIDATE_SOURCES.md`](knowledge/CANDIDATE_SOURCES.md) |
| Setup, variables, troubleshooting | [`docs/engineering/DEVELOPMENT.md`](engineering/DEVELOPMENT.md) |
