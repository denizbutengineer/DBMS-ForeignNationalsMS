# Web Application – Database Access Handoff

## Current application boundary

- `Frontend/src` is the active React application.
- `Backend/src` is the active Express application.
- The nested `Frontend/Frontend/src` and `Frontend/Backend/src` directories are legacy source fragments. Their reusable screens, services, routes and controllers have been consolidated into the active trees; they should not be used as application entry points.
- All browser requests use the same-origin `/api` prefix. During development Vite proxies `/api` to Express. In production Express serves `Frontend/dist` and the API from one origin.

## What is implemented in the Web Application

- Staff sign-in, signed `HttpOnly` session cookie, current-user lookup and sign-out.
- Role-protected System Users management and SQL Query Logs.
- Foreign Nationals list/search/filter/create/update workflows.
- Dashboard summary and backend health display.
- Travel Documents, Travel Records, Visas & Permits, Restrictions and Residency list/create/update workflows.
- Request validation, pagination, API error handling and SQL query audit integration in the current PostgreSQL implementation.

## Database access is not yet a confirmed integration contract

The checked-in Backend currently uses the `pg` package and a shared pool exported by `Backend/src/config/db.js`. Services call the pool's `query()` method; multi-table writes use `connect()` and a transaction client. This is the current implementation, not a decision about the final interface that the database workstream will provide.

Before changing the data-access code, the database workstream must provide one of:

1. PostgreSQL connection details and TLS requirements, with confirmation of schema, table, column, key and relation names; or
2. A Node.js module and its exported functions/interface; or
3. An HTTP API specification: base URL, endpoint paths, methods, request/response examples, authentication, errors, and transaction/consistency behavior.

Do not assume a generic SQL-over-HTTP interface. If the handoff is a domain-oriented Node module or HTTP API, adapt the Backend service layer to those domain operations rather than sending SQL statements to it.

## Active HTTP API contract

All routes are mounted under `/api`:

- `GET /health`, `GET /health/ready`
- `POST /auth/login`, `POST /auth/logout`, `GET /auth/me`
- `GET|POST /foreigners`, `GET|PATCH /foreigners/:foreignerId`
- `GET|POST /system-users`, `PATCH /system-users/:staffId`, `PATCH /system-users/:staffId/password` (Admin)
- `GET|POST /travel-documents`, `GET|PATCH /travel-documents/:documentId`
- `GET|POST /travel-records`, `GET|PATCH /travel-records/:travelRecordId`
- `GET|POST /visas-permits`, `GET|PATCH /visas-permits/:visaPermitId`
- `GET|POST /restrictions`, `GET|PATCH /restrictions/:restrictionDecisionNo`
- `GET|POST /residency`, `GET|PATCH /residency/:foreignerId/:validFrom`
- `GET /permit-types`, `GET /dashboard/summary`
- `GET /query-logs` (Admin)

Business endpoints require an authenticated staff session. System-user management and query-log inspection require the `Admin` role. Record deletion is intentionally not exposed by the current API to preserve operational and audit history.

## Database ownership

The `database/` directory and all SQL/schema/seed files remain owned by the database workstream. This Web Application update does not edit, replace, rename or create SQL files.
