
const API_BASE_URL = (
  import.meta.env.VITE_API_BASE_URL || '/api'
).replace(/\/$/, '')

export async function apiRequest(path, options = {}) {
  const normalizedPath = path.startsWith('/')
    ? path
    : `/${path}`

  const headers = new Headers(options.headers || {})

  if (options.body && !headers.has('Content-Type')) {
    headers.set('Content-Type', 'application/json')
  }

  let response

  try {
    response = await fetch(`${API_BASE_URL}${normalizedPath}`, {
      ...options,
      headers,
      credentials: options.credentials || 'include',
    })
  } catch (error) {
    if (options.signal?.aborted) throw error
    throw new Error(
      'Backend API is unreachable. Check whether the Express server is running.'
    )
  }

  let data = null

  if (response.status !== 204) {
    const contentType = response.headers.get('content-type') || ''

    try {
      data = contentType.includes('application/json')
        ? await response.json()
        : await response.text()
    } catch {
      throw new Error('The server returned an invalid response.')
    }
  }

  if (!response.ok) {
    const message =
      data && typeof data === 'object' && data.message
        ? data.message
        : `Request failed with HTTP ${response.status}.`

    throw new Error(message)
  }

  return data
}
