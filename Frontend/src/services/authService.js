import { apiRequest } from './api'

export function signIn(staffId, password) {
  return apiRequest('/auth/login', {
    method: 'POST',
    body: JSON.stringify({ staffId, password }),
  })
}

export function signOut() {
  return apiRequest('/auth/logout', { method: 'POST' })
}

export function getCurrentUser() {
  return apiRequest('/auth/me')
}
