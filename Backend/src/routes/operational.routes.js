const express = require('express')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')
const { ROLE_GROUPS } = require('../config/roles')
const { createResourceController, permitTypes } = require('../controllers/operational.controller')

const router = express.Router()

function mountResource(path, key, idParam = 'id', secondaryParam = null, { readOnly = false, writeRoles = ROLE_GROUPS.ADMIN } = {}) {
  const controller = createResourceController(key, idParam, secondaryParam)
  const itemPath = secondaryParam ? `/${path}/:${idParam}/:${secondaryParam}` : `/${path}/:${idParam}`
  router.get(`/${path}`, requireAuthentication, controller.list)
  router.get(itemPath, requireAuthentication, controller.get)
  if (readOnly) return
  router.patch(itemPath, requireAuthentication, requireRole(...writeRoles), controller.update)
  router.post(`/${path}`, requireAuthentication, requireRole(...writeRoles), controller.create)
}

mountResource('travel-documents', 'documents', 'documentId', null, { writeRoles: ROLE_GROUPS.REGISTRATION })
// Writes go through POST /api/border/entry and /api/border/exit.
mountResource('travel-records', 'travel', 'travelRecordId', null, { readOnly: true })
mountResource('visas-permits', 'permits', 'visaPermitId', null, { writeRoles: ROLE_GROUPS.MIGRATION })
mountResource('restrictions', 'restrictions', 'restrictionDecisionNo', null, { writeRoles: ROLE_GROUPS.MIGRATION })
mountResource('residency', 'residency', 'foreignerId', 'validFrom', { writeRoles: ROLE_GROUPS.MIGRATION })
router.get('/permit-types', requireAuthentication, permitTypes)

module.exports = router
