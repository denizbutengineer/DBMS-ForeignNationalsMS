const test = require('node:test')
const assert = require('node:assert/strict')
const { validateOperationalPayload } = require('../src/utils/operationalValidation')

test('travel document payload validates required values and dates', () => {
  const payload = validateOperationalPayload('documents', {
    foreignerId: '12', serialNumber: 'P-1002', documentType: 'Passport',
    issuedDate: '2024-01-01', expirationDate: '2034-01-01',
  })
  assert.equal(payload.foreignerId, '12')
  assert.equal(payload.documentType, 'Passport')
  assert.throws(() => validateOperationalPayload('documents', {
    foreignerId: '12', serialNumber: 'P-1002', documentType: 'Passport',
    issuedDate: '2034-01-01', expirationDate: '2024-01-01',
  }), { status: 400 })
})

test('travel record requires entry fields and validates time order', () => {
  assert.throws(() => validateOperationalPayload('travel', { foreignerId: '3' }), { status: 400 })
  assert.throws(() => validateOperationalPayload('travel', {
    foreignerId: '3', entryDateTime: '2026-01-02T10:00', enteredBorderLine: 'Gate A',
    exitDateTime: '2026-01-01T10:00',
  }), { status: 400 })
})

test('permit and restriction date ranges must be chronological', () => {
  assert.throws(() => validateOperationalPayload('permits', {
    foreignerId: '3', validFrom: '2026-12-31', validUntil: '2026-01-01',
  }), { status: 400 })
  assert.throws(() => validateOperationalPayload('restrictions', {
    foreignerId: '3', restrictionDecisionNo: '10', restrictionCode: 'R1',
    imposedDate: '2026-12-31', expiryDate: '2026-01-01',
  }), { status: 400 })
})

test('residency record requires address and preserves composite key on update', () => {
  assert.throws(() => validateOperationalPayload('residency', {
    foreignerId: '3', validFrom: '2026-01-01',
  }), { status: 400 })
  assert.throws(() => validateOperationalPayload('residency', {
    foreignerId: '3',
  }, { partial: true }), { status: 400 })
  assert.throws(() => validateOperationalPayload('residency', {
    validFrom: '2026-01-01',
  }, { partial: true }), { status: 400 })
  assert.deepEqual(validateOperationalPayload('residency', {
    address: 'Main Street 1',
  }, { partial: true }), { address: 'Main Street 1' })
})

test('record identifiers cannot be changed in partial updates', () => {
  assert.throws(() => validateOperationalPayload('restrictions', {
    restrictionDecisionNo: '11',
  }, { partial: true }), { status: 400 })
})
