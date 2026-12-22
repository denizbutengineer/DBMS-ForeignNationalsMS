const test = require('node:test')
const assert = require('node:assert/strict')
const { validateCitizenshipPayload } = require('../src/utils/foreignersValidation')
const { DELETE_PROCEDURES, deleteResource } = require('../src/services/operational.service')

test('citizenship transition requires an explicit boolean confirmation', () => {
  assert.equal(validateCitizenshipPayload({ confirm: true }), true)
  assert.throws(() => validateCitizenshipPayload({}), { status: 400 })
  assert.throws(() => validateCitizenshipPayload({ confirm: 'true' }), { status: 400 })
  assert.throws(() => validateCitizenshipPayload({ confirm: true, staffId: '1' }), { status: 400 })
})

test('delete is available only for record types with a delete procedure', async () => {
  assert.deepEqual(Object.keys(DELETE_PROCEDURES).sort(), ['documents', 'permits', 'residency', 'restrictions'])
  await assert.rejects(() => deleteResource('travel', '1'), { status: 400 })
})

test('delete rejects invalid identifiers before reaching the database', async () => {
  await assert.rejects(() => deleteResource('documents', 'abc'), { status: 400 })
  await assert.rejects(() => deleteResource('documents', '0'), { status: 400 })
  await assert.rejects(() => deleteResource('residency', '5', '2026-1-1'), { status: 400 })
})
