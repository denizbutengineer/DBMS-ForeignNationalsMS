const express = require('express')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')
const { createResourceController, permitTypes } = require('../controllers/operational.controller')

const router = express.Router()

function mountResource(path, key, idParam = 'id', secondaryParam = null, { readOnly = false } = {}) {
  const controller = createResourceController(key, idParam, secondaryParam)
  const itemPath = secondaryParam ? `/${path}/:${idParam}/:${secondaryParam}` : `/${path}/:${idParam}`
  router.get(`/${path}`, requireAuthentication, controller.list)
  router.get(itemPath, requireAuthentication, controller.get)
  if (readOnly) return
  router.patch(itemPath, requireAuthentication, controller.update)
  router.post(`/${path}`, requireAuthentication, controller.create)
  router.delete(itemPath, requireAuthentication, requireRole('Admin'), controller.remove)
}

mountResource('travel-documents', 'documents', 'documentId')
// Writes go through POST /api/border/entry and /api/border/exit.
mountResource('travel-records', 'travel', 'travelRecordId', null, { readOnly: true })
mountResource('visas-permits', 'permits', 'visaPermitId')
mountResource('restrictions', 'restrictions', 'restrictionDecisionNo')
mountResource('residency', 'residency', 'foreignerId', 'validFrom')
router.get('/permit-types', requireAuthentication, permitTypes)

module.exports = router
