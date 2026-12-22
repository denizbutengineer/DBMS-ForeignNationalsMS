const { getResource } = require('./operational.service')
const { withStaffTransaction } = require('../utils/staffContext')

// B.5: validates document, restriction and open travel cycle, then writes all entry relations.
async function registerEntry({ foreignerId, documentId, entryDateTime, enteredBorderLine }, staffId) {
  const result = await withStaffTransaction((client) => client.query(
    'CALL API_INTERNAL.Register_Border_Entry($1, $2, $3, $4, $5, NULL)',
    [foreignerId, documentId, staffId, entryDateTime, enteredBorderLine],
  ))
  const travelRecordId = String(result.rows[0].p_created_travel_record_id)
  return getResource('travel', travelRecordId)
}

// B.6: closes an open travel record and records the exit officer.
async function registerExit({ travelRecordId, exitDateTime, exitBorderLine }, staffId) {
  await withStaffTransaction((client) => client.query(
    'CALL API_INTERNAL.Register_Border_Exit($1, $2, $3, $4)',
    [travelRecordId, staffId, exitDateTime, exitBorderLine],
  ))
  return getResource('travel', travelRecordId)
}

module.exports = { registerEntry, registerExit }
