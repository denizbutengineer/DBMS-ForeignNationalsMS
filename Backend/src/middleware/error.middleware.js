const { mapDatabaseError } = require('../utils/dbErrors')

function errorHandler(error, _req, res, _next) {
  mapDatabaseError(error)
  if (!Number.isInteger(error.status) || error.status >= 500) console.error(error.stack || error)

  const statusCode = Number.isInteger(error.status)
    ? error.status
    : Number.isInteger(error.statusCode)
      ? error.statusCode
      : 500

  res.status(statusCode).json({
    error: statusCode >= 500 ? 'INTERNAL_SERVER_ERROR' : error.publicCode || 'REQUEST_ERROR',
    message:
      statusCode >= 500
        ? 'An unexpected server error occurred.'
        : error.message,
  })
}

module.exports = { errorHandler }
