const ALLOWED_GENDERS = ['Male', 'Female', 'Other']
const ALLOWED_MARITAL_STATUSES = ['Single', 'Married', 'Divorced', 'Widowed', 'Other']
const EDITABLE_FIELDS = [
  'firstName',
  'lastName',
  'dateOfBirth',
  'nationality',
  'gender',
  'foreignNationalId',
  'maritalStatus',
]

function badRequest(message) {
  const error = new Error(message)
  error.status = 400
  return error
}

function parseForeignerId(value) {
  const id = String(value ?? '')
  if (!/^\d+$/.test(id) || id === '0') throw badRequest('A valid Foreigner ID is required.')
  return id
}

function validateDate(value) {
  if (value === null || value === '') return null
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    throw badRequest('Date of birth must use YYYY-MM-DD format.')
  }
  const date = new Date(`${value}T00:00:00.000Z`)
  if (Number.isNaN(date.getTime()) || date.toISOString().slice(0, 10) !== value) {
    throw badRequest('Date of birth is not a valid calendar date.')
  }
  if (date > new Date()) throw badRequest('Date of birth cannot be in the future.')
  return value
}

function validateForeignerPayload(body, { partial = false } = {}) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw badRequest('A valid JSON object is required.')
  }

  const payload = {}
  const has = (key) => Object.prototype.hasOwnProperty.call(body, key)

  if (!partial || has('firstName')) {
    const value = String(body.firstName ?? '').trim()
    if (!value || value.length > 100) throw badRequest('First name is required and must not exceed 100 characters.')
    payload.firstName = value
  }

  if (!partial || has('lastName')) {
    const value = String(body.lastName ?? '').trim()
    if (!value || value.length > 100) throw badRequest('Last name is required and must not exceed 100 characters.')
    payload.lastName = value
  }

  if (has('dateOfBirth')) payload.dateOfBirth = validateDate(body.dateOfBirth)
  if (has('nationality')) {
    const value = String(body.nationality ?? '').trim()
    if (value.length > 100) throw badRequest('Nationality must not exceed 100 characters.')
    payload.nationality = value || null
  }
  if (has('gender')) {
    const value = String(body.gender ?? '').trim()
    if (value && !ALLOWED_GENDERS.includes(value)) throw badRequest('Select a valid gender.')
    payload.gender = value || null
  }
  if (has('foreignNationalId')) {
    const value = String(body.foreignNationalId ?? '').trim()
    if (value.length > 20) throw badRequest('Foreign National ID must not exceed 20 characters.')
    payload.foreignNationalId = value || null
  }
  if (has('maritalStatus')) {
    const value = String(body.maritalStatus ?? '').trim()
    if (value && !ALLOWED_MARITAL_STATUSES.includes(value)) throw badRequest('Select a valid marital status.')
    payload.maritalStatus = value || null
  }
  // Presence is derived from border entry/exit records.
  if (has('isPresent')) throw badRequest('isPresent is calculated from border records and cannot be set.')

  const unknown = Object.keys(body).filter((key) => !EDITABLE_FIELDS.includes(key))
  if (unknown.length) throw badRequest(`Unsupported fields: ${unknown.join(', ')}.`)

  if (partial && Object.keys(payload).length === 0) throw badRequest('At least one editable field must be provided.')
  return payload
}

// Clients may echo the derived isPresent flag back; it is taken out here and checked by the controller.
function splitPresence(body = {}) {
  if (!body || typeof body !== 'object' || !Object.prototype.hasOwnProperty.call(body, 'isPresent')) {
    return { body, isPresent: undefined }
  }
  const { isPresent: raw, ...rest } = body
  let isPresent
  if (raw === true || raw === 'true') isPresent = true
  else if (raw === false || raw === 'false') isPresent = false
  else throw badRequest('isPresent must be true or false.')
  return { body: rest, isPresent }
}

function presenceConflict() {
  return badRequest('Presence follows border records and cannot be changed here. Register a border entry or exit instead.')
}

function parseListOptions(query = {}) {
  const page = Math.min(100000, Math.max(1, Number.parseInt(query.page, 10) || 1))
  const limit = Math.min(100, Math.max(1, Number.parseInt(query.limit, 10) || 10))
  const search = String(query.search || '').trim().slice(0, 100)
  const nationality = String(query.nationality || '').trim().slice(0, 100)
  const gender = String(query.gender || '').trim()
  if (gender && !ALLOWED_GENDERS.includes(gender)) throw badRequest('Invalid gender filter.')

  let isPresent
  if (query.isPresent === 'true') isPresent = true
  if (query.isPresent === 'false') isPresent = false

  return { page, limit, search, nationality, gender, isPresent }
}

function validateCitizenshipPayload(body) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) throw badRequest('A valid JSON object is required.')
  const unknown = Object.keys(body).filter((key) => key !== 'confirm')
  if (unknown.length) throw badRequest(`Unsupported fields: ${unknown.join(', ')}.`)
  if (body.confirm !== true) throw badRequest('Citizenship transition permanently deletes records; send { "confirm": true } to continue.')
  return true
}

module.exports = {
  ALLOWED_GENDERS,
  ALLOWED_MARITAL_STATUSES,
  parseForeignerId,
  validateForeignerPayload,
  validateCitizenshipPayload,
  parseListOptions,
  splitPresence,
  presenceConflict,
}
