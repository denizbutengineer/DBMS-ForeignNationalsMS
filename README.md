# Foreign Nationals Management System (FNMS)

A web-based Foreign Nationals Management System for managing foreign-national records and related travel, visa, permit, restriction, residency, staff, dashboard, and SQL audit information. This repository contains the Web Application work for the project.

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
- **Travel Records** – manage border-entry and border-exit records.
- **Visas & Permits** – manage visa and permit records and permit types.
- **Restrictions** – review and maintain restriction records.
- **Residency** – manage residency periods and address information.
- **System Users** – administer staff accounts and roles.
- **SQL Query Logs** – review SQL statements recorded by the application.

The exact operations and authorization rules are defined by the API routes, controllers, and services in `Backend/src/`.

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
│   ├── scripts/
│   ├── src/
│   │   ├── config/              # PostgreSQL connection pool
│   │   ├── controllers/         # HTTP controllers
│   │   ├── middleware/          # Authentication and error handling
│   │   ├── routes/              # REST API routes
│   │   ├── services/            # Business and database operations
│   │   ├── utils/               # Password, session, validation, audit helpers
│   │   ├── app.js
│   │   └── server.js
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
├── database/                    # Database team's SQL/schema files
├── docs/
│   └── WEB-APPLICATION-DATA-ACCESS.md
├── tests/
│   └── unit/
├── Tools/                       # Windows portable development scripts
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

Edit `Backend/.env`. Use the database connection details supplied by the database team. Example using a PostgreSQL connection URL:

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

If the existing database uses the `public` schema for the foreign-national tables, configure the optional `FNMS_ENTITY_SCHEMA=public` setting where supported by the application. Otherwise use the schema agreed with the database team. Do not edit SQL files as part of Web Application setup.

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

The API may start while PostgreSQL is unavailable. Database-backed operations will not work until the connection and expected existing tables are available.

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
| `FNMS_ENTITY_SCHEMA` | Optional schema selector, if supported by the deployed code |

Do not copy development secrets to a public repository. Configure production secrets directly on the Windows hosting server.

## API overview

All API routes are mounted under `/api`. Health and authentication endpoints have public access as implemented; business endpoints require an authenticated session, and administrative endpoints require the appropriate role.

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/health` | API process health |
| GET | `/health/ready` | Database readiness |
| POST | `/auth/login` | Staff sign-in |
| POST | `/auth/logout` | Clear session |
| GET | `/auth/me` | Current staff member |
| GET, POST | `/system-users` | List/create staff accounts (Admin) |
| PATCH | `/system-users/:staffId` | Update staff details and role (Admin) |
| PATCH | `/system-users/:staffId/password` | Change staff password (Admin) |
| GET, POST | `/foreigners` | List/create foreign-national records |
| GET, PATCH | `/foreigners/:foreignerId` | Read/update a foreign-national record |
| GET, POST | `/travel-documents` | List/create travel documents |
| GET, PATCH | `/travel-documents/:documentId` | Read/update a travel document |
| GET, POST | `/travel-records` | List/create travel records |
| GET, PATCH | `/travel-records/:travelRecordId` | Read/update a travel record |
| GET, POST | `/visas-permits` | List/create visa and permit records |
| GET, PATCH | `/visas-permits/:visaPermitId` | Read/update a visa or permit |
| GET, POST | `/restrictions` | List/create restrictions |
| GET, PATCH | `/restrictions/:restrictionDecisionNo` | Read/update a restriction |
| GET, POST | `/residency` | List/create residency records |
| GET, PATCH | `/residency/:foreignerId/:validFrom` | Read/update a residency record |
| GET | `/permit-types` | List permit types |
| GET | `/dashboard/summary` | Dashboard metrics |
| GET | `/query-logs` | Search/review SQL query logs (Admin) |

Confirm the exact route behavior and parameters in `Backend/src/routes/` before integrating other clients.

## Authentication and authorization

- Staff sign-in uses the staff identifier and password fields implemented by the application.
- Passwords are stored as hashes; password hashes must not be returned to clients.
- Successful sign-in uses a signed session token in an `HttpOnly` cookie.
- The cookie is configured by the backend; production HTTPS settings must be tested on the hosted Windows Server.
- System Users management and SQL Query Logs are administrative functions.
- The initial administrator account must be provisioned securely by an authorized administrator. Never publish default credentials.

## Tests and quality checks

Run the Backend unit tests using Node.js built-in test runner (no test framework dependency is required):

```powershell
npm.cmd --prefix Backend test
```

Run Frontend lint and production build:

```powershell
npm.cmd --prefix Frontend run lint
npm.cmd --prefix Frontend run build
```

The unit tests cover password hashing/session utilities, foreigner input validation, and operational-record validation. They do not replace database integration tests. Full workflow verification requires the actual PostgreSQL database, the database team's confirmed access contract, compatible schema, provisioned test accounts, and test data.

## Database ownership and compatibility

The `database/` directory belongs to the database workstream. The Web Application is intended to consume the existing PostgreSQL schema. Do not modify SQL files, create replacement tables, or rename database objects as part of Frontend/Backend work without explicit agreement from the database team.

The final database-access API protocol has not yet been confirmed by the database workstream. The current backend services use the existing `pg` pool interface; the exact integration handoff and information required from the database team are documented in [`docs/WEB-APPLICATION-DATA-ACCESS.md`](docs/WEB-APPLICATION-DATA-ACCESS.md). Do not assume a separate HTTP database API or invent its endpoints before its contract is provided.

Before end-to-end verification, confirm the deployed database's schemas, tables, columns, keys, relations, and required fields against the backend services. Use authorized test data and protect personal information.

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
12. Test login, all CRUD workflows, session cookies, query logging, and the site from an external network and at least one additional device.

**Current status:** this repository documents the Windows Server deployment target; it does not mean a public server, domain, HTTPS certificate, reverse proxy/static hosting configuration, or remote-access test has already been completed. Do not share a `localhost` URL as the public application address. A developer's personal PC can be used for temporary testing but is not a reliable production host; use an always-on Windows Server hosting service for the final system.

## Git and repository hygiene

Commit application source, documentation, tests, `Tools/`, and both package lock files. Do not commit:

- `Backend/.env` or any secret-bearing environment file;
- `node_modules/`, `dist/`, build output, coverage, logs, or local PostgreSQL data;
- `DBMS_ToolsPackage/` or local tool caches;
- local archives such as `Frontend.zip`;
- passwords, private keys, session secrets, or production data.

The Windows portable-tool setup is documented separately in [`README-SETUP.md`](README-SETUP.md). Keep the `database/` workstream unchanged when submitting Web Application updates unless the database team explicitly requests otherwise.

## Project status

The repository contains the React frontend, Express API modules, PostgreSQL access layer, authentication/session utilities, validation and audit helpers, and unit tests. The latest Web Application consolidation adds the Dashboard, operational record workspaces and SQL Query Logs to the active source trees. Run the frontend build/lint and backend test suite after applying each update; database-backed end-to-end verification and public availability remain dependent on the database team's confirmed access contract and the Windows Server deployment steps above.
