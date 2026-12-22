# DBMS-Project — Windows x64 setup

Order: portable tools → PostgreSQL → FNMS database → npm dependencies → Backend `.env` → run.


## Step 1 — Install portable tools (one-time per machine)

Open **Windows PowerShell** in the repository root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Tools\Setup-Tools.ps1"
```

The bootstrap installs pinned **Windows x64 ZIP** versions of PostgreSQL, Node.js/npm, VS Code and DbGate, from the URL/checksum details in `Tools/tools-manifest.json`. It verifies archive SHA-256 before extraction; it does not install Windows services or permanently change the machine PATH.

Useful variations:

```powershell
# Verify that the executable files exist (does not install anything):
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Tools\Setup-Tools.ps1" -Check

# Download only selected tools:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Tools\Setup-Tools.ps1" -Only PostgreSQL,NodeJS

# Put the portable tools outside the repository:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Tools\Setup-Tools.ps1" -PackageRoot "D:\PortableDBMSTools"
```

On rerun, valid existing tool directories are left in place. An existing `Server.conf` **is never overwritten**. A changed `Server.cmd` is updated from the committed template after its previous version has been backed up beside it. A nonstandard/incomplete tool directory is **not** deleted automatically. VS Code's portable profile is enabled by creating `VSCode/data` next to `Code.exe`.

**Portability note:** DbGate ZIP is installation-free; its own settings may still be stored in the user's profile unless configured otherwise.

## Step 2 — Initialize and start PostgreSQL

Only run `init` if you have *not already initialized this configured data directory*:

```powershell
.\DBMS_ToolsPackage\Server-Side\Server.cmd help
.\DBMS_ToolsPackage\Server-Side\Server.cmd init
.\DBMS_ToolsPackage\Server-Side\Server.cmd start
.\DBMS_ToolsPackage\Server-Side\Server.cmd status
```

On first initialization, choose the password for the `postgres` database superuser. This password stays local. To shut down safely:

```powershell
.\DBMS_ToolsPackage\Server-Side\Server.cmd stop
```

Edit `DBMS_ToolsPackage\Server-Side\Server.conf` for permanent settings:

```ini
HOST=127.0.0.1
PORT=5432
DATA_DIR=Data\PostgreSQL
LOG_FILE=Logs\postgresql.log
TIMEOUT=30
```

Or temporarily override the port:

```powershell
.\DBMS_ToolsPackage\Server-Side\Server.cmd start --port 5433
.\DBMS_ToolsPackage\Server-Side\Server.cmd status --port 5433
```

**Important:** `status` checks the cluster process and whether the configured host/port is accepting TCP connections. `pg_isready` cannot independently prove that a responding endpoint belongs to the same cluster. A running server does not automatically switch ports when you edit the config; **stop it first, then start with the new settings**. An occupied port can prevent startup. See `Server.cmd help` and `Server-Side/Logs/postgresql.log` for troubleshooting.

The `DATA_DIR` path defaults to `Data\PostgreSQL` (relative to `Server-Side`). If you previously used `Data\postgres` or another directory, set `DATA_DIR` to the **existing directory before running init**; do not initialize a second cluster by accident. `init` does not migrate any data.

Connect with DbGate using the configured host and port, user `postgres`, and the password chosen at initialization.

## Step 3 — Install the FNMS database (one-time)

Run from the repository root. `psql` on Windows defaults to the WIN1252 client encoding; the seed contains non-Latin names, so set UTF-8 first:

```powershell
$env:PGCLIENTENCODING = 'UTF8'
$psql = ".\DBMS_ToolsPackage\Server-Side\PostgreSQL\bin\psql.exe"

& $psql -U postgres -c "CREATE DATABASE fnms ENCODING 'UTF8' TEMPLATE template0;"
& $psql -U postgres -d fnms -f database\initialization\init_database.sql
```

The last lines print an installation summary. Expected: `19 | 9 | 40 | 7 | 40 | 5000` (tables, views, routines, indexes, triggers, foreigners).

Options:

```powershell
# Reinstall over an existing FNMS database (drops all FNMS schemas first):
& $psql -U postgres -d fnms -v reset=true -f database\initialization\init_database.sql

