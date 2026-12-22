const { listQueryLogs, GROUP_WINDOWS } = require('../services/queryLogs.service')

async function list(req, res, next) {
  try {
    const page = Math.min(100000, Math.max(1, Number.parseInt(req.query.page, 10) || 1))
    const limit = Math.min(100, Math.max(1, Number.parseInt(req.query.limit, 10) || 20))
    const staffId = String(req.query.staffId || '').trim()
    if (staffId && !/^\d+$/.test(staffId)) {
      const error = new Error('Staff ID must be numeric.')
      error.status = 400
      throw error
    }

    const dateFrom = String(req.query.dateFrom || '').trim()
    const dateTo = String(req.query.dateTo || '').trim()
    const isValidDate = (value) => !value || (
      /^\d{4}-\d{2}-\d{2}$/.test(value)
      && !Number.isNaN(Date.parse(`${value}T00:00:00Z`))
      && new Date(`${value}T00:00:00Z`).toISOString().slice(0, 10) === value
    )
    if (!isValidDate(dateFrom) || !isValidDate(dateTo)) {
      const error = new Error('Date filters must use valid YYYY-MM-DD dates.')
      error.status = 400
      throw error
    }
    if (dateFrom && dateTo && dateFrom > dateTo) {
      const error = new Error('The start date cannot be later than the end date.')
      error.status = 400
      throw error
    }

    const window = String(req.query.window || 'minute').trim()
    if (!GROUP_WINDOWS.includes(window)) {
      const error = new Error(`Window must be one of: ${GROUP_WINDOWS.join(', ')}.`)
      error.status = 400
      throw error
    }

    const result = await listQueryLogs({
      window,
      page,
      limit,
      staffId,
      search: String(req.query.search || '').trim().slice(0, 200),
      dateFrom,
      dateTo,
    })
    return res.json(result)
  } catch (error) { return next(error) }
}

module.exports = { list }
