# FNMS — Utility SQL scripts

Run with `psql` against an installed FNMS database. Pass parameters with `-v name=value`; scripts that need a parameter print their usage when it is missing.

```powershell
$env:PGCLIENTENCODING = 'UTF8'
psql -U postgres -d fnms -v foreigner_id=1 -f database/queries/foreigner_profile.sql
```

These scripts run without an officer context (`fnms.staff_id`), so the role triggers (T.8) do not restrict them. Use them as a database administrator only.

## Users and passwords

| Script | Parameters | Purpose |
|---|---|---|
| `set_user_password.sql` | `staff_id`, `hash` | Sets a password. Create the hash first in `Backend`: `$env:FNMS_NEW_PASSWORD='NewPassword123'; node scripts/hash-password.js` |
| `set_test_passwords.sql` | — | **Local testing only.** Gives the first user of each role the password `TestPassword123` |
| `disable_user_login.sql` | `staff_id` | Blocks sign-in, keeps the user and history |
| `create_system_user.sql` | `first_name`, `last_name`, `role`, `department` (optional) | Adds a user with sign-in disabled |
| `list_system_users.sql` | `role` (optional) | Users, whether they can sign in, last activity |

Roles: `Admin`, `Border Police`, `Migration Officer`, `Official`. Passwords must be 12–256 characters.

## Operations and reports

| Script | Parameters | Purpose |
|---|---|---|
| `foreigner_profile.sql` | `foreigner_id` | Person, checkpoint flags, documents, permits, restrictions, residency, travel history |
| `expiring_soon.sql` | `days` (default 30) | Valid documents and permits that expire soon |
| `overstay_candidates.sql` | — | People in the country without a valid visa or permit today |
| `border_daily_report.sql` | `day` (default today) | Entries and exits per border line and per officer |
| `officer_activity.sql` | `days` (default 7) | Movements, updates and logged queries per officer |
| `audit_log.sql` | `staff_id` (optional), `limit` (default 50) | Latest queries; repeats in the same minute shown once with a count |
| `expire_statuses.sql` | — | Runs B.9 by hand: marks outdated `Valid` documents and permits `Expired` |
| `database_summary.sql` | — | Exact row counts, sizes and object counts |

Dates follow the session time zone. For Turkish calendar days run `SET timezone = 'Europe/Istanbul';` first, or set it once per database with `ALTER DATABASE fnms SET timezone = 'Europe/Istanbul';`.

## Deleting records

The API does not expose record deletion, to keep operational and audit history. When a record must be removed (for example a data-entry mistake), a database administrator calls the delete procedures directly. They remove the relation rows together with the record and refuse protected cases (for example a document already used in a travel record, `FN006`).

```sql
CALL API_INTERNAL.Delete_Travel_Document(8);
CALL API_INTERNAL.Delete_Visa_Permit(1);
CALL API_INTERNAL.Delete_Restriction(500001);
CALL API_INTERNAL.Delete_Residency(999, DATE '2026-04-17');
```
