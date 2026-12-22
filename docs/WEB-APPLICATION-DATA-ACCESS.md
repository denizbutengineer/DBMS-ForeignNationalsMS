# Web Application – Database Access Contract

## Application boundary

- `Frontend/src` is the React application, `Backend/src` the Express API, `database/` the PostgreSQL schema.
- All browser requests use the same-origin `/api` prefix. During development Vite proxies `/api` to Express. In production Express serves `Frontend/dist` and the API from one origin.
- The browser never connects to PostgreSQL. Only the Backend holds database credentials.

## How the Backend reaches the database

The Backend connects directly with the `pg` package through the shared pool in `Backend/src/config/db.js`. There is no separate database HTTP service.

| Schema | Contents | Used by the API for |
|---|---|---|
| `ENTITY` | Foreigners, travel documents, travel records, visas and permits, restrictions, residency, extra information, permit types | Reads and guarded writes |
| `RELATION` | Link tables (has travel document, used in travel, updates, …) | Reads and guarded writes |
| `APP_INTERNAL` | System users, system query logs, procedure B.8 `Log_Query` | Sign-in, user admin, audit |
| `API_INTERNAL` | Views C.0–C.9, functions A.1–A.8, procedures B.4–B.13 | Read models and business operations |

Rules the API relies on:

- **Officer context.** Every write runs in a transaction that first calls `set_config('fnms.staff_id', <staff id>, true)` (`withStaffTransaction`). Triggers use it to record who changed what (T.6) and to check the officer's role (T.8). Without a context (DBA, DbGate, install scripts) the role checks are skipped.
- **Border movements** go only through procedures `Register_Border_Entry` (B.5) and `Register_Border_Exit` (B.6). The entry ban (T.4), open-cycle checks (T.2) and the deferred exit consistency checks (T.9) run inside these calls.
- **Citizenship transition** goes through `Process_Citizenship_Transition` (B.7); it deletes the person and all related records through the cascades (D.0–D.5).
- **Query audit.** Each SQL statement the API runs is recorded with `CALL APP_INTERNAL.Log_Query(staff_id, sql)` (B.8). The audit call is best-effort and does not hold the business request's connection.
- **Read models.** The dashboard reads `Operational_Statistics` (C.9), travel history reads `Foreigner_Travel_History` (C.2), the checkpoint summary reads `Border_Checkpoint_Overview` (C.8).
- **Types.** `DATE` values are returned as `YYYY-MM-DD` text (custom type parser), timestamps as ISO 8601 UTC.

### Error contract

Database rules raise SQLSTATE codes that `Backend/src/utils/dbErrors.js` maps to HTTP responses; the database message is passed through.

| Code | HTTP | Meaning |
|---|---|---|
| `FN001` | 404 | Record not found |
| `FN002` | 400 | Validation failed |
| `FN003` | 403 | Entry restricted |
| `FN004` | 409 | State conflict (for example already inside, record already closed) |
| `FN005` | 422 | Invalid travel document for this person or date |
| `FN006` | 409 | Protected relationship (for example a document already used in travel) |
| `FN007` | 403 | Officer role not allowed for this operation |

## Active HTTP API contract

All routes are mounted under `/api`. Every route except health and sign-in requires a signed-in staff session.

- `GET /health`, `GET /health/ready`
- `POST /auth/login`, `POST /auth/logout`, `GET /auth/me`
- `GET /dashboard/summary`
- `GET|POST /foreigners`, `GET|PATCH /foreigners/:foreignerId` — write: Registration
- `GET /foreigners/:foreignerId/travel-history`, `GET /foreigners/:foreignerId/checkpoint`
- `POST /foreigners/:foreignerId/citizenship` with `{ "confirm": true }` — Migration
- `POST /border/entry` `{ foreignerId, documentId, enteredBorderLine, entryDateTime? }` — Border
- `POST /border/exit` `{ travelRecordId, exitBorderLine, exitDateTime? }` — Border
- `GET /travel-records`, `GET /travel-records/:travelRecordId` — read-only
- `GET|POST /travel-documents`, `GET|PATCH /travel-documents/:documentId` — write: Registration
- `GET|POST /visas-permits`, `GET|PATCH /visas-permits/:visaPermitId` — write: Migration
- `GET|POST /restrictions`, `GET|PATCH /restrictions/:restrictionDecisionNo` — write: Migration
- `GET|POST /residency`, `GET|PATCH /residency/:foreignerId/:validFrom` — write: Migration
- `GET /permit-types`
- `GET|POST /system-users`, `PATCH /system-users/:staffId`, `PATCH /system-users/:staffId/password` — Admin
- `GET /query-logs?window=none|second|minute|hour` — Admin; repeated identical queries in one window are returned once with `repeatCount` and `repeatLabel` (`×N`)

Role groups: Registration = Official, Border Police, Migration Officer, Admin; Border = Border Police, Migration Officer, Admin; Migration = Migration Officer, Admin; Admin = Admin. They are defined in `Backend/src/config/roles.js` and repeated in the database by the T.8 triggers.

Record deletion is intentionally not exposed by the API, to preserve operational and audit history. The database keeps the delete procedures B.10–B.13 for administrators (see `database/queries/README.md`).

## Database ownership

The SQL files in `database/` are the source of truth. Change the schema there and reinstall with `database/initialization/init_database.sql`; keep the Backend services, this contract and `README.md` in step with any change.
