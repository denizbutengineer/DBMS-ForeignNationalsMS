const express = require('express')
const apiRoutes = require('./routes')
const { errorHandler } = require('./middleware/error.middleware')

const app = express()

app.disable('x-powered-by')
// The production reverse proxy (Nginx) runs on the same host.
app.set('trust proxy', 'loopback')
app.use(express.json({ limit: '1mb' }))
app.use('/api', apiRoutes)

app.use((_req, res) => {
  res.status(404).json({
    error: 'NOT_FOUND',
    message: 'The requested endpoint does not exist.',
  })
})

app.use(errorHandler)

module.exports = app
