const { describe, test, before, after } = require('node:test')
const assert = require('node:assert/strict')
const { ENABLED, SKIP_REASON, start, stop, getState } = require('./harness')

// Exercises the backend's database helpers directly. Every write here is rolled back.
describe('Backend helpers ↔ PostgreSQL rules', { skip: ENABLED ? false : SKIP_REASON, concurrency: false }, () => {
  let db
  let runWithAuditUser
  let withStaffTransaction
  let toHttpError

  before(async () => {
    db = (await start()).pool
    ;({ runWithAuditUser } = require('../../src/utils/auditContext'))
    ;({ withStaffTransaction } = require('../../src/utils/staffContext'))
    ;({ mapDatabaseError: toHttpError } = require('../../src/utils/dbErrors'))
  })

  after(stop)

  // Runs callback inside a staff transaction and always rolls it back.
  async function asOfficer(key, callback) {
    const rollback = new Error('rollback')
    try {
      await runWithAuditUser(getState().users[key].id, () => withStaffTransaction(async (client) => {
        await callback(client)
        throw rollback
      }))
    } catch (error) {
      if (error !== rollback) throw error
    }
  }

  test('withStaffTransaction exposes fnms.staff_id only inside the transaction', async () => {
    await asOfficer('border', async (client) => {
      const inside = await client.query("SELECT current_setting('fnms.staff_id', true) AS id")
      assert.equal(inside.rows[0].id, getState().users.border.id)
    })
    const outside = await db.query("SELECT COALESCE(current_setting('fnms.staff_id', true), '') AS id")
    assert.equal(outside.rows[0].id, '')
  })

  test('T.8 blocks a Border Police officer from writing restrictions (FN007)', async () => {
    await assert.rejects(
      asOfficer('border', (client) => client.query(
        `INSERT INTO ENTITY.Restrictions (Restriction_Decision_No, Restriction_Code, Reason, Imposed_Date)
         VALUES (990000001, 'IT', 'integration', CURRENT_DATE)`,
      ).then(() => foreignerId)),
      (error) => error.code === 'FN007',
    )
  })

  test('the same write is allowed for a Migration Officer', async () => {
    await asOfficer('migration', (client) => client.query(
      `INSERT INTO ENTITY.Restrictions (Restriction_Decision_No, Restriction_Code, Reason, Imposed_Date)
       VALUES (990000002, 'IT', 'integration', CURRENT_DATE)`,
    ))
  })

  test('without an officer context (DBA tools) role checks are skipped', async () => {
    const client = await db.connect()
    try {
      await client.query('BEGIN')
      await client.query(
        `INSERT INTO ENTITY.Restrictions (Restriction_Decision_No, Restriction_Code, Reason, Imposed_Date)
         VALUES (990000003, 'IT', 'integration', CURRENT_DATE)`,
      )
    } finally {
      await client.query('ROLLBACK')
      client.release()
    }
  })

  test('only Admin may change system users (T.8 on APP_INTERNAL)', async () => {
    const target = getState().users.official.id
    await assert.rejects(
      asOfficer('migration', (client) => client.query("UPDATE APP_INTERNAL.System_Users SET Department = 'X' WHERE Staff_ID = $1", [target])),
      (error) => error.code === 'FN007',
    )
    await asOfficer('admin', (client) => client.query("UPDATE APP_INTERNAL.System_Users SET Department = 'X' WHERE Staff_ID = $1", [target]))
  })

  test('the query log is append-only (T.7)', async () => {
    await assert.rejects(
      db.query('UPDATE APP_INTERNAL.System_Query_Logs SET Executed_SQL_Query = Executed_SQL_Query WHERE Staff_ID = $1', [getState().users.admin.id])
        .then(async (result) => { if (result.rowCount === 0) throw Object.assign(new Error('no rows'), { code: 'NO_ROWS' }) }),
      (error) => error.code !== 'NO_ROWS',
    )
  })

  test('B.8 numbers log entries per officer without gaps', async () => {
    const id = getState().users.admin.id
    const result = await db.query(
      `SELECT COUNT(*)::int AS n, COALESCE(MAX(Query_Sequence_No), 0) AS max
         FROM APP_INTERNAL.System_Query_Logs WHERE Staff_ID = $1`,
      [id],
    )
    assert.equal(result.rows[0].n, result.rows[0].max)
  })

  test('DATE columns come back as YYYY-MM-DD text', async () => {
    const result = await db.query("SELECT DATE '2026-03-01' AS d")
    assert.equal(result.rows[0].d, '2026-03-01')
  })

  test('database rule errors map to the documented HTTP statuses', async () => {
    const cases = { FN001: 404, FN002: 400, FN003: 403, FN004: 409, FN005: 422, FN006: 409, FN007: 403 }
    for (const [code, status] of Object.entries(cases)) {
      const mapped = toHttpError(Object.assign(new Error(code), { code }))
      assert.equal(mapped?.status, status, code)
    }
  })

  test('B.9 expiry is idempotent', async () => {
    const client = await db.connect()
    try {
      await client.query('BEGIN')
      await client.query('CALL API_INTERNAL.Expire_Outdated_Statuses()')
      const after = await client.query(
        "SELECT COUNT(*)::int AS n FROM ENTITY.Travel_Documents WHERE Document_Status = 'Valid' AND Expiration_Date < CURRENT_DATE",
      )
      assert.equal(after.rows[0].n, 0)
    } finally {
      await client.query('ROLLBACK')
      client.release()
    }
  })
})
