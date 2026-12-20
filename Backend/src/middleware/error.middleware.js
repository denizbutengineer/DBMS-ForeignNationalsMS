function errorHandler(error, _req, res, _next) {
  console.error(error.stack || error)

  const statusCode = Number.isInteger(error.status)
    ? error.status
    : Number.isInteger(error.statusCode)
      ? error.statusCode
      : 500

  res.status(statusCode).json({
    error: statusCode >= 500 ? 'INTERNAL_SERVER_ERROR' : 'REQUEST_ERROR',
    message:
      statusCode >= 500
        ? 'An unexpected server error occurred.'
        : error.message,
  })
}

module.exports = { errorHandler }
