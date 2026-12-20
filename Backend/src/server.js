const path = require('node:path')

require('dotenv').config({
  path: path.resolve(__dirname, '../.env'),
})

const app = require('./app')
const { pool } = require('./config/db')
const { installQueryAudit } = require('./utils/queryAudit')

installQueryAudit(pool)

const port = Number(process.env.PORT || 3000)
const host = process.env.HOST || '127.0.0.1'

const server = app.listen(port, host, () => {
  console.log(`Backend API listening on http://${host}:${port}`)
  console.log('Database connection will be checked separately.')
})

let shuttingDown = false

async function shutdown(signal) {
  if (shuttingDown) return

  shuttingDown = true
  console.log(`${signal} received. Shutting down...`)

  server.close(async () => {
    try {
      await pool.end()
      process.exit(0)
    } catch (error) {
      console.error('Error while closing PostgreSQL pool:', error)
      process.exit(1)
    }
  })
}

process.once('SIGINT', () => shutdown('SIGINT'))
process.once('SIGTERM', () => shutdown('SIGTERM'))