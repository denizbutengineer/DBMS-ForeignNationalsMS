const { authenticateStaff } = require('../services/auth.service')
const { runWithPendingAudit, getAuditContext } = require('../utils/auditContext')
const { flushPendingAudit } = require('../utils/queryAudit')
const { createSessionToken, setSessionCookie, clearSessionCookie } = require('../utils/session')

const attemptsByIp = new Map()
const WINDOW_MS = 15 * 60 * 1000
const MAX_ATTEMPTS = 10

function isRateLimited(ip) {
  const now = Date.now()
  const current = attemptsByIp.get(ip)
  if (!current || current.resetAt <= now) {
    attemptsByIp.set(ip, { count: 1, resetAt: now + WINDOW_MS })
    return false
  }
  current.count += 1
  return current.count > MAX_ATTEMPTS
}

function clearAttempts(ip) {
  attemptsByIp.delete(ip)
}

async function login(req, res, next) {
  try {
    const ip = req.ip || req.socket.remoteAddress || 'unknown'
    if (isRateLimited(ip)) {
      return res.status(429).json({
        error: 'TOO_MANY_ATTEMPTS',
        message: 'Too many sign-in attempts. Please try again later.',
      })
    }

    const staffId = String(req.body?.staffId ?? '').trim()
    const password = req.body?.password

    if (!/^\d+$/.test(staffId) || typeof password !== 'string' || password.length === 0) {
      return res.status(400).json({
        error: 'VALIDATION_ERROR',
        message: 'A valid Staff ID and password are required.',
      })
    }

    // Failed attempts are not attributed: the Staff ID may not exist
    const { user, context } = await runWithPendingAudit(async () => ({
      user: await authenticateStaff(staffId, password),
      context: getAuditContext(),
    }))
    if (!user) {
      return res.status(401).json({
        error: 'INVALID_CREDENTIALS',
        message: 'The Staff ID or password is incorrect.',
      })
    }

    clearAttempts(ip)
    void flushPendingAudit(context, user.staffId)
    const token = createSessionToken(user)
    setSessionCookie(res, token)
    return res.status(200).json({ user })
  } catch (error) {
    return next(error)
  }
}

function logout(_req, res) {
  clearSessionCookie(res)
  return res.status(200).json({ message: 'Signed out successfully.' })
}

function currentUser(req, res) {
  return res.status(200).json({ user: req.user })
}

module.exports = { login, logout, currentUser }
