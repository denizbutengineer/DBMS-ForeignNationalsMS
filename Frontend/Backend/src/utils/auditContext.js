const { AsyncLocalStorage } = require('node:async_hooks')
const auditStorage = new AsyncLocalStorage()
function runWithAuditUser(staffId, callback) { return auditStorage.run({ staffId: String(staffId) }, callback) }
function runWithoutAudit(callback) { return auditStorage.run({ skipAudit: true }, callback) }
function getAuditContext() { return auditStorage.getStore() }
module.exports = { runWithAuditUser, runWithoutAudit, getAuditContext }
