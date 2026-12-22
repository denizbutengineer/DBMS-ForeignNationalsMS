const express = require('express')
const controller = require('../controllers/systemUsers.controller')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')
const { ROLE_GROUPS } = require('../config/roles')

const router = express.Router()
const requireAdmin = [requireAuthentication, requireRole(...ROLE_GROUPS.ADMIN)]

router.get('/', ...requireAdmin, controller.list)
router.post('/', ...requireAdmin, controller.create)
router.patch('/:staffId', ...requireAdmin, controller.update)
router.patch('/:staffId/password', ...requireAdmin, controller.changePassword)

module.exports = router
