let transliteratorPromise

async function getTransliterator() {
  if (!transliteratorPromise) {
    transliteratorPromise = import('transliteration')
      .then((module) => module.transliterate)
      .catch((error) => {
        transliteratorPromise = null
        throw error
      })
  }

  return transliteratorPromise
}

async function transliterateName(value, fieldName) {
  const transliterate = await getTransliterator()

  const result = transliterate(value, { unknown: '?' })
    .normalize('NFKC')
    .replace(/[’‘]/g, "'")
    .replace(/[‐‑‒–—]/g, '-')
    .replace(/\s+/g, ' ')
    .trim()

  // Unknown characters must not silently enter the database.
  if (!result || result.includes('?') || /[^\x20-\x7E]/.test(result)) {
    const error = new Error(
      `${fieldName} contains characters that could not be transliterated.`
    )
    error.status = 400
    throw error
  }

  if (result.length > 100) {
    const error = new Error(`${fieldName} exceeds 100 characters after transliteration.`)
    error.status = 400
    throw error
  }

  return result
}

async function normalizeForeignerNames(payload) {
  const normalized = { ...payload }

  if (Object.hasOwn(normalized, 'firstName')) {
    normalized.firstName = await transliterateName(
      normalized.firstName,
      'First name'
    )
  }

  if (Object.hasOwn(normalized, 'lastName')) {
    normalized.lastName = await transliterateName(
      normalized.lastName,
      'Last name'
    )
  }

  return normalized
}

module.exports = { normalizeForeignerNames }