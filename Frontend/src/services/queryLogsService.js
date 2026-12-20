import { apiRequest } from './api'
export function getQueryLogs(options = {}) {
  const params = new URLSearchParams()
  Object.entries(options).forEach(([key, value]) => {
    if (value !== undefined && value !== null && value !== '') params.set(key, String(value))
  })
  return apiRequest(`/query-logs?${params.toString()}`)
}
