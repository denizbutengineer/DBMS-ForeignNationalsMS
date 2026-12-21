const test = require('node:test')
const assert = require('node:assert/strict')
const {
  parseForeignerId,
  validateForeignerPayload,
  parseListOptions,
} = require('../../Backend/src/utils/foreignersValidation')

test('foreigner ID accepts positive numeric values', () => {
  assert.equal(parseForeignerId('42'), '42')
  assert.throws(() => parseForeignerId('0'), { status: 400 })
  assert.throws(() => parseForeignerId('abc'), { status: 400 })
})

test('foreigner payload requires first and last name', () => {
  assert.deepEqual(validateForeignerPayload({ firstName: 'Ada', lastName: 'Lovelace' }), {
    firstName: 'Ada',
    lastName: 'Lovelace',
  })
  assert.throws(() => validateForeignerPayload({ firstName: '', lastName: 'Lovelace' }), { status: 400 })
})

test('foreigner payload validates optional fields', () => {
  const payload = validateForeignerPayload({
    firstName: 'Ada',
    lastName: 'Lovelace',
    dateOfBirth: '1815-12-10',
    gender: 'Female',
    isPresent: true,
  })
  assert.equal(payload.gender, 'Female')
  assert.equal(payload.isPresent, true)
  assert.throws(() => validateForeignerPayload({ firstName: 'Ada', lastName: 'Lovelace', gender: 'Unknown' }), { status: 400 })
})

test('list options are bounded and validated', () => {
  assert.deepEqual(parseListOptions({ page: '2', limit: '500', search: '  Ada  ', gender: 'Female' }), {
    page: 2,
    limit: 100,
    search: 'Ada',
    nationality: '',
    gender: 'Female',
    isPresent: undefined,
  })
  assert.throws(() => parseListOptions({ gender: 'Unknown' }), { status: 400 })
})
