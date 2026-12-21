const { pool } = require('../config/db')

// Checks whether the Express API is running.
function getHealth(_req, res) {
  res.status(200).json({
    status: 'ok',
    api: 'connected',
    timestamp: new Date().toISOString(),
  })
}

// Checks whether the database is reachable.
async function getReadiness(_req, res) {
  try {
    await pool.query('SELECT 1')

    res.status(200).json({
      status: 'ready',
      api: 'connected',
      database: 'connected',
      timestamp: new Date().toISOString(),
    })
  } catch {
    res.status(503).json({
      status: 'not_ready',
      api: 'connected',
      database: 'disconnected',
      message: 'Database connection is not available.',
      timestamp: new Date().toISOString(),
    })
  }
}

module.exports = {
  getHealth,
  getReadiness,
}