const test = require('node:test')
const assert = require('node:assert/strict')
const { runWithPendingAudit, getAuditContext } = require('../src/utils/auditContext')
const { installQueryAudit, flushPendingAudit } = require('../src/utils/queryAudit')

function fakePool() {
  const executed = []
  const pool = {
    query: async (text) => { executed.push(text); return { rows: [] } },
    connect: async () => ({ query: async () => ({ rows: [] }), release() {} }),
  }
  installQueryAudit(pool)
  return { pool, executed }
}

test('queries before identification are held, not written', async () => {
  const { pool } = fakePool()
  const context = await runWithPendingAudit(async () => {
    await pool.query('SELECT staff_id FROM system_users WHERE staff_id = $1')
    await pool.query('SELECT 2')
    return getAuditContext()
  })
  assert.deepEqual(context.pending, ['SELECT staff_id FROM system_users WHERE staff_id = $1', 'SELECT 2'])
  assert.equal(context.staffId, undefined)
})

test('flushing an empty or missing context does nothing', async () => {
  await flushPendingAudit(undefined, '1')
  await flushPendingAudit({ pending: [] }, '1')
})
