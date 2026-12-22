const { pool } = require('../config/db')
const { getAuditContext } = require('./auditContext')

// Exposes the signed-in officer to database triggers (T.6, T.8) for the current transaction only.
async function applyStaffContext(client) {
  const staffId = getAuditContext()?.staffId
  if (!staffId) return
  await client.query("SELECT set_config('fnms.staff_id', $1, true)", [String(staffId)])
}

// Runs callback(client) in one transaction that carries the officer context.
async function withStaffTransaction(callback) {
  const client = await pool.connect()
  try {
    await client.query('BEGIN')
    await applyStaffContext(client)
    const result = await callback(client)
    await client.query('COMMIT')
    return result
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {})
    throw error
  } finally {
    client.release()
  }
}

module.exports = { applyStaffContext, withStaffTransaction }
