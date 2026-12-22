const { describe, test, before, after } = require('node:test')
const assert = require('node:assert/strict')
const { ENABLED, SKIP_REASON, start, stop, client, signedIn, waitForLog, uniqueId, getState } = require('./harness')

const DATE_ONLY = /^\d{4}-\d{2}-\d{2}$/

describe('FNMS API ↔ PostgreSQL integration', { skip: ENABLED ? false : SKIP_REASON, concurrency: false }, () => {
  let http
  let db

  before(async () => {
    const state = await start()
    db = state.pool
    http = {
      official: await signedIn('official'),
      border: await signedIn('border'),
      migration: await signedIn('migration'),
      admin: await signedIn('admin'),
    }
  })

  after(stop)

  // Data is picked from the live database so the suite works on any seeded copy.
  async function eligibleForEntry() {
    const result = await db.query(
      `SELECT AForeigner.Foreigner_ID::text AS "foreignerId", ADocument.Document_ID::text AS "documentId"
         FROM ENTITY.Foreigners AS AForeigner
         JOIN RELATION.Has_Travel_Document AS AHas ON AHas.Foreigner_ID = AForeigner.Foreigner_ID
         JOIN ENTITY.Travel_Documents AS ADocument ON ADocument.Document_ID = AHas.Document_ID
        WHERE ADocument.Document_Status = 'Valid'
          AND ADocument.Expiration_Date > CURRENT_DATE
          AND NOT API_INTERNAL.Has_Restriction_On_Date(AForeigner.Foreigner_ID, CURRENT_DATE)
          AND NOT EXISTS (
                SELECT 1 FROM RELATION.Has_Travel_Record AS ALink
                JOIN ENTITY.Travel_Records AS ARecord ON ARecord.Travel_Record_ID = ALink.Travel_Record_ID
               WHERE ALink.Foreigner_ID = AForeigner.Foreigner_ID AND ARecord.Exit_Date_Time IS NULL)
        ORDER BY AForeigner.Foreigner_ID
        LIMIT 1`,
    )
    assert.ok(result.rows[0], 'seed data has no foreigner eligible for entry')
    return result.rows[0]
  }

  describe('health and sessions', () => {
    test('readiness reports a connected database', async () => {
      const result = await client().get('/health/ready')
      assert.equal(result.status, 200)
      assert.equal(result.data.database, 'connected')
    })

    test('each test officer signs in and /auth/me returns the same staff', async () => {
      for (const [key, user] of Object.entries(getState().users)) {
        const me = await http[key].get('/auth/me')
        assert.equal(me.status, 200)
        assert.equal(String(me.data.user.staffId), user.id)
        assert.equal(me.data.user.role, user.role)
        assert.equal(me.data.user.passwordHash, undefined)
      }
    })

    test('wrong password is rejected and the attempt is not written to the query log', async () => {
      const since = new Date()
      const result = await client().post('/auth/login', { staffId: getState().users.official.id, password: 'definitely-wrong-password' })
      assert.equal(result.status, 401)
      assert.equal(await waitForLog(getState().users.official.id, 'password_hash', since, 800), null)
    })

    test('requests without a session are refused', async () => {
      assert.equal((await client().get('/foreigners')).status, 401)
    })
  })

  describe('role matrix (API layer)', () => {
    const cases = [
      ['official', 'post', '/border/entry', 403],
      ['official', 'post', '/visas-permits', 403],
      ['official', 'get', '/system-users', 403],
      ['official', 'get', '/query-logs', 403],
      ['border', 'post', '/visas-permits', 403],
      ['border', 'post', '/restrictions', 403],
      ['border', 'post', '/foreigners/1/citizenship', 403],
      ['migration', 'get', '/system-users', 403],
      ['admin', 'get', '/system-users', 200],
      ['admin', 'get', '/query-logs', 200],
    ]
    for (const [key, method, url, expected] of cases) {
      test(`${key} ${method.toUpperCase()} ${url} -> ${expected}`, async () => {
        const result = await http[key][method](url, method === 'get' ? undefined : {})
        assert.equal(result.status, expected, JSON.stringify(result.data))
      })
    }

    test('every role can read records, dashboard and checkpoint', async () => {
      for (const key of Object.keys(http)) {
        assert.equal((await http[key].get('/travel-records?limit=1')).status, 200)
        assert.equal((await http[key].get('/dashboard/summary')).status, 200)
        assert.equal((await http[key].get('/foreigners/1/checkpoint')).status, 200)
      }
    })

    test('travel records are read-only and deletion is not exposed', async () => {
      assert.equal((await http.admin.post('/travel-records', {})).status, 404)
      assert.equal((await http.admin.patch('/travel-records/1', {})).status, 404)
      assert.equal((await http.admin.del('/travel-documents/1')).status, 404)
    })
  })

  describe('border workflow through procedures B.5 / B.6', () => {
    let target
    let travelRecordId
    let since

    before(async () => {
      target = await eligibleForEntry()
      since = new Date()
    })

    test('checkpoint allows entry before the movement', async () => {
      const result = await http.border.get(`/foreigners/${target.foreignerId}/checkpoint`)
      assert.equal(result.status, 200)
      assert.equal(result.data.checkpoint.canEnter, true)
    })

    test('entry creates an open travel record (201)', async () => {
      const result = await http.border.post('/border/entry', { ...target, enteredBorderLine: 'IT Gate A' })
      assert.equal(result.status, 201, JSON.stringify(result.data))
      travelRecordId = result.data.item.travelRecordId
      assert.equal(result.data.item.exitDateTime, null)
    })

    test('the officer context reaches RELATION.Records_Entry', async () => {
      const result = await db.query('SELECT Staff_ID::text AS id FROM RELATION.Records_Entry WHERE Travel_Record_ID = $1', [travelRecordId])
      assert.equal(result.rows[0]?.id, getState().users.border.id)
    })

    test('a second entry while inside is a state conflict (FN004 -> 409)', async () => {
      const result = await http.border.post('/border/entry', { ...target, enteredBorderLine: 'IT Gate A' })
      assert.equal(result.status, 409)
      assert.equal(result.data.error, 'STATE_CONFLICT')
    })

    test('derived presence and checkpoint follow the open record', async () => {
      const person = await http.official.get(`/foreigners/${target.foreignerId}`)
      assert.equal(person.data.foreigner.isPresent, true)
      const check = await http.border.get(`/foreigners/${target.foreignerId}/checkpoint`)
      assert.equal(check.data.checkpoint.canExit, true)
      assert.equal(String(check.data.checkpoint.openTravelRecord.travelRecordId), travelRecordId)
    })

    test('exit by a Migration Officer closes the record (deferred T.9 passes)', async () => {
      const result = await http.migration.post('/border/exit', { travelRecordId, exitBorderLine: 'IT Gate B' })
      assert.equal(result.status, 200, JSON.stringify(result.data))
      assert.ok(result.data.item.exitDateTime)
    })

    test('exit twice is refused (409)', async () => {
      const result = await http.border.post('/border/exit', { travelRecordId, exitBorderLine: 'IT Gate B' })
      assert.equal(result.status, 409)
    })

    test('travel history (view C.2) shows entry and exit officers', async () => {
      const result = await http.official.get(`/foreigners/${target.foreignerId}/travel-history?limit=50`)
      const row = result.data.items.find((item) => item.travelRecordId === travelRecordId)
      assert.ok(row, 'record missing from travel history')
      assert.equal(row.entryStaffId, getState().users.border.id)
      assert.equal(row.exitStaffId, getState().users.migration.id)
      assert.equal(row.documentId, target.documentId)
    })

    test('the procedure calls are written to the query log under each officer (B.8)', async () => {
      assert.ok(await waitForLog(getState().users.border.id, 'Register_Border_Entry', since))
      assert.ok(await waitForLog(getState().users.migration.id, 'Register_Border_Exit', since))
    })

    test('request bodies cannot impersonate another officer', async () => {
      const result = await http.border.post('/border/entry', { ...target, enteredBorderLine: 'X', staffId: '1' })
      assert.equal(result.status, 400)
    })
  })

  describe('database rule errors are mapped to HTTP', () => {
    test('restricted person -> 403 ENTRY_RESTRICTED (T.4 / FN003)', async () => {
      const result = await db.query(
        `SELECT AForeigner.Foreigner_ID::text AS id, MIN(ADocument.Document_ID)::text AS doc
           FROM ENTITY.Foreigners AS AForeigner
           JOIN RELATION.Has_Travel_Document AS AHas ON AHas.Foreigner_ID = AForeigner.Foreigner_ID
           JOIN ENTITY.Travel_Documents AS ADocument ON ADocument.Document_ID = AHas.Document_ID
          WHERE API_INTERNAL.Has_Restriction_On_Date(AForeigner.Foreigner_ID, CURRENT_DATE)
            AND ADocument.Document_Status = 'Valid' AND ADocument.Expiration_Date > CURRENT_DATE
          GROUP BY AForeigner.Foreigner_ID LIMIT 1`,
      )
      if (!result.rows[0]) return
      const response = await http.border.post('/border/entry', { foreignerId: result.rows[0].id, documentId: result.rows[0].doc, enteredBorderLine: 'IT' })
      assert.equal(response.status, 403)
      assert.equal(response.data.error, 'ENTRY_RESTRICTED')
    })

    test("someone else's document -> 422 INVALID_DOCUMENT (FN005)", async () => {
      const target = await eligibleForEntry()
      const other = await db.query(
        'SELECT Document_ID::text AS id FROM RELATION.Has_Travel_Document WHERE Foreigner_ID <> $1 LIMIT 1',
        [target.foreignerId],
      )
      const response = await http.border.post('/border/entry', { foreignerId: target.foreignerId, documentId: other.rows[0].id, enteredBorderLine: 'IT' })
      assert.equal(response.status, 422)
      assert.equal(response.data.error, 'INVALID_DOCUMENT')
    })

    test('unknown foreigner -> 404 (FN001)', async () => {
      const response = await http.border.post('/border/entry', { foreignerId: '999999999', documentId: '1', enteredBorderLine: 'IT' })
      assert.equal(response.status, 404)
    })
  })

  describe('registration, updates, permits and citizenship', () => {
    let foreignerId
    let since

    before(() => { since = new Date() })

    test('an Official registers a foreign national with extra information (201)', async () => {
      const result = await http.official.post('/foreigners', {
        firstName: 'Integration', lastName: 'Person', dateOfBirth: '1990-05-17', nationality: 'Testland',
        gender: 'Other', foreignNationalId: uniqueId('IT'), maritalStatus: 'Single',
      })
      assert.equal(result.status, 201, JSON.stringify(result.data))
      foreignerId = String(result.data.foreigner.foreignerId)
      assert.match(result.data.foreigner.dateOfBirth, DATE_ONLY)
      assert.equal(result.data.foreigner.dateOfBirth, '1990-05-17')
      assert.equal(result.data.foreigner.isPresent, false)
    })

    test('isPresent is derived and cannot be written (400)', async () => {
      const result = await http.official.patch(`/foreigners/${foreignerId}`, { isPresent: true })
      assert.equal(result.status, 400)
    })

    test('a date of birth before 1900 is rejected by the API or T.10', async () => {
      const result = await http.official.patch(`/foreigners/${foreignerId}`, { dateOfBirth: '1899-12-31' })
      assert.equal(result.status, 400)
    })

    test('an update is recorded in RELATION.Updates for the officer (T.6)', async () => {
      const result = await http.official.patch(`/foreigners/${foreignerId}`, { maritalStatus: 'Married' })
      assert.equal(result.status, 200, JSON.stringify(result.data))
      const rows = await db.query('SELECT Staff_ID::text AS id FROM RELATION.Updates WHERE Foreigner_ID = $1', [foreignerId])
      assert.ok(rows.rows.some((row) => row.id === getState().users.official.id))
    })

    test('a Migration Officer issues a permit for the new person', async () => {
      const types = await http.migration.get('/permit-types')
      const permitType = types.data.items[0].type_name
      const today = new Date().toISOString().slice(0, 10)
      const validUntil = new Date(Date.now() + 30 * 86400000).toISOString().slice(0, 10)
      const result = await http.migration.post('/visas-permits', { foreignerId, permitType, validFrom: today, validUntil, permitStatus: 'Valid' })
      assert.equal(result.status, 201, JSON.stringify(result.data))
      assert.match(result.data.item.validFrom, DATE_ONLY)
    })

    test('a Border Police officer cannot issue permits (403)', async () => {
      const today = new Date().toISOString().slice(0, 10)
      const result = await http.border.post('/visas-permits', { foreignerId, validFrom: today })
      assert.equal(result.status, 403)
    })

    test('citizenship needs an explicit confirmation (400)', async () => {
      assert.equal((await http.migration.post(`/foreigners/${foreignerId}/citizenship`, {})).status, 400)
    })

    test('citizenship transition removes the person and every related row (B.7 + D.0–D.5)', async () => {
      const result = await http.migration.post(`/foreigners/${foreignerId}/citizenship`, { confirm: true })
      assert.equal(result.status, 200, JSON.stringify(result.data))
      assert.equal((await http.official.get(`/foreigners/${foreignerId}`)).status, 404)
      const left = await db.query(
        `SELECT (SELECT COUNT(*) FROM ENTITY.Foreigners WHERE Foreigner_ID = $1)
              + (SELECT COUNT(*) FROM RELATION.Updates WHERE Foreigner_ID = $1)
              + (SELECT COUNT(*) FROM RELATION.Has_Visa_Or_Permit WHERE Foreigner_ID = $1) AS n`,
        [foreignerId],
      )
      assert.equal(Number(left.rows[0].n), 0)
    })

    test('registration and citizenship queries are in the audit log', async () => {
      assert.ok(await waitForLog(getState().users.official.id, 'INSERT', since))
      assert.ok(await waitForLog(getState().users.migration.id, 'Process_Citizenship_Transition', since))
    })
  })

  describe('query log API', () => {
    test('sign-in queries are logged under the signed-in officer', async () => {
      const since = new Date()
      await signedIn('admin')
      assert.ok(await waitForLog(getState().users.admin.id, 'System_Users', since))
    })

    test('grouping windows return repeat counts', async () => {
      await http.admin.get('/dashboard/summary')
      await http.admin.get('/dashboard/summary')
      const grouped = await http.admin.get(`/query-logs?staffId=${getState().users.admin.id}&window=hour&limit=100`)
      assert.equal(grouped.status, 200)
      assert.equal(grouped.data.window, 'hour')
      const repeated = grouped.data.items.find((item) => item.repeatCount > 1)
      assert.ok(repeated, 'expected at least one repeated query')
      assert.equal(repeated.repeatLabel, `×${repeated.repeatCount}`)
      const raw = await http.admin.get(`/query-logs?staffId=${getState().users.admin.id}&window=none&limit=5`)
      assert.ok(raw.data.items.every((item) => item.repeatCount === 1))
    })

    test('an unknown window is rejected (400)', async () => {
      assert.equal((await http.admin.get('/query-logs?window=week')).status, 400)
    })
  })
})
