const {
  verifySessionToken,
  sessionCookieName,
  readCookie,
} = require('../utils/session')
const { findPublicUserById } = require('../services/systemUsers.service')
const { runWithAuditUser, runWithPendingAudit, getAuditContext } = require('../utils/auditContext')
const { flushPendingAudit } = require('../utils/queryAudit')

async function requireAuthentication(req, res, next) {
  try {
    const token = readCookie(req, sessionCookieName())
    const payload = verifySessionToken(token)

    if (!payload) {
      return res.status(401).json({
        error: 'UNAUTHENTICATED',
        message: 'Please sign in to continue.',
      })
    }

    const { user, context } = await runWithPendingAudit(async () => ({
      user: await findPublicUserById(payload.sub),
      context: getAuditContext(),
    }))
    if (!user) {
      return res.status(401).json({
        error: 'UNAUTHENTICATED',
        message: 'The user account is no longer available.',
      })
    }

    req.user = user
    void flushPendingAudit(context, user.staffId)
    return runWithAuditUser(user.staffId, next)
  } catch (error) {
    return next(error)
  }
}

function requireRole(...allowedRoles) {
  return (req, res, next) => {
    if (!req.user || !allowedRoles.includes(req.user.role)) {
      return res.status(403).json({
        error: 'FORBIDDEN',
        message: 'You do not have permission to perform this operation.',
      })
    }
    return next()
  }
}

module.exports = { requireAuthentication, requireRole }
