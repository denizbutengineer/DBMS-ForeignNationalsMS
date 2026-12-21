const express = require('express')
const controller = require('../controllers/foreigners.controller')
const { requireAuthentication } = require('../middleware/auth.middleware')

const router = express.Router()

router.use(requireAuthentication)
router.get('/', controller.list)
router.get('/:foreignerId', controller.getById)
router.post('/', controller.create)
router.patch('/:foreignerId', controller.update)

module.exports = router
