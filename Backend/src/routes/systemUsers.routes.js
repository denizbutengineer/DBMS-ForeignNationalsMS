const express = require('express')
const controller = require('../controllers/systemUsers.controller')
const { requireAuthentication, requireRole } = require('../middleware/auth.middleware')

const router = express.Router()
const requireAdmin = [requireAuthentication, requireRole('Admin')]

router.get('/', ...requireAdmin, controller.list)
router.post('/', ...requireAdmin, controller.create)
router.patch('/:staffId', ...requireAdmin, controller.update)
router.patch('/:staffId/password', ...requireAdmin, controller.changePassword)

module.exports = router
