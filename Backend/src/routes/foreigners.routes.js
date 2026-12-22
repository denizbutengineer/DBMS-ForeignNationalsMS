const express = require('express')
const controller = require('../controllers/foreigners.controller')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')

const router = express.Router()

router.use(requireAuthentication)
router.get('/', controller.list)
router.get('/:foreignerId', controller.getById)
router.get('/:foreignerId/travel-history', controller.travelHistory)
router.get('/:foreignerId/checkpoint', controller.checkpoint)
router.post('/', controller.create)
router.patch('/:foreignerId', controller.update)
router.post('/:foreignerId/citizenship', requireRole('Admin', 'Migration Officer'), controller.citizenship)

module.exports = router
