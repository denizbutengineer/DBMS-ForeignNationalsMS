// Shared setup for the database-backed integration tests.
// They write data, so they run only with FNMS_INTEGRATION=1 against a local test database.
const path = require('node:path')
const crypto = require('node:crypto')

require('dotenv').config({ path: path.resolve(__dirname, '../../.env'), quiet: true })

const ENABLED = process.env.FNMS_INTEGRATION === '1'
const SKIP_REASON = 'set FNMS_INTEGRATION=1 and point Backend/.env at a test database'

const TEST_USERS = {
  official: 'Official',
  border: 'Border Police',
  migration: 'Migration Officer',
  admin: 'Admin',
}
const TEST_LAST_NAME = 'Integration'
const DISABLED_HASH = '!DISABLED_LOGIN'

let state = null

async function start() {
  if (state) return state
  const { pool } = require('../../src/config/db')
  const { installQueryAudit } = require('../../src/utils/queryAudit')
  const { hashPassword } = require('../../src/utils/password')
  const app = require('../../src/app')
  installQueryAudit(pool)

  // Test accounts are reused between runs; a fresh random password is set each time
  // and sign-in is disabled again in stop().
  const password = crypto.randomBytes(18).toString('base64url')
  const hash = await hashPassword(password)
  const users = {}
  for (const [key, role] of Object.entries(TEST_USERS)) {
    const firstName = `IT_${key}`
    const found = await pool.query(
      `SELECT AStaff.Staff_ID::text AS id FROM APP_INTERNAL.System_Users AS AStaff
        WHERE AStaff.First_Name = $1 AND AStaff.Last_Name = $2 AND AStaff.Role = $3
        ORDER BY AStaff.Staff_ID LIMIT 1`,
      [firstName, TEST_LAST_NAME, role],
    )
    let id = found.rows[0]?.id
    if (id) {
      await pool.query('UPDATE APP_INTERNAL.System_Users SET Password_Hash = $1 WHERE Staff_ID = $2', [hash, id])
    } else {
      const created = await pool.query(
        `INSERT INTO APP_INTERNAL.System_Users (First_Name, Last_Name, Department, Role, Password_Hash)
         VALUES ($1, $2, 'Integration Tests', $3, $4) RETURNING Staff_ID::text AS id`,
        [firstName, TEST_LAST_NAME, role, hash],
      )
      id = created.rows[0].id
    }
    users[key] = { id, role }
  }

  const server = await new Promise((resolve) => {
    const listener = app.listen(0, '127.0.0.1', () => resolve(listener))
  })
  const base = `http://127.0.0.1:${server.address().port}/api`
  state = { pool, server, base, users, password }
  return state
}

async function stop() {
  if (!state) return
  const { pool, server, users } = state
  await new Promise((resolve) => server.close(resolve))
  // Leave audit writes that are still in flight a moment to finish.
  await sleep(300)
  await pool.query(
    'UPDATE APP_INTERNAL.System_Users SET Password_Hash = $1 WHERE Staff_ID = ANY($2::bigint[])',
    [DISABLED_HASH, Object.values(users).map((user) => user.id)],
  )
  await pool.end()
  state = null
}

function sleep(ms) { return new Promise((resolve) => setTimeout(resolve, ms)) }

// Minimal HTTP client with its own session cookie.
function client() {
  let cookie = ''
  async function request(method, url, body) {
    const response = await fetch(`${state.base}${url}`, {
      method,
      headers: { ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}), ...(cookie ? { cookie } : {}) },
      body: body !== undefined ? JSON.stringify(body) : undefined,
    })
    const setCookie = response.headers.get('set-cookie')
    if (setCookie) cookie = setCookie.split(';')[0]
    const text = await response.text()
    let data = null
    try { data = text ? JSON.parse(text) : null } catch { data = text }
    return { status: response.status, data }
  }
  return {
    get: (url) => request('GET', url),
    post: (url, body = {}) => request('POST', url, body),
    patch: (url, body = {}) => request('PATCH', url, body),
    del: (url) => request('DELETE', url),
    async login(key) {
      const result = await request('POST', '/auth/login', { staffId: state.users[key].id, password: state.password })
      if (result.status !== 200) throw new Error(`Login failed for ${key}: ${result.status}`)
      return result
    },
  }
}

async function signedIn(key) {
  const http = client()
  await http.login(key)
  return http
}

// Polls the append-only query log; audit writes are asynchronous by design.
async function waitForLog(staffId, pattern, since, timeoutMs = 3000) {
  const deadline = Date.now() + timeoutMs
  while (Date.now() < deadline) {
    const result = await state.pool.query(
      `SELECT ALog.Executed_SQL_Query AS sql FROM APP_INTERNAL.System_Query_Logs AS ALog
        WHERE ALog.Staff_ID = $1 AND ALog.Execution_Timestamp >= $2 AND ALog.Executed_SQL_Query ILIKE $3
        LIMIT 1`,
      [staffId, since, `%${pattern}%`],
    )
    if (result.rows.length) return result.rows[0].sql
    await sleep(100)
  }
  return null
}

function uniqueId(prefix) {
  return `${prefix}-${Date.now().toString(36)}-${crypto.randomBytes(3).toString('hex')}`.toUpperCase().slice(0, 20)
}

module.exports = { ENABLED, SKIP_REASON, start, stop, client, signedIn, waitForLog, sleep, uniqueId, getState: () => state }
