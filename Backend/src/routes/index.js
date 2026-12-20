const express = require('express')
const healthRoutes = require('./health.routes')
const authRoutes = require('./auth.routes')
const systemUsersRoutes = require('./systemUsers.routes')
const foreignersRoutes = require('./foreigners.routes')

const router = express.Router()

router.use('/health', healthRoutes)
router.use('/auth', authRoutes)
router.use('/system-users', systemUsersRoutes)
router.use('/foreigners', foreignersRoutes)

module.exports = router
