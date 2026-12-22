const test = require('node:test')
const assert = require('node:assert/strict')
const { types } = require('pg')
require('../src/config/db')

test('DATE values are returned exactly as stored, without a time zone shift', () => {
  const parseDate = types.getTypeParser(types.builtins.DATE)
  assert.equal(parseDate('2026-12-01'), '2026-12-01')
})

test('TIMESTAMPTZ values are still parsed as instants', () => {
  const parseTimestamp = types.getTypeParser(types.builtins.TIMESTAMPTZ)
  assert.ok(parseTimestamp('2026-12-21 10:00:00+03') instanceof Date)
})
