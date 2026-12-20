const { getDashboardSummary } = require('../services/dashboard.service')

async function summary(_req, res, next) {
  try { return res.json(await getDashboardSummary()) }
  catch (error) { return next(error) }
}

module.exports = { summary }
