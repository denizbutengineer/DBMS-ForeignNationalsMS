# Web Application – Code Review Notes

## Scope

This repository holds the PostgreSQL database (`database/`), the Express API that integrates with it (`Backend/`) and the React client (`Frontend/`).

## Active source of truth

- PostgreSQL: `database/` (install with `database/initialization/init_database.sql`)
- Database tests: `database/seeds/TestSeedPack`
- Express: `Backend/src`, unit tests in `Backend/test`, database-backed integration tests in `Backend/test/integration`
- React/Vite: `Frontend/src`
- API scenario: `Backend/test/FNMS_API_Tests.http`
- Data-access contract: `docs/WEB-APPLICATION-DATA-ACCESS.md`

The nested folders `Frontend/Frontend`, `Frontend/Backend`, `Frontend/tests` and the root `tests/unit` are legacy copies. They are not built or run; the active trees above are the source of truth.

## Implemented application areas

| Area | Frontend | Backend | Read | Write |
|---|---|---|---|---|
| Dashboard | Summary cards, quick links and API/data status | `GET /api/dashboard/summary` | Signed-in staff | – |
| Foreign Nationals | Search, filters, pagination, create and edit (still sends `isPresent`, see below) | `/api/foreigners` | Signed-in staff | Registration |
| Travel history / checkpoint | – (API) | `/api/foreigners/:id/travel-history`, `/checkpoint` | Signed-in staff | – |
| Citizenship transition | – (API) | `POST /api/foreigners/:id/citizenship` | – | Migration |
| Travel Documents | Search, pagination, create and edit | `/api/travel-documents` | Signed-in staff | Registration |
| Travel Records | Search, pagination; create/edit still call the removed `/api/travel-records` writes | `GET /api/travel-records`, `POST /api/border/entry`, `POST /api/border/exit` | Signed-in staff | Border |
| Visas & Permits | Search, pagination, create and edit, permit-type choices | `/api/visas-permits`, `/api/permit-types` | Signed-in staff | Migration |
| Restrictions | Search, pagination, create and edit | `/api/restrictions` | Signed-in staff | Migration |
| Residency | Search, pagination, create and edit using a composite key | `/api/residency` | Signed-in staff | Migration |
| System Users | Search, role filter, add, edit and password reset | `/api/system-users` | Admin | Admin |
| SQL Query Logs | Search, Staff ID/date filters, pagination | `GET /api/query-logs` | Admin | – |

The API (`requireRole`) and the database triggers (T.8) enforce the Write column. The UI does not hide buttons by role yet.

Record deletion is not exposed by the API. This is intentional: these are administrative and historical records kept for audit. Administrators can use the database procedures B.10–B.13 directly.

## Security and validation controls

- Passwords are hashed with Node.js `scrypt`; plain-text passwords and hashes are never returned by the API.
- Staff sessions use a signed token in an `HttpOnly`, `SameSite=Lax` cookie.
- Write endpoints require the role group in `Backend/src/config/roles.js`; the database repeats the check through the officer context (`fnms.staff_id`) and raises `FN007`.
- The last administrator cannot be demoted.
- API payloads are allow-listed and validated; unknown fields (for example `staffId`, `isPresent`) are rejected with `400`. Date ranges and immutable record identifiers are checked for operational records.
- SQL statements use bound parameters for user-supplied values. Dynamic identifiers come from fixed application definitions or catalog metadata.
- Query-audit writes (B.8) are best-effort and do not hold a business request's database connection. Sign-in queries are buffered and written under the signed-in staff member without delaying the response.

## Checks performed for this delivery

- Fresh database install with `init_database.sql`: summary `19 | 9 | 40 | 7 | 40 | 5000`.
- Database test pack 00–07: all PASS, no failures.
- Backend unit tests: 33 passed, 0 failed.
- Backend integration tests (`npm run test:integration`, real PostgreSQL): 51 passed, 0 failed, also on a second run against the same database. With the T.8 role trigger on `ENTITY.Restrictions` disabled, exactly the matching test failed.
- API scenario `Backend/test/FNMS_API_Tests.http` against the seeded database: every response as expected, no `500`.
- The Frontend was not changed in this delivery.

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

Verify `GET http://127.0.0.1:3000/api/health/ready` and the Vite application at `http://localhost:5173`.

## Open items

- Frontend follow-ups for the web team: see "Frontend follow-ups" in `README.md` (border endpoints, `isPresent`, status options, role-based buttons, query-log repeats).
- Windows Server deployment (see `README.md`).
