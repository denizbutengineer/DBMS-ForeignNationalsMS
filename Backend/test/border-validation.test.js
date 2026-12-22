const test = require('node:test')
const assert = require('node:assert/strict')
const { validateEntryPayload, validateExitPayload } = require('../src/utils/borderValidation')

test('entry payload requires foreigner, document and border line', () => {
  const payload = validateEntryPayload({ foreignerId: '12', documentId: 7, enteredBorderLine: ' Kapikule ' })
  assert.equal(payload.foreignerId, '12')
  assert.equal(payload.documentId, '7')
  assert.equal(payload.enteredBorderLine, 'Kapikule')
  assert.ok(!Number.isNaN(Date.parse(payload.entryDateTime)))
  assert.throws(() => validateEntryPayload({ foreignerId: '12', enteredBorderLine: 'Gate' }), { status: 400 })
  assert.throws(() => validateEntryPayload({ foreignerId: '12', documentId: '7', enteredBorderLine: '   ' }), { status: 400 })
})

test('officer cannot be chosen in the request body', () => {
  assert.throws(() => validateEntryPayload({
    foreignerId: '12', documentId: '7', enteredBorderLine: 'Gate', staffId: '1',
  }), { status: 400 })
  assert.throws(() => validateExitPayload({ travelRecordId: '5', exitBorderLine: 'Gate', staffId: '1' }), { status: 400 })
})

test('border times must be valid and not in the future', () => {
  assert.throws(() => validateEntryPayload({
    foreignerId: '12', documentId: '7', enteredBorderLine: 'Gate', entryDateTime: 'yesterday',
  }), { status: 400 })
  assert.throws(() => validateExitPayload({
    travelRecordId: '5', exitBorderLine: 'Gate', exitDateTime: new Date(Date.now() + 86400000).toISOString(),
  }), { status: 400 })
  const payload = validateExitPayload({ travelRecordId: '5', exitBorderLine: 'Gate', exitDateTime: '2026-01-02T10:00:00Z' })
  assert.equal(payload.exitDateTime, '2026-01-02T10:00:00.000Z')
})

test('ids must be positive numbers', () => {
  assert.throws(() => validateExitPayload({ travelRecordId: '0', exitBorderLine: 'Gate' }), { status: 400 })
  assert.throws(() => validateExitPayload({ travelRecordId: 'abc', exitBorderLine: 'Gate' }), { status: 400 })
})
