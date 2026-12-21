const test = require('node:test')
const assert = require('node:assert/strict')
const { validateOperationalPayload } = require('../../Backend/src/utils/operationalValidation')

test('travel document payload requires foreigner, serial and type', () => {
  assert.throws(() => validateOperationalPayload('documents', { serialNumber: 'A123', documentType: 'Passport' }), /foreignerId is required/)
  const value = validateOperationalPayload('documents', { foreignerId: '12', serialNumber: 'A123', documentType: 'Passport' })
  assert.equal(value.foreignerId, '12')
})

test('invalid calendar dates are rejected', () => {
  assert.throws(() => validateOperationalPayload('permits', { foreignerId: 1, validFrom: '2026-02-30' }), /valid YYYY-MM-DD/)
})

test('restriction payload requires a decision number and imposed date', () => {
  assert.throws(() => validateOperationalPayload('restrictions', { foreignerId: 4, restrictionCode: 'R1' }), /restrictionDecisionNo is required/)
})

test('residency payload validates composite key fields', () => {
  const value = validateOperationalPayload('residency', { foreignerId: 7, validFrom: '2026-01-01', address: 'Main Street 1' })
  assert.equal(value.foreignerId, '7')
})

test('unknown payload fields are rejected', () => {
  assert.throws(() => validateOperationalPayload('travel', { foreignerId: 1, entryDateTime: '2026-01-01T10:00', enteredBorderLine: 'Gate A', injectedSql: 'DROP TABLE' }), /Unsupported fields/)
})
