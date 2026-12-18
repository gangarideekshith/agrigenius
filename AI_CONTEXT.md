# AI_CONTEXT – AgriGenius project brief for AI assistants

> Give this file to any AI assistant before asking it to work on AgriGenius. It is self-contained: read it top to bottom, then inspect the real files before changing anything.
> Snapshot: `main` @ `090c127`, 2026-12-19. Full detail: `docs/PROJECT_HANDBOOK.md`. Working rules: `CLAUDE.md`.

---

## 1. What this project is

**AgriGenius** is an AI-powered agriculture web platform for Indian farmers. Its languages are English, Hindi, Telugu, Kannada and Tamil.

- **Monorepo** with three apps:
  - `frontend/`: Angular 22
  - `backend/`: Spring Boot 4.1.2, Java 21
  - `ml-service/`: Python FastAPI
- **Database:** PostgreSQL 17 with pgvector.
- **Repository:** GitHub `gangarideekshith/agrigenius`, default branch `main`, one pull request per feature.

**Built and working:**
- farmer registration, login (JWT) and profile view and edit
- AI crop recommendation (ML model)
- AI agriculture chatbot with RAG; uses OpenAI (ChatGPT); **disabled until `CHAT_PROVIDER=openai` and `OPENAI_API_KEY` are set**
- reminders and alarms with in-app notifications
- Angular UI for all of these

**Not built yet:**
- farms and plots CRUD
- password recovery and refresh tokens
- weather forecast and alerts
- every Phase 2 and Phase 3 module: disease detection, soil, irrigation, crop lifecycle, market prices, expenses, government schemes, marketplace, admin dashboard, expert dashboard

---

## 2. Tech stack (exact versions)

| Part | Stack |
|---|---|
| Frontend | Angular **22.2.6** (CLI/build 22.2.7), TypeScript **6.0.3**, RxJS **7.8.2**, Vitest **5.1.0** + jsdom 30.1.3, Prettier 3.10.1, npm **11.17.0**, Node **24** |
| Backend | Java **21**, Spring Boot **4.1.2**, Spring AI **2.0.2** (OpenAI starter + pgvector store), springdoc-openapi **3.2.0**, Maven **3.9.16** via wrapper, Hibernate 7 (validate only), Flyway, Spring Security OAuth2 Resource Server (HS256 JWT), BCrypt 12, JUnit 6 + Mockito + Testcontainers |
| ML service | Python **3.12**, FastAPI **0.163.1**, Uvicorn 0.54.0, pydantic 2.14.3, pydantic-settings 2.16.3, scikit-learn **1.9.1**, XGBoost **3.4.1**, NumPy 2.5.5, pandas 3.1.1, pytest 9.2.0 |
| Database | PostgreSQL **17** + pgvector **0.8.7** (Docker image `pgvector/pgvector:0.8.7-pg17`) |
| AI | OpenAI `gpt-5.4-mini` (reasoning effort low, `CHAT_MODEL`) through Spring AI; embeddings `intfloat/multilingual-e5-small` ONNX (384 dims), run inside the backend |
| CI | GitHub Actions: backend `mvn verify`, frontend tests + build, ML pytest + dataset checksum + retrain |
| Hosting | Website only, on Vercel: https://agrigenius-six.vercel.app (`frontend/vercel.json`). **Backend, database and ML service are not hosted anywhere yet.** |

Do not upgrade major versions or swap frameworks without explaining the impact and getting the owner's approval.

---

## 3. Architecture

```
Angular SPA ──/api (JWT)──► Spring Boot modular monolith ──► PostgreSQL + pgvector
                                 ├──(X-Internal-Api-Key)──► FastAPI ML service (private, 127.0.0.1:8001)
                                 ├──► OpenAI (ChatGPT) via Spring AI (optional)
                                 └──► @Scheduled reminder scanner → notifications
```

