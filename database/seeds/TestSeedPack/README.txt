FNMS 5000-FOREIGNER DATABASE SEED PACKAGE
===========================================
As-of seed date: 2026-12-20 (YYYY-MM-DD)
Encoding: UTF-8. All names and records are synthetic.
Format: PostgreSQL SQL scripts; no extensions, CSV import or psql meta-commands required.

IMPORTANT:
- Files target the 20-table FNMS schema (includes ENTITY.Offices and ENTITY.Appointments.Office_ID).
- The included 00 reset file will permanently TRUNCATE YOUR CURRENT DATA.
  It is designed for a disposable DEMO database only. Back up first.
- Do NOT run on production or on a database with records that must be preserved.
- The 00 file also upgrades an older 18-table schema by introducing Offices
  and a mandatory Appointments.Office_ID FK (if missing).
- Current app staff passwords in this package are explicitly DISABLED placeholders.
  Seeded staff identities are NOT usable as real login credentials.
- Office addresses, identity records and SQL logs are fictional demo data.

DBGate RUN ORDER
================
00_RESET_DEMO_DATA_DESTRUCTIVE.sql      (after backup; once)
01_people_and_reference.sql
02_documents_permits_residencies.sql
03_travel_and_restrictions.sql
04_appointments_audit_sequences.sql
05_VERIFY_READ_ONLY.sql
06_VIEW_TESTS_READ_ONLY.sql             (after creating all 10 API_INTERNAL Views)

Every part 01..04 uses its own BEGIN/COMMIT. Run the scripts in order.
If interrupted, rerun the reset before re-running data scripts to avoid duplicate keys.
Parts explicitly use identity values so FK mapping is reproducible;
part 04 syncs identity sequences so later API procedures can INSERT default IDs.

DATA DESIGN
===========
- Exactly 5000 people, with varied nationality-consistent Unicode Faker names.
- Travel cycles include official Records_Entry and Records_Exit links.
- Each travel document used by a travel record belongs to the same foreigner.
- Open journeys have Entry but no Exit; CLOSED journeys have both.
- At most one open journey per foreigner.
- Documents include valid, expired, cancelled, lost and suspended states.
- Visas/permits do not exceed their Permit_Types.Max_Allowed_Days.
- Restrictions include expired, active, and indefinite (NULL expiry) cases.
- Residency history includes multiple records for some people.
- Appointments include past/future and assigned/unassigned staff.
- Audit logs contain harmless statement templates, NOT real sensitive SQL parameters.
- Names, addresses, dates, etc. are synthetic, for software testing only.

ROWS
====
  Foreigners                       5,000
  Staff                               60
  Offices                             12
  Permit_Types                         8
  Travel_Documents                 5,319
  Has_Travel_Document              5,319
  Visas_And_Permits                4,878
  Has_Visa_Or_Permit               4,878
  Categorized                      4,878
  Residencies                      3,394
  Travel_Records                   9,070
  Has_Travel_Record                9,070
  Used_In_Travel                   9,070
  Records_Entry                    9,070
  Records_Exit                     8,590
  Restrictions                     1,209
  Subjected_To                     1,209
  Appointments                     4,481
  Updates                          5,385
  System_Query_Logs                1,393
  Currently_Present                  480

NOTE ON OLD SCHEMA
==================
If your actual schema differs from the project 20-table model, e.g. custom
additional CHECK constraints, the data scripts may require small adaptations.
The 00 file handles only the known missing Offices/Office_ID migration, not
arbitrary future schema changes. No real live PostgreSQL instance was executed
by the generator; 05 performs seed integrity validation after importing; 06 tests the real SQL Views (10 row-count tests + 10 semantic checks) and should be run after their CREATE VIEW statements.

For application-derived views, run your previously prepared API_INTERNAL view
definitions separately. Never infer that seed success proves view/routine success.

