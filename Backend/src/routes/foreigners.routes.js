const express = require('express')
const controller = require('../controllers/foreigners.controller')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')
const { ROLE_GROUPS } = require('../config/roles')

const router = express.Router()

router.use(requireAuthentication)
router.get('/', controller.list)
router.get('/:foreignerId', controller.getById)
router.get('/:foreignerId/travel-history', controller.travelHistory)
router.get('/:foreignerId/checkpoint', controller.checkpoint)
router.post('/', requireRole(...ROLE_GROUPS.REGISTRATION), controller.create)
router.patch('/:foreignerId', requireRole(...ROLE_GROUPS.REGISTRATION), controller.update)
router.post('/:foreignerId/citizenship', requireRole(...ROLE_GROUPS.MIGRATION), controller.citizenship)

module.exports = router
