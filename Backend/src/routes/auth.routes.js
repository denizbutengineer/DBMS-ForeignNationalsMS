const express = require('express')
const { login, logout, currentUser } = require('../controllers/auth.controller')
const { requireAuthentication } = require('../middleware/auth.middleware')

const router = express.Router()

router.post('/login', login)
router.post('/logout', logout)
router.get('/me', requireAuthentication, currentUser)

module.exports = router
