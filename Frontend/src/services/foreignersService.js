import { apiRequest } from './api'

export function getForeigners({ search = '', nationality = '', gender = '', isPresent = '', page = 1, limit = 10 } = {}) {
  const params = new URLSearchParams({
    search,
    nationality,
    gender,
    page: String(page),
    limit: String(limit),
  })
  if (isPresent !== '') params.set('isPresent', isPresent)
  return apiRequest(`/foreigners?${params.toString()}`)
}

export function getForeigner(foreignerId) {
  return apiRequest(`/foreigners/${encodeURIComponent(foreignerId)}`)
}

export function createForeigner(payload) {
  return apiRequest('/foreigners', {
    method: 'POST',
    body: JSON.stringify(payload),
  })
}

export function updateForeigner(foreignerId, payload) {
  return apiRequest(`/foreigners/${encodeURIComponent(foreignerId)}`, {
    method: 'PATCH',
    body: JSON.stringify(payload),
  })
}

export function processCitizenship(foreignerId) {
  return apiRequest(`/foreigners/${encodeURIComponent(foreignerId)}/citizenship`, {
    method: 'POST',
    body: JSON.stringify({ confirm: true }),
  })
}