- The browser talks only to Spring Boot. The ML service and LLM are reachable only from the backend. Never expose them or any secret to the browser.
- The backend is a modular monolith in package `com.agrigenius` with these modules: `identity`, `farmer`, `recommendation`, `chat`, `knowledge`, `reminder`, `notification`, `integration`, `config`, `common`.
- Each module is layered `api` (controllers + DTO records) → `application` (services, transactions) → `domain` (JPA entities, enums) → `infrastructure` (Spring Data repositories). Cross-module calls go through `application` services only.

**Ports:**

| Service | Port |
|---|---|
| Database | 5432 (loopback only) |
| ML service | 8001 |
| Backend | 8080 |
| Angular dev server | 4200 (proxies `/api` to 8080) |

---

## 4. Folder map (where to look)

| Need | Path |
|---|---|
| Backend entry and modules | `backend/src/main/java/com/agrigenius/` |
| Security rules (URL → role) | `backend/src/main/java/com/agrigenius/config/SecurityConfig.java` |
| Error handling | `backend/.../common/error/` (`ApiException`, `GlobalExceptionHandler`) |
| Backend config | `backend/src/main/resources/application.yml` (reads the root `.env`); test overrides in `src/test/resources/application-test.yml` |
| DB migrations | `backend/src/main/resources/db/migration/` V1–V5 + `afterMigrate.sql` |
| Backend tests | `backend/src/test/java/com/agrigenius/` |
| Angular routes | `frontend/src/app/app.routes.ts` |
| API client and models | `frontend/src/app/core/api/api.services.ts`, `models.ts` |
| Auth, interceptors, guard | `frontend/src/app/core/auth/` |
| Translations | `frontend/src/app/core/i18n/` + `frontend/src/assets/i18n/{en,hi,te,kn,ta}.json` |
| Pages | `frontend/src/app/features/{auth,dashboard,profile,recommendations,chat,reminders}/` |
| Shared UI | `frontend/src/app/shared/` (field errors, loading/error/empty views, notification bell) |
| Global styles | `frontend/src/styles.scss` (dark green / leaf green / white, no UI library) |
| ML app, training, tests | `ml-service/app/`, `ml-service/training/`, `ml-service/tests/` |
| Environment variable names | `.env.example` (root) and `ml-service/.env.example` |
| Docs | `docs/` (see the list in §11) |

---

## 5. Data model (current tables)

| Table | Meaning |
|---|---|
| `users` | Account: UUID, mobile number (unique, `+91…`), email (optional, unique), role, status, BCrypt hash |
| `farmer_profiles` | 1:1 with users: name, language, state, district, village, etc. |
| `crops` | 22 seeded crops |
| `crop_recommendation_requests` / `_results` | Input snapshot, model name, version and SHA-256, status; top 5 ranked candidates |
| `chat_sessions` / `chat_messages` / `chat_usage_daily` | Farmer-owned chat history and usage limits |
| `knowledge_documents` / `knowledge_chunks` | RAG documents; `vector(384)` with an HNSW index |
| `reminders` | Farmer reminders: category, crop, `scheduled_at`, time zone, status, priority, `notified_at` |
| `notifications` | In-app notifications; unique `(reminder_id, scheduled_for)` |

**Roles enum:** FARMER, ADMIN, AGRICULTURAL_EXPERT, BUYER, VENDOR. Only FARMER can be created (self-registration).

---

## 6. API summary (all under `/api`, JSON)

| Area | Endpoints | Access |
|---|---|---|
| Auth | `POST /auth/register`, `POST /auth/login` | public, throttled |
| Profile | `GET /farmers/me`, `PUT /farmers/me` | FARMER |
| Crop advice | `POST /recommendations`, `GET /recommendations/history`, `GET /recommendations/{id}` | FARMER, own data only |
| Chat | `POST/GET /chat/sessions`, `GET/DELETE /chat/sessions/{id}`, `GET/POST /chat/sessions/{id}/messages` | FARMER, own data only |
| Reminders | `POST/GET /reminders`, `GET /reminders/{today,upcoming,overdue,summary}`, `GET/PUT/DELETE /reminders/{id}`, `POST /reminders/{id}/{complete,cancel,reopen}` | FARMER, own data only |
| Notifications | `GET /notifications`, `GET /notifications/unread-count`, `POST /notifications/{id}/read`, `POST /notifications/read-all` | FARMER, own data only |
| Health | `/actuator/health` (+ `/liveness`, `/readiness`), `/actuator/info`; Swagger UI only in the `local` profile | public |

