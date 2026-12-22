# FNMS — Constraints, Triggers & Cascade Regression Pack

PostgreSQL · run with `psql` or DbGate

## Purpose

Regression tests for the FNMS constraints (`schemas/constraints.sql`), triggers (`triggers_cascades/triggers.sql`), `ON DELETE CASCADE` paths (`triggers_cascades/cascades.sql`) and the citizenship transition procedure `API_INTERNAL.Process_Citizenship_Transition` (B.7).

## Before running

1. Use an isolated **test** database, never production.
2. Install everything with the initialization script:

   ```bash
   psql -d fnms_test -v reset=true -f database/initialization/init_database.sql
   ```

3. Run the files below in order, each file as a whole on a single connection.

## Contents

| File | Mode | Checks |
|---|---|---|
| `00_PRECHECK_READ_ONLY.sql` | Read-only | Trigger installation, Foreigner cascade paths, key NOT NULL metadata |
| `01_CONSTRAINTS_ROLLBACK.sql` | Rollback | Extra Information, document, travel, permit, restriction and residency constraints |
| `02_T0_PERMIT_TRIGGERS_ROLLBACK.sql` | Rollback | Permit category and duration triggers |
| `03_T1_DOCUMENT_TRIGGERS_ROLLBACK.sql` | Rollback | Document ownership and protected relationships |
| `04_T2_BORDER_TRIGGERS_ROLLBACK.sql` | Rollback | Entry, duplicate open entry, exit, protected official entry |
| `05_CASCADE_CITIZENSHIP_ROLLBACK.sql` | Rollback | Direct Foreigner cascade, B.7 confirmation guard and full transition |
| `06_FINAL_INTEGRITY_READ_ONLY.sql` | Read-only | Eight cross-table consistency checks and row counts |
| `07_T4_T10_AND_DELETES_ROLLBACK.sql` | Rollback | Entry restriction (T.4), expiration status (T.5), update tracking (T.6), append-only log (T.7), role authorization (T.8), exit consistency (T.9), date of birth (T.10), delete procedures (B.10–B.13), role list (K.20) |

Expected result on a fresh installation: **38 PASS** in files 01–05, **8 PASS** in file 06 and **32 PASS** in file 07.

## Result interpretation

- `PASS`: the expected SQL behavior was observed.
- `FAIL`: a rule is missing, accepted invalid data, rejected valid data or raised a different error. A negative test passes only with the expected SQLSTATE (`FN001`–`FN006` for FNMS rules) and message.
- Files 01–05 write results to a temporary table; all fixture rows disappear on the final `ROLLBACK`.
- Identity sequences are not rolled back, so ID gaps are expected.
- If a run is interrupted, issue `ROLLBACK;` on the same connection.

## Not yet covered

- Two-connection concurrency tests for row locking.
