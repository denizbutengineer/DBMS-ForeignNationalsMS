const express = require('express')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')
const controller = require('../controllers/queryLogs.controller')
const router = express.Router()
router.use(requireAuthentication, requireRole('Admin'))
router.get('/', controller.list)
module.exports = router
