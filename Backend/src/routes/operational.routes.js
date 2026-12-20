const express = require('express')
const { requireAuthentication } = require('../middleware/auth.middleware')
const { createResourceController, permitTypes } = require('../controllers/operational.controller')

const router = express.Router()

function mountResource(path, key, idParam = 'id', secondaryParam = null) {
  const controller = createResourceController(key, idParam, secondaryParam)
  router.get(`/${path}`, requireAuthentication, controller.list)
  if (secondaryParam) {
    router.get(`/${path}/:${idParam}/:${secondaryParam}`, requireAuthentication, controller.get)
    router.patch(`/${path}/:${idParam}/:${secondaryParam}`, requireAuthentication, controller.update)
  } else {
    router.get(`/${path}/:${idParam}`, requireAuthentication, controller.get)
    router.patch(`/${path}/:${idParam}`, requireAuthentication, controller.update)
  }
  router.post(`/${path}`, requireAuthentication, controller.create)
}

mountResource('travel-documents', 'documents', 'documentId')
mountResource('travel-records', 'travel', 'travelRecordId')
mountResource('visas-permits', 'permits', 'visaPermitId')
mountResource('restrictions', 'restrictions', 'restrictionDecisionNo')
mountResource('residency', 'residency', 'foreignerId', 'validFrom')
router.get('/permit-types', requireAuthentication, permitTypes)

module.exports = router
