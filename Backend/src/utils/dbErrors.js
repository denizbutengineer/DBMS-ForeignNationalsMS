// FNMS rule codes (FN001-FN007) are raised by API_INTERNAL procedures and triggers.
const DB_ERRORS = {
  FN001: { status: 404, error: 'NOT_FOUND' },
  FN002: { status: 400, error: 'VALIDATION_ERROR' },
  FN003: { status: 403, error: 'ENTRY_RESTRICTED' },
  FN004: { status: 409, error: 'STATE_CONFLICT' },
  FN005: { status: 422, error: 'INVALID_DOCUMENT' },
  FN006: { status: 409, error: 'PROTECTED_RELATIONSHIP' },
  FN007: { status: 403, error: 'ROLE_NOT_ALLOWED' },
  P0001: { status: 400, error: 'RULE_VIOLATION' },
  23502: { status: 400, error: 'MISSING_FIELD', message: 'A required value is missing.' },
  23503: { status: 409, error: 'RELATIONSHIP_VIOLATION', message: 'The record references a missing record or is still referenced by another record.' },
  23505: { status: 409, error: 'DUPLICATE_RECORD', message: 'A record with the same unique value already exists.' },
  23514: { status: 400, error: 'RULE_VIOLATION', message: 'The record violates a database validation rule.' },
  '22P02': { status: 400, error: 'INVALID_INPUT', message: 'One of the values has an invalid format.' },
  22001: { status: 400, error: 'INVALID_INPUT', message: 'One of the values is too long.' },
  22007: { status: 400, error: 'INVALID_INPUT', message: 'One of the dates has an invalid format.' },
  22008: { status: 400, error: 'INVALID_INPUT', message: 'One of the dates is out of range.' },
}

function mapDatabaseError(error) {
  if (!error || Number.isInteger(error.status)) return error
  const mapping = DB_ERRORS[error.code]
  if (!mapping) return error
  error.status = mapping.status
  error.publicCode = mapping.error
  if (mapping.message) error.message = mapping.message
  return error
}

module.exports = { DB_ERRORS, mapDatabaseError }
