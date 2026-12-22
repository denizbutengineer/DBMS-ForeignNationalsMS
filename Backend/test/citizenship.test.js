const test = require('node:test')
const assert = require('node:assert/strict')
const { validateCitizenshipPayload } = require('../src/utils/foreignersValidation')

test('citizenship transition requires an explicit boolean confirmation', () => {
  assert.equal(validateCitizenshipPayload({ confirm: true }), true)
  assert.throws(() => validateCitizenshipPayload({}), { status: 400 })
  assert.throws(() => validateCitizenshipPayload({ confirm: 'true' }), { status: 400 })
  assert.throws(() => validateCitizenshipPayload({ confirm: true, staffId: '1' }), { status: 400 })
})

test('operational routes expose no DELETE endpoints', () => {
  const router = require('../src/routes/operational.routes')
  const methods = router.stack.filter((layer) => layer.route).flatMap((layer) => Object.keys(layer.route.methods))
  assert.ok(methods.length > 0)
  assert.equal(methods.includes('delete'), false)
})
