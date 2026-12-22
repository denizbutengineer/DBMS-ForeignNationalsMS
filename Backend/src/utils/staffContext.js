const { getAuditContext } = require('./auditContext')

// Exposes the signed-in officer to database triggers (T.6) for the current transaction only.
async function applyStaffContext(client) {
  const staffId = getAuditContext()?.staffId
  if (!staffId) return
  await client.query("SELECT set_config('fnms.staff_id', $1, true)", [String(staffId)])
}

module.exports = { applyStaffContext }
