const express = require('express')
const controller = require('../controllers/border.controller')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')
const { ROLE_GROUPS } = require('../config/roles')

const BORDER_ROLES = ROLE_GROUPS.BORDER

const router = express.Router()

router.use(requireAuthentication, requireRole(...BORDER_ROLES))
router.post('/entry', controller.entry)
router.post('/exit', controller.exit)

module.exports = router
module.exports.BORDER_ROLES = BORDER_ROLES
