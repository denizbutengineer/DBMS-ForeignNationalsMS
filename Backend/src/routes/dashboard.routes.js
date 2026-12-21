const express = require('express')
const { requireAuthentication } = require('../middleware/auth.middleware')
const controller = require('../controllers/dashboard.controller')
const router = express.Router()
router.use(requireAuthentication)
router.get('/summary', controller.summary)
module.exports = router
