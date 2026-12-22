const express = require('express')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')
const { ROLE_GROUPS } = require('../config/roles')
const controller = require('../controllers/queryLogs.controller')
const router = express.Router()
router.use(requireAuthentication, requireRole(...ROLE_GROUPS.ADMIN))
router.get('/', controller.list)
module.exports = router
