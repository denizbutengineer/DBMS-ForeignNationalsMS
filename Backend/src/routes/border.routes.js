const express = require('express')
const controller = require('../controllers/border.controller')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')

const BORDER_ROLES = ['Border Police', 'Migration Officer', 'Admin']

const router = express.Router()

router.use(requireAuthentication, requireRole(...BORDER_ROLES))
router.post('/entry', controller.entry)
router.post('/exit', controller.exit)

module.exports = router
module.exports.BORDER_ROLES = BORDER_ROLES
