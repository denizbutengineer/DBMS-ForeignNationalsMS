# Web Application – Code Review Notes

## Scope

This workstream owns the React user interface and Express application layer. The SQL/schema/seed files in `database/` remain under the database workstream and are not changed by this delivery.

## Active source of truth

- React/Vite: `Frontend/src`
- Express: `Backend/src`
- Backend unit tests: `Backend/test`
- Data-access handoff: `docs/WEB-APPLICATION-DATA-ACCESS.md`

The historical nested folders `Frontend/Frontend` and `Frontend/Backend` contain source fragments that have been consolidated into the active trees. After applying and verifying this delivery, they can be backed up and removed with `Tools/Cleanup-LegacyWebAppFolders.ps1`.

## Implemented application areas

| Area | Frontend | Backend | Access |
|---|---|---|---|
| Dashboard | Summary cards, quick links and API/data status | `GET /api/dashboard/summary` | Signed-in staff |
| Foreign Nationals | Search, filters, pagination, create and edit | `/api/foreigners` | Signed-in staff |
| Travel Documents | Search, pagination, create and edit | `/api/travel-documents` | Signed-in staff |
| Travel Records | Search, pagination, create and edit | `/api/travel-records` | Signed-in staff |
| Visas & Permits | Search, pagination, create and edit, permit-type choices | `/api/visas-permits`, `/api/permit-types` | Signed-in staff |
| Restrictions | Search, pagination, create and edit | `/api/restrictions` | Signed-in staff |
| Residency | Search, pagination, create and edit using a composite key | `/api/residency` | Signed-in staff |
| System Users | Search, role filter, add, edit and password reset | `/api/system-users` | Admin |
| SQL Query Logs | Search, Staff ID/date filters and pagination | `GET /api/query-logs` | Admin |

Record deletion is not exposed by the current API. This is intentional in the current UI because these are administrative/historical records and the database workstream may require audit retention.

## Security and validation controls

- Passwords are hashed with Node.js `scrypt`; plain-text passwords are never returned by the API.
- Staff sessions use a signed token in an `HttpOnly`, `SameSite=Lax` cookie.
- System Users and SQL Query Logs require the `Admin` role on the server, not merely in the UI.
- The last administrator cannot be demoted; an administrator cannot change their own role through the management endpoint.
- API payloads are allow-listed and validated; date ranges and immutable record identifiers are checked for operational records.
- SQL statements use bound parameters for user-supplied values. Dynamic identifiers come from fixed application definitions or catalog metadata.
- Query-audit writes are best-effort and do not hold a business request's database connection while waiting for the audit insert.

## Checks performed in this delivery workspace

- Backend JavaScript syntax check: passed.
- Frontend JS/JSX syntax parse: passed for all active source modules.
- Relative Frontend import resolution: passed.
- Backend unit tests: 15 passed, 0 failed (`npm.cmd --prefix Backend test`).
- Frontend production build/lint against the final updated sources: not run in this workspace because dependency installation failed. Run both locally after applying the patch.
- PostgreSQL/API end-to-end tests: pending the database team's confirmed access contract, compatible schema and authorized test data.

## Required pre-review local checks

Run from the repository root in Windows PowerShell 5.1:

```powershell
npm.cmd --prefix Backend test
npm.cmd --prefix Frontend run lint
npm.cmd --prefix Frontend run build
```

Then start the Backend and Frontend in separate terminals:

```powershell
npm.cmd --prefix Backend run dev
npm.cmd --prefix Frontend run dev
```

Verify `GET http://127.0.0.1:3000/api/health` and the Vite application at `http://localhost:5173`. Database-backed screens additionally require the database team's confirmed connection configuration and test data.

## Explicit integration dependency

The Backend currently consumes the PostgreSQL `pg` pool interface from `Backend/src/config/db.js`. The database team's final contract is not yet known. Do not claim full end-to-end readiness until they provide connection configuration or a documented Node.js/HTTP interface and the service layer has been verified against the actual schema. No SQL changes are part of this Web Application delivery.
