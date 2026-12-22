const { AsyncLocalStorage } = require('node:async_hooks')
const auditStorage = new AsyncLocalStorage()
function runWithAuditUser(staffId, callback) { return auditStorage.run({ staffId: String(staffId) }, callback) }
function runWithoutAudit(callback) { return auditStorage.run({ skipAudit: true }, callback) }
// Queries run before the user is known (login, session check) wait here until the user is identified
function runWithPendingAudit(callback) { return auditStorage.run({ pending: [] }, callback) }
function getAuditContext() { return auditStorage.getStore() }
module.exports = { runWithAuditUser, runWithoutAudit, runWithPendingAudit, getAuditContext }
