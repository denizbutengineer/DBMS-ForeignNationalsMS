const express = require('express')
const healthRoutes = require('./health.routes')
const authRoutes = require('./auth.routes')
const systemUsersRoutes = require('./systemUsers.routes')
const foreignersRoutes = require('./foreigners.routes')
const operationalRoutes = require('./operational.routes')
const dashboardRoutes = require('./dashboard.routes')
const queryLogsRoutes = require('./queryLogs.routes')
const borderRoutes = require('./border.routes')

const router = express.Router()

router.use('/health', healthRoutes)
router.use('/auth', authRoutes)
router.use('/system-users', systemUsersRoutes)
router.use('/foreigners', foreignersRoutes)
router.use('/border', borderRoutes)
router.use('/', operationalRoutes)
router.use('/dashboard', dashboardRoutes)
router.use('/query-logs', queryLogsRoutes)

module.exports = router
