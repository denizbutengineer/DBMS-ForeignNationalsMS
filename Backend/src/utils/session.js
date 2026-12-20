const crypto = require('node:crypto')

const DEFAULT_TTL_SECONDS = 8 * 60 * 60

function getSessionSecret() {
  const secret = process.env.SESSION_SECRET
  if (!secret || secret.startsWith('REPLACE_WITH_') || Buffer.byteLength(secret, 'utf8') < 32) {
    const error = new Error('SESSION_SECRET must be configured with at least 32 characters.')
    error.status = 503
    throw error
  }
  return secret
}

function sign(value) {
  return crypto.createHmac('sha256', getSessionSecret()).update(value).digest('base64url')
}

function createSessionToken(user) {
  const now = Math.floor(Date.now() / 1000)
  const ttl = Number(process.env.SESSION_TTL_SECONDS || DEFAULT_TTL_SECONDS)
  const payload = Buffer.from(JSON.stringify({
    sub: String(user.staffId),
    role: user.role,
    iat: now,
    exp: now + ttl,
  })).toString('base64url')

  const unsignedToken = `v1.${payload}`
  return `${unsignedToken}.${sign(unsignedToken)}`
}

function verifySessionToken(token) {
  if (typeof token !== 'string') return null

  const parts = token.split('.')
  if (parts.length !== 3 || parts[0] !== 'v1') return null

  const unsignedToken = `${parts[0]}.${parts[1]}`
  const expectedSignature = Buffer.from(sign(unsignedToken))
  const actualSignature = Buffer.from(parts[2])

  if (expectedSignature.length !== actualSignature.length) return null
  if (!crypto.timingSafeEqual(expectedSignature, actualSignature)) return null

  try {
    const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'))
    const now = Math.floor(Date.now() / 1000)
    if (!payload.sub || !payload.exp || payload.exp <= now) return null
    return payload
  } catch {
    return null
  }
}

function sessionCookieName() {
  return process.env.SESSION_COOKIE_NAME || 'fnms_session'
}

function setSessionCookie(res, token) {
  const ttl = Number(process.env.SESSION_TTL_SECONDS || DEFAULT_TTL_SECONDS)
  const secure = process.env.NODE_ENV === 'production' ? '; Secure' : ''
  res.append('Set-Cookie', `${sessionCookieName()}=${encodeURIComponent(token)}; HttpOnly; Path=/; SameSite=Lax; Max-Age=${ttl}${secure}`)
}

function clearSessionCookie(res) {
  const secure = process.env.NODE_ENV === 'production' ? '; Secure' : ''
  res.append('Set-Cookie', `${sessionCookieName()}=; HttpOnly; Path=/; SameSite=Lax; Max-Age=0${secure}`)
}

function readCookie(req, name) {
  const header = req.headers.cookie || ''
  for (const part of header.split(';')) {
    const separator = part.indexOf('=')
    if (separator < 0) continue
    const key = part.slice(0, separator).trim()
    if (key === name) {
      try {
        return decodeURIComponent(part.slice(separator + 1).trim())
      } catch {
        return null
      }
    }
  }
  return null
}

module.exports = {
  createSessionToken,
  verifySessionToken,
  sessionCookieName,
  setSessionCookie,
  clearSessionCookie,
  readCookie,
}
