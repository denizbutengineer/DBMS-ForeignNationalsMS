# Foreign Nationals Management System (FNMS)

A web-based Foreign Nationals Management System for managing foreign-national records and related travel, visa, permit, restriction, residency, staff, dashboard, and SQL audit information. This repository contains the PostgreSQL database (schemas, constraints, views, functions, procedures, triggers, seed data and tests), the Express API that integrates with it, and the React web client.

## Technology stack

The project is intentionally limited to **Windows + PERN**:

| Layer | Technology |
|---|---|
| Operating system / development environment | Windows 10/11; Windows Server for hosted deployment |
| Frontend | React, JavaScript, Vite |
| Backend | Node.js, Express.js |
| Database | PostgreSQL |
| Database access | `pg` (node-postgres) |
| Frontend lint | Oxlint |
| Unit tests | Node.js built-in test runner (`node:test`) |

No Linux server, Nginx, Python, PHP, or additional application framework is part of the intended stack.

## Application modules

- **Dashboard** – summary metrics and recent system activity.
- **Foreign Nationals** – search, list, view, create, and update foreign-national records.
- **Travel Documents** – manage travel-document records.
- **Travel Records** – review border movements; border staff register entries and exits through the border endpoints.
- **Visas & Permits** – manage visa and permit records and permit types.
- **Restrictions** – review and maintain restriction records.
- **Residency** – manage residency periods and address information.
- **System Users** – administer staff accounts and roles.
- **SQL Query Logs** – review SQL statements recorded by the application.

Authorization follows the role matrix below. It is enforced twice: by the API (`Backend/src/config/roles.js`) and by database triggers (T.8, error `FN007`).

## Architecture

### Local development on Windows

```text
Windows PC
  Web browser
      |
      v
  React + Vite (http://localhost:5173)
      |  /api requests (Vite development proxy)
      v
  Node.js + Express (http://127.0.0.1:3000)
      |
      v
  PostgreSQL
```

The browser communicates with Express over HTTP. PostgreSQL credentials remain on the backend; the browser must never connect directly to PostgreSQL.

### Intended remote-access deployment

The finished application must be hosted on an always-on, internet-reachable **Windows Server** (for example, a Windows VPS). Users will open one public HTTPS URL from computers, tablets, or phones; they will not need to install the project or connect to the developers' PCs.

```text
Any device / browser
        |
        | https://your-domain.example
        v
Windows Server (public hosting)
  HTTPS endpoint / reverse proxy
        |
        +---- React production build (Frontend/dist)
        |
        +---- /api/* -> Node.js + Express
                              |
                              v
                         PostgreSQL
                    (private network/access)
```

**Remote access is a deployment requirement, not something provided by `npm run dev`.** The Vite development server and a developer's `localhost` address are not public hosting. The production host needs a public IP or hosting provider, DNS/domain configuration, HTTPS certificate, Windows Firewall rules, a continuously running Node.js process, and a secured PostgreSQL connection.

The Backend defaults to `HOST=127.0.0.1`, which is appropriate for local-only development. In production, after building `Frontend/dist`, Express serves the React static build from the same origin as `/api`. Put a Windows reverse proxy (for example IIS with URL Rewrite/ARR) in front of Node.js to terminate HTTPS and forward traffic to the local Express listener. Do not expose the PostgreSQL port or the raw development server to the public internet. Keep database access restricted to the application server or private network.

A Windows Server deployment plan must be tested on the actual hosting environment before the application is described as publicly available. The current repository does not, by itself, provision a domain, public IP, TLS certificate, Windows Server, or hosted PostgreSQL instance.

## Repository structure

