const express = require('express')
const path = require('node:path')
const apiRoutes = require('./routes')
const { errorHandler } = require('./middleware/error.middleware')

const app = express()

app.disable('x-powered-by')
// In production, a local reverse proxy terminates HTTPS and forwards to Express.
app.set('trust proxy', 'loopback')
app.use(express.json({ limit: '1mb' }))
app.use('/api', apiRoutes)

if (process.env.NODE_ENV === 'production') {
  const frontendDist = path.resolve(__dirname, '../../Frontend/dist')
  app.use(express.static(frontendDist, { index: false, maxAge: '1h' }))
  app.use((req, res, next) => {
    if (req.method !== 'GET' || req.path.startsWith('/api') || !req.accepts('html')) return next()
    return res.sendFile(path.join(frontendDist, 'index.html'), (error) => {
      if (error) next(error)
    })
  })
}

app.use((req, res) => {
  if (req.path.startsWith('/api')) {
    return res.status(404).json({
      error: 'NOT_FOUND',
      message: 'The requested API endpoint does not exist.',
    })
  }
  return res.status(404).send('Not found.')
})

app.use(errorHandler)

module.exports = app