OPTIONAL REGENERATION
=====================
The ZIP also contains fnms_seed_generator_5000.py.
Run 'pip install faker' and then 'python fnms_seed_generator_5000.py'
to regenerate this deterministic test fixture.
This Python step is NOT required to import the SQL using DbGate.


FINAL TEST ADDENDUM (PARTS 07 and 08)
FNMS 5000 SEED PACK — FINAL EXTENSION / A.1–A.6 & B.1–B.8 TESTS
================================================================

PREREQUISITES
-------------
- PostgreSQL database with the current 20-table FNMS schema.
- All seed parts 01–04 have been imported and verified by part 05.
- The ten API_INTERNAL views are installed and passed part 06.
- Function definitions A.1–A.6 must exist for part 07.
- Procedure definitions B.1–B.8 must exist for part 08.

ADDED FILES
-----------
07_FUNCTION_TESTS_READ_ONLY.sql
   Pure SELECT queries. Tests all 6 functions with boundary, NULL, and
   5,000-person database consistency checks. Reports PASS/FAIL.

07A_FIX_A2_NULL_SEMANTICS.sql
   Optional corrective CREATE OR REPLACE FUNCTION for A.2.
   PostgreSQL GREATEST(NULL,0) returns 0; the project's earlier A.2
   function promised NULL on NULL input. If A2.04 fails, execute this
   file (or use the reviewed functions file below) and repeat 07.

08_PROCEDURE_TESTS_ROLLBACK.sql
   Tests all 8 procedures (positive operations + rejection cases).
   Uses an explicit BEGIN ... ROLLBACK transaction and immediate
   caught-exception subtransaction rollback for successful operations.
   Reports PASS, FAIL, SKIP plus summary at the end, BEFORE ROLLBACK.
   NOT read-only while executing! Running it on an isolated database
   is mandatory. NEVER change final ROLLBACK to COMMIT.
   The B.7 citizenship test intentionally calls the deleting procedure,
   then undoes the deletion. Sequence/identity counters can still move
   forward, creating harmless ID gaps even if rows are rolled back.
   ALL results PASS without any SKIP is the target for the 5k seed.
   If the SQL client halts early, issue ROLLBACK on THE SAME connection.

ROUTINES/FNMS_FUNCTIONS_A1_A6_OPTIONAL_INSTALL.sql
   Optional full function definitions A.1-A.6, including fixed A.2.
   Use only if missing or if replacing earlier versions intentionally.

ROUTINES/FNMS_Stored_Procedures_B1_B8.sql
   Earlier prepared procedure source for reference / installation.
   B.8 lives in APP_INTERNAL, B.1-B.7 in API_INTERNAL.

SUGGESTED RUN ORDER IN DBGATE
----------------------------
After 00 (optional destructive reset) + 01–04 + 05 + 06:
1. If needed, install ROUTINES/FNMS_FUNCTIONS_A1_A6_OPTIONAL_INSTALL.sql
2. Run 07_FUNCTION_TESTS_READ_ONLY.sql.
3. If A2.04 FAIL, run 07A_FIX_A2_NULL_SEMANTICS.sql then repeat 07.
4. If needed, install ROUTINES/FNMS_Stored_Procedures_B1_B8.sql.
5. Run 08_PROCEDURE_TESTS_ROLLBACK.sql AS ONE COMPLETE SCRIPT.

IMPORTANT LIMITATIONS
---------------------
- Positive tests verify transaction-local SQL behavior, NOT HTTP APIs.
- B.5 entry tests do not test the full immigration-law / visa-exemption
  decision. B.8 tests sequential writes in one session, not concurrent
  independent connections or an always-on audit interceptor.
- B.7 procedure is an example destructive workflow; it is NOT a replacement
  for correctly designed ON DELETE CASCADE FK constraints or retention rules.
- No live PostgreSQL server was accessible to run the suite here.
  Review actual DbGate results before declaring PASS.
- Package retains original seed+06 contents untouched except for README
  update and these supplementary SQL files.