```text
DBMS-ForeignNationalsMS/
├── Backend/
│   ├── scripts/                 # hash-password.js (scrypt hash for a new password)
│   ├── src/
│   │   ├── config/              # PostgreSQL pool, DATE parser, role groups (roles.js)
│   │   ├── controllers/         # HTTP controllers
│   │   ├── middleware/          # Authentication, role checks, error handling
│   │   ├── routes/              # REST API routes
│   │   ├── services/            # Database operations (views, procedures, staff context)
│   │   ├── utils/               # Password, session, validation, audit, DB error mapping
│   │   ├── app.js
│   │   └── server.js
│   ├── test/                    # Unit tests, integration/ (DB-backed), FNMS_API_Tests.http
│   ├── .env.example
│   ├── package.json
│   └── package-lock.json
├── Frontend/
│   ├── public/
│   ├── src/
│   │   ├── components/
│   │   ├── hooks/
│   │   ├── pages/
│   │   ├── services/
│   │   ├── utils/
│   │   ├── App.jsx
│   │   └── main.jsx
│   ├── package.json
│   ├── package-lock.json
│   └── vite.config.js
├── database/
│   ├── initialization/          # init_database.sql – one-step install (schemas → seed → triggers)
│   ├── schemas/                 # ENTITY, RELATION, APP_INTERNAL, API_INTERNAL, constraints, indexes
│   ├── views/                   # C.0–C.9
│   ├── functions/               # A.1–A.8
│   ├── procedures/              # B.4–B.13
│   ├── triggers_cascades/       # T.0–T.10, D.0–D.5
│   ├── seeds/                   # 5000-foreigner seed and TestSeedPack (00–07)
│   ├── queries/                 # Admin/report scripts (passwords, users, reports, audit)
│   └── backups/                 # Plain SQL backup of a seeded database
├── docs/                        # Data-access contract and code review notes
├── tests/                       # Placeholders (unit/ holds legacy copies, not run)
├── Tools/                       # Windows portable tools (PostgreSQL, Node.js, VS Code, DbGate)
├── README.md
└── README-SETUP.md
```

## Getting started – Windows development

Follow [`README-SETUP.md`](README-SETUP.md) for the repository's portable Windows tools. Open the repository root in PowerShell or VS Code.

### 1. Configure the Backend environment

Create the local environment file:

```powershell
Copy-Item .\Backend\.env.example .\Backend\.env
```

Edit `Backend/.env`. Install the database first (see [`README-SETUP.md`](README-SETUP.md), step 3). Example using a PostgreSQL connection URL:

```env
PORT=3000
HOST=127.0.0.1
NODE_ENV=development

DATABASE_URL=postgresql://USER:PASSWORD@HOST/DATABASE
DB_SSL=false
DB_POOL_MAX=10

SESSION_SECRET=REPLACE_WITH_A_RANDOM_SECRET_AT_LEAST_32_BYTES
SESSION_COOKIE_NAME=fnms_session
SESSION_TTL_SECONDS=28800
```

For a local PostgreSQL instance, configure the individual `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, and `DB_PASSWORD` settings supported by `.env.example` instead of `DATABASE_URL`. Use the TLS settings required by the actual database host.

Generate a session secret with Node.js:

```powershell
node -e "console.log(require('node:crypto').randomBytes(48).toString('base64'))"
```

Keep `Backend/.env` private. Never commit `.env`, database passwords, connection strings, or session secrets. Only `.env.example` belongs in Git.

Leave `FNMS_ENTITY_SCHEMA` empty. The database installs its tables in the `entity` schema and the API finds them automatically; set `entity` or `public` only to force one schema.

### 2. Install dependencies

When using the portable Node.js package shipped for Windows, call `npm.cmd` to avoid PowerShell execution-policy errors from `npm.ps1`:

```powershell
$nodePath = Join-Path (Get-Location) "DBMS_ToolsPackage\Server-Side\NodeJS"
$npmCmd = Join-Path $nodePath "npm.cmd"

& $npmCmd --prefix Backend ci
& $npmCmd --prefix Frontend ci
```

If Node.js/npm are already available on `PATH`, use `npm.cmd --prefix Backend ci` and `npm.cmd --prefix Frontend ci`.

### 3. Start the Backend

In the first PowerShell terminal, from the repository root:

```powershell
$nodePath = Join-Path (Get-Location) "DBMS_ToolsPackage\Server-Side\NodeJS"
$npmCmd = Join-Path $nodePath "npm.cmd"
& $npmCmd --prefix Backend run dev
```

The local API default is `http://127.0.0.1:3000`.

### 4. Start the Frontend

Open a second PowerShell terminal, from the repository root:

```powershell
$nodePath = Join-Path (Get-Location) "DBMS_ToolsPackage\Server-Side\NodeJS"
$npmCmd = Join-Path $nodePath "npm.cmd"
& $npmCmd --prefix Frontend run dev
```

