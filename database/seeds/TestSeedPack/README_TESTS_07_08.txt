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
