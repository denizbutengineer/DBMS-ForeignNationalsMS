const { getAuditContext } = require('./auditContext')
const { recordQuery } = require('../services/queryLogs.service')

function getSqlText(args) {
  const query = args[0]
  if (typeof query === 'string') return query
  if (query && typeof query.text === 'string') return query.text
  return null
}

async function auditResult(context, sqlText) {
  if (!context?.staffId || context.skipAudit || !sqlText) return
  try {
    await recordQuery(context.staffId, sqlText)
  } catch (error) {
    // A business request should not be repeated merely because a secondary audit
    // write failed. Keep the failure visible to the server operator.
    console.error('FNMS query audit write failed:', error.message)
  }
}

function wrapQuery(originalQuery) {
  return function auditedQuery(...args) {
    const callbackStyle = typeof args[args.length - 1] === 'function'
    const context = getAuditContext()
    const sqlText = getSqlText(args)
    const result = originalQuery(...args)
    if (callbackStyle || !context?.staffId || context.skipAudit || typeof result?.then !== 'function' || !sqlText) {
      return result
    }
    return result.then(
      async (queryResult) => { await auditResult(context, sqlText); return queryResult },
      async (error) => { await auditResult(context, sqlText); throw error },
    )
  }
}

function installQueryAudit(pool) {
  if (pool.__fnmsAuditInstalled) return
  pool.query = wrapQuery(pool.query.bind(pool))

  const originalConnect = pool.connect.bind(pool)
  pool.connect = function auditedConnect(...args) {
    const callbackStyle = typeof args[0] === 'function'
    if (callbackStyle) return originalConnect(...args)
    return originalConnect().then((client) => {
      client.query = wrapQuery(client.query.bind(client))
      return client
    })
  }

  Object.defineProperty(pool, '__fnmsAuditInstalled', { value: true })
}

module.exports = { installQueryAudit }
