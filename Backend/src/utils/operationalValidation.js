const FIELD_TYPES = {
  foreignerId: 'id', usedDocumentId: 'id', restrictionDecisionNo: 'id',
  issuedDate: 'date', expirationDate: 'date', entryDateTime: 'datetime', exitDateTime: 'datetime',
  validFrom: 'date', validUntil: 'date', imposedDate: 'date', expiryDate: 'date', residencyValidUntil: 'date',
}

const RESOURCE_FIELDS = {
  documents: {
    allowed: ['foreignerId', 'serialNumber', 'documentType', 'issuedDate', 'expirationDate', 'issuedCountry', 'documentStatus'],
    required: ['foreignerId', 'serialNumber', 'documentType'],
  },
  travel: {
    allowed: ['foreignerId', 'usedDocumentId', 'entryDateTime', 'enteredBorderLine', 'exitDateTime', 'exitBorderLine'],
    required: ['foreignerId', 'entryDateTime', 'enteredBorderLine'],
  },
  permits: {
    allowed: ['foreignerId', 'permitType', 'validFrom', 'validUntil', 'permitStatus'],
    required: ['foreignerId', 'validFrom'],
  },
  restrictions: {
    allowed: ['foreignerId', 'restrictionDecisionNo', 'restrictionCode', 'reason', 'imposedDate', 'expiryDate'],
    required: ['foreignerId', 'restrictionDecisionNo', 'restrictionCode', 'imposedDate'],
  },
  residency: {
    allowed: ['foreignerId', 'validFrom', 'address', 'district', 'province', 'postalCode', 'residencyValidUntil'],
    required: ['foreignerId', 'validFrom', 'address'],
  },
}

function badRequest(message) {
  const error = new Error(message)
  error.status = 400
  return error
}

function validateOperationalPayload(resourceKey, payload, { partial = false } = {}) {
  const definition = RESOURCE_FIELDS[resourceKey]
  if (!definition) throw badRequest('Unknown resource.')
  if (!payload || typeof payload !== 'object' || Array.isArray(payload)) throw badRequest('A JSON object is required.')

  const allowed = new Set(definition.allowed)
  const immutableOnUpdate = {
    restrictions: ['restrictionDecisionNo'],
    residency: ['foreignerId', 'validFrom'],
  }
  if (partial) {
    const immutable = (immutableOnUpdate[resourceKey] || []).filter((field) => Object.prototype.hasOwnProperty.call(payload, field))
    if (immutable.length) throw badRequest(`These record identifiers cannot be changed: ${immutable.join(', ')}.`)
  }
  const unknown = Object.keys(payload).filter((field) => !allowed.has(field))
  if (unknown.length) throw badRequest(`Unsupported fields: ${unknown.join(', ')}.`)

  const result = {}
  for (const [field, raw] of Object.entries(payload)) {
    if (raw === '' || raw === null) {
      result[field] = null
      continue
    }
    const type = FIELD_TYPES[field]
    if (type === 'id') {
      if (!/^\d+$/.test(String(raw)) || String(raw) === '0') throw badRequest(`${field} must be a positive numeric ID.`)
      result[field] = String(raw)
    } else if (type === 'date') {
      if (typeof raw !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(raw)
        || Number.isNaN(Date.parse(`${raw}T00:00:00Z`))
        || new Date(`${raw}T00:00:00Z`).toISOString().slice(0, 10) !== raw) {
        throw badRequest(`${field} must be a valid YYYY-MM-DD date.`)
      }
      result[field] = raw
    } else if (type === 'datetime') {
      if (typeof raw !== 'string' || Number.isNaN(Date.parse(raw))) throw badRequest(`${field} must be a valid date/time.`)
      result[field] = raw
    } else if (typeof raw === 'string') {
      const value = raw.trim()
      const maximum = field === 'reason' || field === 'address' ? 2000 : 200
      if (value.length > maximum) throw badRequest(`${field} must not exceed ${maximum} characters.`)
      result[field] = value || null
    } else {
      throw badRequest(`${field} has an invalid value.`)
    }
  }

  if (!partial) {
    for (const field of definition.required) {
      if (result[field] === undefined || result[field] === null || result[field] === '') throw badRequest(`${field} is required.`)
    }
  } else {
    for (const field of definition.required) {
      if (Object.hasOwn(result, field) && (result[field] === null || result[field] === '')) {
        throw badRequest(`${field} cannot be cleared.`)
      }
    }
  }
  if (!Object.keys(result).length) throw badRequest('At least one field must be provided.')

  const dateRanges = {
    documents: ['issuedDate', 'expirationDate'],
    travel: ['entryDateTime', 'exitDateTime'],
    permits: ['validFrom', 'validUntil'],
    restrictions: ['imposedDate', 'expiryDate'],
    residency: ['validFrom', 'residencyValidUntil'],
  }
  const [startField, endField] = dateRanges[resourceKey] || []
  const startValue = result[startField]
  const endValue = result[endField]
  if (startValue && endValue && Date.parse(endValue) < Date.parse(startValue)) {
    throw badRequest(`${endField} cannot be earlier than ${startField}.`)
  }

  return result
}

module.exports = { RESOURCE_FIELDS, validateOperationalPayload }
