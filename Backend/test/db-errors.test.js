const test = require('node:test')
const assert = require('node:assert/strict')
const { mapDatabaseError } = require('../src/utils/dbErrors')

function dbError(code, message = 'database message') {
  const error = new Error(message)
  error.code = code
  return error
}

test('FNMS rule codes map to HTTP statuses and keep the database message', () => {
  const restricted = mapDatabaseError(dbError('FN003', 'Foreigner 42 has an active entry restriction'))
  assert.equal(restricted.status, 403)
  assert.equal(restricted.publicCode, 'ENTRY_RESTRICTED')
  assert.equal(restricted.message, 'Foreigner 42 has an active entry restriction')
  assert.equal(mapDatabaseError(dbError('FN001')).status, 404)
  assert.equal(mapDatabaseError(dbError('FN004')).status, 409)
  assert.equal(mapDatabaseError(dbError('FN005')).status, 422)
})

test('PostgreSQL integrity and input errors become client errors with safe messages', () => {
  const duplicate = mapDatabaseError(dbError('23505', 'duplicate key value violates unique constraint "x"'))
  assert.equal(duplicate.status, 409)
  assert.doesNotMatch(duplicate.message, /constraint/)
  assert.equal(mapDatabaseError(dbError('22P02')).status, 400)
})

test('unknown errors and errors with a status are left unchanged', () => {
  assert.equal(mapDatabaseError(dbError('XX000')).status, undefined)
  const own = new Error('mine')
  own.status = 418
  own.code = 'FN003'
  assert.equal(mapDatabaseError(own).status, 418)
})
