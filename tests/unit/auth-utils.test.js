const test = require('node:test')
const assert = require('node:assert/strict')
const { hashPassword, verifyPassword } = require('../../Backend/src/utils/password')
const { createSessionToken, verifySessionToken } = require('../../Backend/src/utils/session')

test('password hashes can be verified without storing plain text', async () => {
  const password = 'FNMS-Strong-Test-Password-2026'
  const hash = await hashPassword(password)
  assert.notEqual(hash, password)
  assert.match(hash, /^scrypt\$v1\$/)
  assert.equal(await verifyPassword(password, hash), true)
  assert.equal(await verifyPassword('wrong-password', hash), false)
})

test('password policy rejects short passwords', async () => {
  await assert.rejects(() => hashPassword('short'), /at least 12 characters/)
})

test('signed session tokens validate and reject tampering', () => {
  process.env.SESSION_SECRET = 'test-secret-that-is-at-least-32-characters-long'
  const token = createSessionToken({ staffId: '42', role: 'Admin' })
  const payload = verifySessionToken(token)
  assert.equal(payload.sub, '42')
  assert.equal(payload.role, 'Admin')
  assert.equal(verifySessionToken(`${token.slice(0, -1)}x`), null)
})