Vite is available at `http://localhost:5173`. During development, `/api` requests are proxied to Express.

### 5. Local health checks

- `GET http://localhost:3000/api/health` – confirms that the Express process is running.
- `GET http://localhost:3000/api/health/ready` – checks database readiness.
- `GET http://localhost:5173/api/health` – checks the Vite proxy to the backend.

The API may start while PostgreSQL is unavailable. Database-backed operations will not work until the connection is available and `init_database.sql` has been run.

## Environment variables

Use `Backend/.env.example` as the authoritative list for the current code. Common settings include:

| Variable | Purpose |
|---|---|
| `PORT` | Express port; defaults to `3000` |
| `HOST` | Interface to bind; defaults to `127.0.0.1` |
| `NODE_ENV` | Runtime mode; use `production` on the hosted server |
| `DATABASE_URL` | PostgreSQL connection URL, if used |
| `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD` | Individual PostgreSQL connection settings |
| `DB_SSL` | Enable PostgreSQL TLS when required |
| `DB_POOL_MAX` | Maximum PostgreSQL pool size |
| `SESSION_SECRET` | Session signing secret; use a randomly generated value |
| `SESSION_COOKIE_NAME` | Session cookie name |
| `SESSION_TTL_SECONDS` | Session lifetime in seconds |
| `FNMS_ENTITY_SCHEMA` | Optional: `entity` or `public`; empty = detect automatically |

Do not copy development secrets to a public repository. Configure production secrets directly on the Windows hosting server.

## API overview

All API routes are mounted under `/api`. Health and authentication endpoints are public; every other endpoint requires a signed-in staff session. The **Write roles** column uses the groups in the role matrix below.

| Method | Endpoint | Purpose | Write roles |
|---|---|---|---|
| GET | `/health`, `/health/ready` | API process health / database readiness | – |
| POST | `/auth/login`, `/auth/logout` | Staff sign-in / clear session | – |
| GET | `/auth/me` | Current staff member | – |
| GET | `/dashboard/summary` | Dashboard metrics (view C.9) | – |
| GET, POST | `/foreigners` | List / register foreign nationals (with extra information) | Registration |
| GET, PATCH | `/foreigners/:foreignerId` | Read / update a foreign national | Registration |
| GET | `/foreigners/:foreignerId/travel-history` | Travel history with documents and officers (view C.2) | – |
| GET | `/foreigners/:foreignerId/checkpoint` | Border checkpoint summary: can enter / can exit (view C.8) | – |
| POST | `/foreigners/:foreignerId/citizenship` | Citizenship transition, body `{ "confirm": true }` (B.7, irreversible) | Migration |
| POST | `/border/entry` | Register a border entry (B.5) | Border |
| POST | `/border/exit` | Register a border exit (B.6) | Border |
| GET | `/travel-records`, `/travel-records/:travelRecordId` | Read-only list / detail of travel records | – |
| GET, POST | `/travel-documents` | List / create travel documents | Registration |
| GET, PATCH | `/travel-documents/:documentId` | Read / update a travel document | Registration |
| GET, POST | `/visas-permits` | List / create visas and permits | Migration |
| GET, PATCH | `/visas-permits/:visaPermitId` | Read / update a visa or permit | Migration |
| GET, POST | `/restrictions` | List / create restrictions | Migration |
| GET, PATCH | `/restrictions/:restrictionDecisionNo` | Read / update a restriction | Migration |
| GET, POST | `/residency` | List / create residency records | Migration |
| GET, PATCH | `/residency/:foreignerId/:validFrom` | Read / update a residency record | Migration |
| GET | `/permit-types` | List permit types | – |
| GET, POST | `/system-users` | List / create staff accounts | Admin (read too) |
| PATCH | `/system-users/:staffId`, `/system-users/:staffId/password` | Update staff / change password | Admin |
| GET | `/query-logs` | SQL query log; `window=none\|second\|minute\|hour` groups repeats (`repeatLabel` "×N") | Admin (read) |

Notes:

- `POST`/`PATCH /travel-records` no longer exist. Border movements are written only through `/border/entry` and `/border/exit`, so the database rules (restriction ban T.4, open-cycle checks T.2, deferred exit checks T.9) always run.
- `isPresent` is derived from travel records and is read-only; sending it returns `400`.
- `DATE` columns are returned as `YYYY-MM-DD` text; date-times are ISO 8601 (UTC).
- Record deletion is intentionally not exposed by the API, to keep operational and audit history. Administrators can still use the database procedures B.10–B.13 directly (see `database/queries/README.md`).
- Database rule errors are mapped to HTTP statuses: `FN001`→404, `FN002`→400, `FN003`→403, `FN004`→409, `FN005`→422, `FN006`→409, `FN007`→403.

## Authentication and authorization

- Staff sign in with their Staff ID and password. Passwords are stored as scrypt hashes (`scrypt$v1$...`) and are never returned to clients.
- A successful sign-in sets a signed session token in an `HttpOnly` cookie. One browser profile holds one session: signing in as another user in a second tab replaces the first session.
- Every write runs in a transaction that sets `fnms.staff_id`; database triggers use it to record the responsible officer (T.6) and to check the role (T.8).
- Every SQL statement run by the API is written to `APP_INTERNAL.System_Query_Logs` through procedure B.8 (best-effort; it never blocks the request). Sign-in queries are logged under the staff member who signed in; failed sign-ins are not logged.
- The initial administrator account must be provisioned securely. Never publish default credentials.

### Role matrix

| Group | Roles | Can write |
|---|---|---|
| Registration | Official, Border Police, Migration Officer, Admin | Foreign nationals, extra information, travel documents |
| Border | Border Police, Migration Officer, Admin | Border entry and exit |
| Migration | Migration Officer, Admin | Visas and permits, residency, restrictions, citizenship transition |
| Admin | Admin | System users, SQL query logs |

All signed-in roles can read records, the dashboard, travel history and checkpoint summaries.

## Tests and quality checks

Backend unit tests (Node.js built-in test runner):

```powershell
npm.cmd --prefix Backend test
```

Frontend lint and production build:

```powershell
npm.cmd --prefix Frontend run lint
npm.cmd --prefix Frontend run build
```

Backend integration tests (51 tests, real PostgreSQL). They write data, so they run only when `FNMS_INTEGRATION=1` is set, against the database in `Backend/.env`. Use a local test database, never a shared one:

```powershell
$env:FNMS_INTEGRATION = '1'
npm.cmd --prefix Backend run test:integration
Remove-Item Env:FNMS_INTEGRATION
```

The suite signs in as four test officers (`IT_official`, `IT_border`, `IT_migration`, `IT_admin`, last name `Integration`), created on the first run and given a new random password each run; sign-in is disabled again at the end. It covers sessions, the role matrix in the API and in the T.8 triggers, border entry/exit through B.5/B.6 with officer tracking, FN001–FN007 error mapping, registration with T.6 update tracking, permit issue, citizenship transition with cascades, the append-only query log and its grouping. Border movements and test-user query logs stay in the database; everything else is rolled back or removed by the citizenship test.

Database tests: `database/seeds/TestSeedPack/` holds read-only checks (00, 06) and rollback tests (01–05, 07) for constraints, triggers, cascades, the citizenship transition and the delete procedures. They leave no data behind; see its README for the expected PASS counts.

API scenario: `Backend/test/FNMS_API_Tests.http` walks through every role (Official, Border Police, Migration Officer, Admin) against a seeded database. Open it with the VS Code REST Client extension after running `database/queries/set_test_passwords.sql` on a local test database.

## Database

The `database/` folder is the source of truth for the schema. `database/initialization/init_database.sql` installs everything in order (schemas and tables, constraints, views, functions and procedures, seed, indexes, triggers and cascades, status expiry) and prints a summary. Setup steps are in [`README-SETUP.md`](README-SETUP.md).

The API talks to PostgreSQL directly through the `pg` pool; there is no separate database HTTP service. Reads use the views (C.0–C.9) where possible and writes use procedures (border entry/exit B.5/B.6, citizenship B.7, query audit B.8) or table writes that the triggers check. The full access contract is in [`docs/WEB-APPLICATION-DATA-ACCESS.md`](docs/WEB-APPLICATION-DATA-ACCESS.md).

