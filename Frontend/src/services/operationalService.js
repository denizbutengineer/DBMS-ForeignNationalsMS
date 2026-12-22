import { apiRequest } from './api'

const paths = {
  documents: '/travel-documents',
  travel: '/travel-records',
  permits: '/visas-permits',
  restrictions: '/restrictions',
  residency: '/residency',
}

export function listResource(resource, options = {}) {
  const params = new URLSearchParams()
  Object.entries(options).forEach(([key, value]) => {
    if (value !== undefined && value !== null && value !== '') params.set(key, String(value))
  })
  return apiRequest(`${paths[resource]}?${params.toString()}`)
}

export function getResource(resource, id, secondaryId) {
  const suffix = secondaryId ? `/${encodeURIComponent(id)}/${encodeURIComponent(secondaryId)}` : `/${encodeURIComponent(id)}`
  return apiRequest(`${paths[resource]}${suffix}`)
}

export function createResource(resource, payload) {
  return apiRequest(paths[resource], { method: 'POST', body: JSON.stringify(payload) })
}

export function updateResource(resource, id, payload, secondaryId) {
  const suffix = secondaryId ? `/${encodeURIComponent(id)}/${encodeURIComponent(secondaryId)}` : `/${encodeURIComponent(id)}`
  return apiRequest(`${paths[resource]}${suffix}`, { method: 'PATCH', body: JSON.stringify(payload) })
}

export function getPermitTypes() {
  return apiRequest('/permit-types')
}


export function registerBorderEntry(payload) {
  return apiRequest('/border/entry', {
    method: 'POST',
    body: JSON.stringify(payload),
  })
}

export function registerBorderExit(payload) {
  return apiRequest('/border/exit', {
    method: 'POST',
    body: JSON.stringify(payload),
  })
}
