const { pool } = require('../config/db')

function getHealth(_req, res) {
  return res.status(200).json({
    status: 'ok',
    api: 'connected',
    timestamp: new Date().toISOString(),
  })
}

async function getReadiness(_req, res) {
  try {
    await pool.query('SELECT 1')
    return res.status(200).json({
      status: 'ready',
      api: 'connected',
      database: 'connected',
      timestamp: new Date().toISOString(),
    })
  } catch {
    return res.status(503).json({
      status: 'not_ready',
      api: 'connected',
      database: 'disconnected',
      message: 'Database connection is not available.',
      timestamp: new Date().toISOString(),
    })
  }
}

module.exports = { getHealth, getReadiness }