`database/queries/` contains small admin and report scripts: set a password hash, create or disable a user, list users, foreigner profile, expiring documents and permits, overstay candidates, daily border report, officer activity, status expiry, audit log and a database summary.

## Windows Server deployment – public access from any device

The intended final deployment is a Windows Server host reachable over the internet. This is separate from local development and must be completed before sharing a public URL.

1. Obtain an always-on Windows Server VPS or other authorized Windows Server hosting environment with a public IP address.
2. Register/configure a domain and point its DNS record to the server's public IP.
3. Install a supported Node.js LTS runtime on the Windows Server.
4. Deploy the repository's application source to the server and install production dependencies with `npm ci --omit=dev` in `Backend`.
5. Build the React frontend with `npm ci` and `npm run build` in `Frontend`.
6. Configure production `Backend/.env` on the server with a strong unique `SESSION_SECRET` and the private PostgreSQL connection details.
7. Set `NODE_ENV=production`; Express serves the built React files from `Frontend/dist` and handles `/api/*` on the same origin. Configure IIS with URL Rewrite/ARR (or an approved Windows reverse proxy) to terminate HTTPS and forward requests to the local Express listener. Vite's development server is not used in production.
8. Run the Node.js backend continuously under a Windows service/process supervisor and configure automatic restart after server reboot.
9. Install and renew a valid TLS certificate for the domain. Redirect HTTP to HTTPS.
10. Configure Windows Firewall to allow only the required public web traffic. Keep PostgreSQL and the internal Express port inaccessible from the public internet.
11. Restrict PostgreSQL network access to the application host/private network, use strong credentials and TLS where required, and configure backups and restore testing.
12. Test login, every role's workflows, border entry/exit, session cookies, query logging, and the site from an external network and at least one additional device.

**Current status:** this repository documents the Windows Server deployment target; it does not mean a public server, domain, HTTPS certificate, reverse proxy/static hosting configuration, or remote-access test has already been completed. Do not share a `localhost` URL as the public application address. A developer's personal PC can be used for temporary testing but is not a reliable production host; use an always-on Windows Server hosting service for the final system.

## Git and repository hygiene

Commit application source, documentation, tests, `Tools/`, and both package lock files. Do not commit:

- `Backend/.env` or any secret-bearing environment file;
- `node_modules/`, `dist/`, build output, coverage, logs, or local PostgreSQL data;
- `DBMS_ToolsPackage/` or local tool caches;
- local archives such as `Frontend.zip`;
- passwords, private keys, session secrets, or production data.

The Windows portable-tool setup is documented separately in [`README-SETUP.md`](README-SETUP.md). `.gitattributes` makes Windows scripts (`*.cmd`, `*.ps1`) always check out with CRLF.

## Frontend follow-ups (web team)

The API changed under the current React client. Until the web team updates it:

- **Travel Records:** the page still sends `POST`/`PATCH /travel-records`, which now return `404`. Entries and exits must call `POST /border/entry` and `POST /border/exit` (body fields above); travel records are read-only.
- **Foreign Nationals:** the form sends `isPresent`; the API rejects it with `400`. Drop the field from the request (show it read-only).
- **Status options:** the Travel Documents form offers `Revoked` and the Visas & Permits form offers `Active`; the database allows `Valid, Expired, Cancelled, Lost` for documents and `Valid, Pending, Suspended, Revoked, Cancelled, Expired` for permits.
- **Roles:** create/edit buttons are shown to every role; the API answers `403` for roles outside the matrix. `Backend/src/config/roles.js` has the groups to mirror.
- **Query logs:** the API groups repeats by `window` (default `minute`) and returns `repeatCount` / `repeatLabel`; the page does not show them yet.
- **Legacy folders:** `Frontend/Frontend`, `Frontend/Backend`, `Frontend/tests` and the root `tests/unit` are old copies that are not built or run.

## Project status

Database: schema, constraints, views, functions, procedures, triggers, cascades, indexes, seed data and the test pack are complete. Backend: all modules are integrated with the database (staff context, role checks, procedures, query audit, error mapping) and covered by unit tests. Database-backed integration tests run with `npm run test:integration`. Remaining: the Frontend follow-ups above and the Windows Server deployment.