# Install without the 5000-person seed:
& $psql -U postgres -d fnms -v seed=false -f database\initialization\init_database.sql
```

Sign-in needs a password hash on a staff account. On a **local test database only**, give the first user of each role the password `TestPassword123`:

```powershell
& $psql -U postgres -d fnms -f database\queries\set_test_passwords.sql
```

For real accounts, create a hash and set it per user (see `database/queries/README.md`):

```powershell
$env:FNMS_NEW_PASSWORD = 'AStrongPassword123'
& .\DBMS_ToolsPackage\Server-Side\NodeJS\node.exe Backend\scripts\hash-password.js
& $psql -U postgres -d fnms -v staff_id=12 -v hash='scrypt$v1$...' -f database\queries\set_user_password.sql
```

Optional checks: after Step 5, `FNMS_INTEGRATION=1` with `npm.cmd --prefix Backend run test:integration` runs the database-backed API tests (test database only; see `README.md`). Also run the files in `database\seeds\TestSeedPack\` in order (00–07); each one reports `PASS` lines and rolls back its changes.

Daily status expiry (B.9) runs once during installation. Without pg_cron, run `database\queries\expire_statuses.sql` when needed.

## Step 4 — Install project dependencies

Once the developers have created `Backend/` and/or `Frontend/` and committed **both** `package.json` and `package-lock.json`, other developers run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Tools\Setup-Project.ps1"
```

This script uses **only the package's portable Node.js/npm** and runs `npm ci` inside each project found. It does not install React/Express globally, alter `package-lock.json`, or create a new React/Vite/Express project from scratch. It uses a local npm cache in `DBMS_ToolsPackage/Cache/npm`.

```powershell
# Check manifests and portable Node.js without changing anything:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Tools\Setup-Project.ps1" -Check

# Only restore frontend dependencies:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Tools\Setup-Project.ps1" -Only Frontend

# If tool package is located elsewhere:
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Tools\Setup-Project.ps1" -PackageRoot "D:\PortableDBMSTools"
```

An existing project without a `package-lock.json` triggers an error rather than silently generating a lockfile. `npm ci` can run dependency lifecycle scripts; review dependencies from your own repository before running it.

## Step 5 — Configure and run

```powershell
Copy-Item .\Backend\.env.example .\Backend\.env
```

In `Backend\.env`, leave `DATABASE_URL` empty and fill `DB_HOST=127.0.0.1`, `DB_PORT=5432`, `DB_NAME=fnms`, `DB_USER=postgres`, `DB_PASSWORD=<your postgres password>`. Generate `SESSION_SECRET` with `node -e "console.log(require('node:crypto').randomBytes(48).toString('base64'))"`. Never commit `.env`.

Start the Backend and the Frontend in two terminals as described in `README.md` (Getting started, steps 3–4), then open `http://localhost:5173`. Use a separate browser profile or a private window to sign in as a second user at the same time.

## Git tracking / safety

- Commit `Tools/`, `README-SETUP.md`, `.gitignore`, `.gitattributes`, application source and **both** package lockfiles.
- `.gitattributes` keeps `*.cmd` and `*.ps1` in CRLF on checkout; `cmd.exe` can misread labels in a `Server.cmd` with LF line endings.
- Do **not** commit `DBMS_ToolsPackage/`, database `Data/`, logs, npm caches, `node_modules/`, `.env` files, or local passwords.
- PostgreSQL data is local to each developer. Share database changes through the SQL files in `database/`, not a live cluster directory.
- `-ExecutionPolicy Bypass` applies only to the explicitly launched PowerShell process; inspect scripts before running them.
- Do not run `init` over existing data; do not copy/move the PostgreSQL data directory while the server is running.

### Verification status

The database install, test pack, Backend tests and Frontend build were run on Linux (PostgreSQL 16, Node.js 22), including the install with a WIN1252 client encoding. The PowerShell and `cmd` scripts were checked statically only. **Windows x64 downloads, `Server.cmd` and `npm ci` with the portable Node.js still need a run on a Windows machine.** The pinned tools are not silently upgraded when their upstream releases change.
