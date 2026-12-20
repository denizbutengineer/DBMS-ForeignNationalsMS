const test = require('node:test')
const assert = require('node:assert/strict')

process.env.SESSION_SECRET = 'test-session-secret-that-is-at-least-32-bytes-long'

const { hashPassword, verifyPassword } = require('../src/utils/password')
const { createSessionToken, verifySessionToken, readCookie } = require('../src/utils/session')
const { runWithAuditUser, runWithoutAudit, getAuditContext } = require('../src/utils/auditContext')

test('passwords are stored as scrypt hashes and verified correctly', async () => {
  const password = 'Correct-Horse-Battery-42!'
  const encoded = await hashPassword(password)
  assert.match(encoded, /^scrypt\$v1\$/)
  assert.notEqual(encoded, password)
  assert.equal(await verifyPassword(password, encoded), true)
  assert.equal(await verifyPassword('wrong-password-value', encoded), false)
})

test('password hashing rejects short passwords', async () => {
  await assert.rejects(() => hashPassword('short'), { status: 400 })
  await assert.rejects(() => hashPassword('x'.repeat(257)), { status: 400 })
})

test('session token round-trips and rejects tampering', () => {
  const token = createSessionToken({ staffId: '1042', role: 'Admin' })
  const payload = verifySessionToken(token)
  assert.equal(payload.sub, '1042')
  assert.equal(payload.role, 'Admin')
  assert.equal(verifySessionToken(`${token.slice(0, -1)}x`), null)
  assert.equal(verifySessionToken('not-a-session-token'), null)
})

test('cookie reader handles a named cookie safely', () => {
  const request = { headers: { cookie: 'other=value; fnms_session=abc%2Edef' } }
  assert.equal(readCookie(request, 'fnms_session'), 'abc.def')
  assert.equal(readCookie(request, 'missing'), null)
})

test('audit context is scoped to the asynchronous execution', async () => {
  await new Promise((resolve, reject) => {
    runWithAuditUser('1042', () => {
      try {
        assert.equal(getAuditContext().staffId, '1042')
        runWithoutAudit(() => assert.equal(getAuditContext().skipAudit, true))
        assert.equal(getAuditContext().staffId, '1042')
        resolve()
      } catch (error) { reject(error) }
    })
  })
})
