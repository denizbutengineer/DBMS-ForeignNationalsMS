const test = require('node:test')
const assert = require('node:assert/strict')
const {
  parseForeignerId,
  validateForeignerPayload,
  parseListOptions,
} = require('../src/utils/foreignersValidation')

const validForeigner = {
  firstName: 'Ada',
  lastName: 'Lovelace',
  dateOfBirth: '1980-01-01',
  nationality: 'British',
  gender: 'Female',
  foreignNationalId: 'ABC12345',
  maritalStatus: 'Single',
}

test('foreigner ID accepts positive numeric IDs only', () => {
  assert.equal(parseForeignerId('42'), '42')
  assert.throws(() => parseForeignerId('0'), { status: 400 })
  assert.throws(() => parseForeignerId('4x'), { status: 400 })
})

test('valid foreigner payload is normalized', () => {
  const payload = validateForeignerPayload(validForeigner)
  assert.equal(payload.firstName, 'Ada')
  assert.equal(payload.foreignNationalId, 'ABC12345')
  assert.equal(payload.maritalStatus, 'Single')
})

test('presence is derived from border records and cannot be written', () => {
  assert.throws(() => validateForeignerPayload({ ...validForeigner, isPresent: true }), { status: 400 })
  assert.throws(() => validateForeignerPayload({ isPresent: false }, { partial: true }), { status: 400 })
})

test('foreigner validation rejects invalid dates, enums and unknown fields', () => {
  assert.throws(() => validateForeignerPayload({ ...validForeigner, dateOfBirth: '2024-02-30' }), { status: 400 })
  assert.throws(() => validateForeignerPayload({ ...validForeigner, gender: 'Unknown' }), { status: 400 })
  assert.throws(() => validateForeignerPayload({ ...validForeigner, role: 'Admin' }), { status: 400 })
})

test('partial update must include at least one editable field', () => {
  assert.throws(() => validateForeignerPayload({}, { partial: true }), { status: 400 })
  assert.deepEqual(validateForeignerPayload({ nationality: '  Canadian  ' }, { partial: true }), { nationality: 'Canadian' })
})

test('list filters are bounded and validated', () => {
  const options = parseListOptions({ page: '2', limit: '1000', gender: 'Male', isPresent: 'false' })
  assert.equal(options.page, 2)
  assert.equal(options.limit, 100)
  assert.equal(options.isPresent, false)
  assert.throws(() => parseListOptions({ gender: 'Unknown' }), { status: 400 })
})
