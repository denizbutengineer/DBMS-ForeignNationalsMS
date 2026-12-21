import { apiRequest } from './api'

export function getDashboardSummary() {
  return apiRequest('/dashboard/summary')
}

export function getBackendHealth() {
  return apiRequest('/health')
}