**Private ML service:** `GET /health`, `GET /health/ready`, `POST /v1/crop-recommendation/predict`, `GET /v1/crop-recommendation/model`. All require the `X-Internal-Api-Key` header.

Full contract and error codes: `docs/api/API_CONTRACT.md`.

---

## 7. Rules you must follow

### Security and data
- The user id **always comes from the JWT**, never from the request body or path. Another farmer's resource returns **404**. Every new endpoint needs a role rule in `SecurityConfig` and an ownership check in the service.
- Validate all input (Jakarta Validation on DTO records, plus service checks).
- Return errors as problem+json by throwing a subclass of `ApiException`, whose protected constructor takes `(HttpStatus, code, title, detail)`, for example `ReminderException`'s static factories. Give every error a stable `code`, and add new codes to `docs/api/API_CONTRACT.md` and the frontend error mapping.
- Never put secrets in code, logs, docs or the frontend. Only `.env.example` holds placeholders. Never log passwords, tokens, mobile numbers or chat text.
- Never fabricate live weather, market prices, scheme eligibility or scientific advice. Show source and time for external data, and label demo data. Low-confidence AI output must include expert escalation.

### Database
- **Never edit an existing migration.** Add a new `V6__description.sql`, `V7__…` and so on.
- Hibernate is set to `validate`, so entities must match the migration exactly.
- New tables need no extra grants: `afterMigrate.sql` grants the app role access to all tables.
- When the schema changes, update the exact migration and table lists in `ApplicationIntegrationTest`.

### Backend code style
- Use DTOs as Java `record`s, with `@Transactional` services and `JpaSpecificationExecutor` for filtered lists.
- Truncate `Clock`-based timestamps to MICROS.
- For paging, reuse `PageResponse` and clamp the page size.

### Frontend code style
- Use standalone components with OnPush (the Angular 22 default), signals and lazy routes with `authGuard`.
- Add every UI string to `assets/i18n/en.json` and use the `t` pipe. Missing keys fall back to English.
- Every page needs loading, empty, error and success states. It must be mobile-first and accessible: labels, aria and keyboard support.
- Specs use Vitest and `HttpTestingController`. Match URLs with query parameters using a predicate (`r => r.url === '...'`).

### Process
- Phase 2 and Phase 3 modules **need explicit owner approval** before you start them. Do not drop or reorder product requirements.
- Work in small, verified steps on a feature branch, with one PR per feature.
- **Do not commit, push, merge, deploy, delete data or spend money without the owner's approval.**
- Add tests with every feature and run the full suites before calling it done. Never claim a test passed without running it.
- Keep the docs current: `docs/PROJECT_STATUS.md`, `API_CONTRACT.md`, `ERD.md`, `DEVELOPMENT.md`, and an ADR for any significant decision.

---

## 8. How to run and test (Windows PowerShell, repo root `C:\dev\agrigenius`)

**One-click (Windows):** `Setup AgriGenius (first time).bat` once, then `Start AgriGenius.bat` / `Check AgriGenius.bat` / `Stop AgriGenius.bat` (scripts in `scripts/windows/`; beginner guide `docs/RUN_GUIDE.md`). The scripts set `JAVA_HOME` (JDK 21) and the Java temp-folder fix themselves, never print secrets, and `stop` never deletes data.

**Run by hand:**

```powershell
docker compose --env-file .env -f infra/docker-compose.yml up -d                  # database
cd ml-service; .venv\Scripts\python.exe -m app                                      # ML service :8001
cd backend;   .\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=local"         # backend :8080
cd frontend;  $env:NG_CLI_ANALYTICS='false'; npx.cmd ng serve                       # website :4200
```

**Test:**

