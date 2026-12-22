const test = require('node:test')
const assert = require('node:assert/strict')
const { ROLE_GROUPS } = require('../src/config/roles')
const { mapDatabaseError } = require('../src/utils/dbErrors')

test('role groups follow the agreed authorization matrix', () => {
  assert.deepEqual([...ROLE_GROUPS.REGISTRATION], ['Official', 'Border Police', 'Migration Officer', 'Admin'])
  assert.deepEqual([...ROLE_GROUPS.BORDER], ['Border Police', 'Migration Officer', 'Admin'])
  assert.deepEqual([...ROLE_GROUPS.MIGRATION], ['Migration Officer', 'Admin'])
  assert.deepEqual([...ROLE_GROUPS.ADMIN], ['Admin'])
  assert.throws(() => { ROLE_GROUPS.ADMIN.push('Official') })
})

test('database role violations map to 403', () => {
  const error = new Error('Role Official is not allowed for this operation (staff 1)')
  error.code = 'FN007'
  const mapped = mapDatabaseError(error)
  assert.equal(mapped.status, 403)
  assert.equal(mapped.publicCode, 'ROLE_NOT_ALLOWED')
})
