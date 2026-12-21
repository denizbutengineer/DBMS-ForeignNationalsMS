import { apiRequest } from './api'

export function getSystemUsers({ search = '', role = '', page = 1, limit = 10 } = {}) {
  const params = new URLSearchParams({
    search,
    role,
    page: String(page),
    limit: String(limit),
  })
  return apiRequest(`/system-users?${params.toString()}`)
}

export function createSystemUser(payload) {
  return apiRequest('/system-users', {
    method: 'POST',
    body: JSON.stringify(payload),
  })
}

export function updateSystemUser(staffId, payload) {
  return apiRequest(`/system-users/${encodeURIComponent(staffId)}`, {
    method: 'PATCH',
    body: JSON.stringify(payload),
  })
}

export function changeSystemUserPassword(staffId, password) {
  return apiRequest(`/system-users/${encodeURIComponent(staffId)}/password`, {
    method: 'PATCH',
    body: JSON.stringify({ password }),
  })
}
