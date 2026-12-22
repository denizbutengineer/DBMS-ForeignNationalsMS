const test = require('node:test')
const assert = require('node:assert/strict')
const { applyStaffContext } = require('../src/utils/staffContext')
const { runWithAuditUser } = require('../src/utils/auditContext')
const { GROUP_WINDOWS } = require('../src/services/queryLogs.service')

function fakeClient() {
  const calls = []
  return { calls, query: async (text, values) => { calls.push({ text, values }) } }
}

test('staff context is passed to the database only for a signed-in officer', async () => {
  const anonymous = fakeClient()
  await applyStaffContext(anonymous)
  assert.equal(anonymous.calls.length, 0)

  const officer = fakeClient()
  await runWithAuditUser('16', () => applyStaffContext(officer))
  assert.equal(officer.calls.length, 1)
  assert.match(officer.calls[0].text, /set_config\('fnms\.staff_id', \$1, true\)/)
  assert.deepEqual(officer.calls[0].values, ['16'])
})

test('query log grouping supports raw and time-window views', () => {
  assert.deepEqual(GROUP_WINDOWS, ['none', 'second', 'minute', 'hour'])
})
