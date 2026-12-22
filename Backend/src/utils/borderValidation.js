const ENTRY_FIELDS = ['foreignerId', 'documentId', 'entryDateTime', 'enteredBorderLine']
const EXIT_FIELDS = ['travelRecordId', 'exitDateTime', 'exitBorderLine']

function badRequest(message) {
  const error = new Error(message)
  error.status = 400
  return error
}

function assertObject(body, allowed) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) throw badRequest('A JSON object is required.')
  const unknown = Object.keys(body).filter((field) => !allowed.includes(field))
  if (unknown.length) throw badRequest(`Unsupported fields: ${unknown.join(', ')}.`)
}

function parseId(value, field) {
  const id = String(value ?? '').trim()
  if (!/^\d+$/.test(id) || /^0+$/.test(id)) throw badRequest(`${field} must be a positive numeric ID.`)
  return id
}

function parseBorderLine(value, field) {
  const line = typeof value === 'string' ? value.trim() : ''
  if (!line || line.length > 100) throw badRequest(`${field} is required and must not exceed 100 characters.`)
  return line
}

// Missing time means "now"; an explicit time must be a valid ISO date-time that is not in the future.
function parseDateTime(value, field) {
  if (value === undefined || value === null || value === '') return new Date().toISOString()
  if (typeof value !== 'string' || Number.isNaN(Date.parse(value))) throw badRequest(`${field} must be a valid ISO date-time.`)
  const parsed = new Date(value)
  if (parsed.getTime() > Date.now() + 5 * 60 * 1000) throw badRequest(`${field} cannot be in the future.`)
  return parsed.toISOString()
}

function validateEntryPayload(body) {
  assertObject(body, ENTRY_FIELDS)
  return {
    foreignerId: parseId(body.foreignerId, 'foreignerId'),
    documentId: parseId(body.documentId, 'documentId'),
    entryDateTime: parseDateTime(body.entryDateTime, 'entryDateTime'),
    enteredBorderLine: parseBorderLine(body.enteredBorderLine, 'enteredBorderLine'),
  }
}

function validateExitPayload(body) {
  assertObject(body, EXIT_FIELDS)
  return {
    travelRecordId: parseId(body.travelRecordId, 'travelRecordId'),
    exitDateTime: parseDateTime(body.exitDateTime, 'exitDateTime'),
    exitBorderLine: parseBorderLine(body.exitBorderLine, 'exitBorderLine'),
  }
}

module.exports = { validateEntryPayload, validateExitPayload }
