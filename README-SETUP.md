# DBMS-Project — Windows x64 setup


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

Connect with DbGate using the configured host and port, database `postgres`, user `postgres`, and the password chosen at initialization. Create roles, databases and tables through SQL in DbGate.

## Step 3 — Install **existing project** dependencies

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

If `Backend/` or `Frontend/` does not yet exist, the default setup skips it; if **neither exists**, it tells you to create the project first. An existing project without a `package-lock.json` triggers an error rather than silently generating a lockfile. The initial developer should run `npm install` in that project once and commit the resulting lockfile. `npm ci` can run dependency lifecycle scripts; review dependencies from your own repository before running it.

## Git tracking / safety

- Commit `Tools/`, `README-SETUP.md`, `.gitignore`, application source and **both** package lockfiles.
- Do **not** commit `DBMS_ToolsPackage/`, database `Data/`, logs, npm caches, `node_modules/`, `.env` files, or local passwords.
- PostgreSQL data is local to each developer. Share database structure via version-controlled SQL schema/migration files, not a live database cluster directory.
- `-ExecutionPolicy Bypass` applies only to the explicitly launched PowerShell process; inspect scripts before running them.
- Do not run `init` over existing data; do not copy/move the PostgreSQL data directory while the server is running.

### Verification status

These files were inspected and packaged on Linux with structural/static checks. **Windows x64 startup, downloads, networking, DB connections and `npm ci` execution still require testing on a Windows machine**. The pinned tools are not silently upgraded when their upstream releases change.