```powershell
cd backend;    .\mvnw.cmd -B verify                    # 386 tests (needs Docker)
cd frontend;   npx.cmd ng test --watch=false; npx.cmd ng build   # 73 tests + build
cd ml-service; .venv\Scripts\python.exe -m pytest -q   # 73 tests
```

**Prerequisites:**
- JDK 21 with `JAVA_HOME` set to it, Docker Desktop, Node 24, and the Python 3.12 venv.
- A root `.env` (copy `.env.example`) with at least `POSTGRES_*`, `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET` and `ML_SERVICE_API_KEY`.
- `ml-service/.env` with `ML_INTERNAL_API_KEY`, which must equal `ML_SERVICE_API_KEY`.

**Machine quirk:** set `JDK_JAVA_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\dev\tmp`.

---

## 9. Current state and known problems

1. **The live site (Vercel) cannot sign in.** No backend is hosted. The frontend calls relative `/api`, so hosting the backend also needs a Vercel `/api` rewrite or an API base URL, plus CORS for the Vercel domain.
2. **Chatbot works locally** on the free Gemini tier with 34 Wikipedia articles (English + Telugu, CC BY-SA 4.0) in `knowledge/`. Still needed: a live evaluation on the gold set, a tuned `CHAT_SIMILARITY_THRESHOLD`, and Indian institutional sources once licensed.
3. **Crop model is demo-only.** It uses a public dataset and is not field-validated.
4. **Translations.** The `hi`, `te`, `kn` and `ta` strings are drafts. The reminder screens are English-only.
5. **Reminders.** No push notifications when the browser is closed, no repeating reminders or snooze, and the crop is free text with no farm link.
6. **Limits.** Throttles are in memory (one instance). There is no end-to-end browser test suite.

---

## 10. Recommended next tasks (in order)

1. Host the backend, PostgreSQL with pgvector, and the ML service, then connect the Vercel website to them.
2. Evaluate the chatbot on the gold set, tune the threshold, and add licensed Indian sources (Vikaspedia, TNAU, ICAR need permission).
3. Build **farms and plots CRUD** (with coordinates), then **weather forecast and alerts**, which completes Phase 1. Password recovery and refresh tokens follow.
4. Add a Playwright end-to-end test of the farmer journey.
5. Hold the Phase 1 review with the owner. Phase 2 then goes in this order: weather → crop lifecycle → expenses → soil → irrigation → market → disease (designs in `docs/AGRI_GENIUS_FUTURE_ROADMAP.md`).

---

## 11. Documents to read for a given task

| Task | Read |
|---|---|
| Any task | `CLAUDE.md`, `docs/PROJECT_STATUS.md`, this file |
| Product scope | `docs/PROJECT_SPEC.md` |
| New feature design (Phase 2/3) | `docs/AGRI_GENIUS_FUTURE_ROADMAP.md` |
| Endpoints and error codes | `docs/api/API_CONTRACT.md` |
| Tables and relations | `docs/database/ERD.md` |
| Setup, variables, troubleshooting | `docs/engineering/DEVELOPMENT.md` |
| Architecture and decisions | `docs/architecture/SYSTEM_ARCHITECTURE.md`, `docs/architecture/decisions/ADR-*.md` |
| ML model and dataset | `docs/ml/MODEL_CARDS.md` |
| Reminders and notifications | `docs/AGRI_GENIUS_ALARM_SYSTEM.md` |

---

## 12. Task template (copy, fill in, paste to the AI)

```
Project: AgriGenius (read AI_CONTEXT.md and CLAUDE.md first; inspect the real code before changing it).
Task: <what to build or fix>
Scope: <in scope> / Not in scope: <out of scope>
Acceptance criteria:
- <observable result 1>
- <observable result 2>
Constraints: follow AI_CONTEXT.md §7; new Flyway migration if the schema changes; tests for backend and frontend;
update docs/PROJECT_STATUS.md and the API contract; do not commit, push or deploy without my approval.
Report: files changed, commands run, test results, remaining risks.
```
