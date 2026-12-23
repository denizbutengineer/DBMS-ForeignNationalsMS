const { pool } = require('../config/db')
const { applyStaffContext } = require('../utils/staffContext')
const { normalizeForeignerNames } = require('../utils/nameTransliteration')

const DEFAULT_SCHEMA_CANDIDATES = ['entity', 'public']
const COLUMN_MAP = {
  foreignerId: 'foreigner_id',
  firstName: 'first_name',
  lastName: 'last_name',
  dateOfBirth: 'date_of_birth',
  nationality: 'nationality',
  gender: 'gender',
}
// Stored in ENTITY.Foreigner_Extra_Information (1:1, optional).
const EXTRA_COLUMN_MAP = {
  foreignNationalId: 'foreign_national_id',
  maritalStatus: 'marital_status',
}
const WRITABLE_FIELDS = ['firstName', 'lastName', 'dateOfBirth', 'nationality', 'gender']
const EXTRA_FIELDS = Object.keys(EXTRA_COLUMN_MAP)

let tableMetadataPromise

function quoteIdentifier(identifier) {
  return `"${String(identifier).replace(/"/g, '""')}"`
}

function getSchemaCandidates() {
  const configured = String(process.env.FNMS_ENTITY_SCHEMA || '').trim().toLowerCase()
  if (!configured) return DEFAULT_SCHEMA_CANDIDATES
  if (!DEFAULT_SCHEMA_CANDIDATES.includes(configured)) {
    const error = new Error('FNMS_ENTITY_SCHEMA must be either entity or public.')
    error.status = 500
    throw error
  }
  return [configured]
}

async function relationExists(qualifiedName) {
  const result = await pool.query('SELECT to_regclass($1) IS NOT NULL AS exists', [qualifiedName])
  return result.rows[0].exists
}

async function getForeignersTable(forceRefresh = false) {
  if (forceRefresh) tableMetadataPromise = undefined

  if (!tableMetadataPromise) {
    tableMetadataPromise = (async () => {
      const schemas = getSchemaCandidates()
      const result = await pool.query(
        `SELECT table_schema, column_name, is_nullable, column_default, is_identity
           FROM information_schema.columns
          WHERE table_name = 'foreigners'
            AND table_schema = ANY($1::text[])
          ORDER BY array_position($1::text[], table_schema), ordinal_position`,
        [schemas],
      )

      const grouped = new Map()
      const requiredBySchema = new Map()
      for (const row of result.rows) {
        if (!grouped.has(row.table_schema)) grouped.set(row.table_schema, new Set())
        grouped.get(row.table_schema).add(row.column_name.toLowerCase())
        if (row.is_nullable === 'NO' && row.column_default === null && row.is_identity !== 'YES') {
          if (!requiredBySchema.has(row.table_schema)) requiredBySchema.set(row.table_schema, new Set())
          requiredBySchema.get(row.table_schema).add(row.column_name.toLowerCase())
        }
      }

      for (const schema of schemas) {
        const columns = grouped.get(schema)
        if (!columns) continue

        const missing = ['foreigner_id', 'first_name', 'last_name'].filter((column) => !columns.has(column))
        if (missing.length > 0) continue

        const extraName = `${schema}.foreigner_extra_information`
        const presenceName = 'api_internal.currently_present_foreigners'
        return {
          schema,
          table: 'foreigners',
          columns,
          requiredColumns: requiredBySchema.get(schema) || new Set(),
          qualifiedName: `${quoteIdentifier(schema)}.${quoteIdentifier('foreigners')}`,
          extra: (await relationExists(extraName))
            ? `${quoteIdentifier(schema)}.${quoteIdentifier('foreigner_extra_information')}`
            : null,
          presence: (await relationExists(presenceName))
            ? `${quoteIdentifier('api_internal')}.${quoteIdentifier('currently_present_foreigners')}`
            : null,
        }
      }

      const error = new Error(
        'Foreigners table was not found in ENTITY or public, or it is missing Foreigner_ID, First_Name or Last_Name.',
      )
      error.status = 503
      throw error
    })().catch((error) => {
      tableMetadataPromise = undefined
      throw error
    })
  }

  return tableMetadataPromise
}

function presenceExpression(table) {
  return `EXISTS (SELECT 1 FROM ${table.presence} AS p WHERE p.${quoteIdentifier('foreigner_id')} = t.${quoteIdentifier('foreigner_id')})`
}

function fromClause(table) {
  const join = table.extra
    ? ` LEFT JOIN ${table.extra} AS e ON e.${quoteIdentifier('foreigner_id')} = t.${quoteIdentifier('foreigner_id')}`
    : ''
  return `FROM ${table.qualifiedName} AS t${join}`
}

function getAvailableFields(table) {
  const fields = Object.fromEntries(
    Object.entries(COLUMN_MAP)
      .filter(([key, column]) => key === 'foreignerId' || table.columns.has(column))
      .map(([key]) => [key, true]),
  )
  if (table.extra) EXTRA_FIELDS.forEach((key) => { fields[key] = true })
  if (table.presence) fields.isPresent = true
  return fields
}

function getRequiredFields(table) {
  return Object.entries(COLUMN_MAP)
    .filter(([, column]) => table.requiredColumns.has(column))
    .map(([key]) => key)
}

function buildSelectList(table) {
  const parts = Object.entries(COLUMN_MAP)
    .filter(([, column]) => table.columns.has(column))
    .map(([key, column]) => `t.${quoteIdentifier(column)} AS ${quoteIdentifier(key)}`)
  if (table.extra) {
    for (const [key, column] of Object.entries(EXTRA_COLUMN_MAP)) {
      parts.push(`e.${quoteIdentifier(column)} AS ${quoteIdentifier(key)}`)
    }
  }
  if (table.presence) parts.push(`${presenceExpression(table)} AS ${quoteIdentifier('isPresent')}`)
  return parts.join(', ')
}

function mapRow(row) {
  return {
    foreignerId: String(row.foreignerId),
    firstName: row.firstName,
    lastName: row.lastName,
    dateOfBirth: row.dateOfBirth,
    nationality: row.nationality,
    gender: row.gender,
    foreignNationalId: row.foreignNationalId ?? null,
    maritalStatus: row.maritalStatus ?? null,
    isPresent: row.isPresent ?? null,
  }
}

function assertSupportedPayload(table, payload) {
  const unsupported = Object.keys(payload).filter((key) => {
    if (EXTRA_FIELDS.includes(key)) return !table.extra
    const column = COLUMN_MAP[key]
    return !column || !table.columns.has(column)
  })
  if (unsupported.length) {
    const error = new Error(`The active database schema does not support: ${unsupported.join(', ')}.`)
    error.status = 400
    throw error
  }
}

function buildConditions({ search, nationality, gender, isPresent }, table, values) {
  const conditions = []

  if (search) {
    const pattern = `%${search}%`
    const searchParts = ['first_name', 'last_name', 'nationality']
      .filter((column) => table.columns.has(column))
      .map((column) => {
        values.push(pattern)
        return `t.${quoteIdentifier(column)} ILIKE $${values.length}`
      })
    if (table.extra) {
      values.push(pattern)
      searchParts.push(`e.${quoteIdentifier('foreign_national_id')} ILIKE $${values.length}`)
    }
    values.push(pattern)
    searchParts.push(`CAST(t.${quoteIdentifier('foreigner_id')} AS TEXT) ILIKE $${values.length}`)
    conditions.push(`(${searchParts.join(' OR ')})`)
  }

  if (nationality) {
    if (!table.columns.has('nationality')) {
      const error = new Error('Nationality filtering is not supported by the active database schema.')
      error.status = 400
      throw error
    }
    values.push(nationality)
    conditions.push(`t.${quoteIdentifier('nationality')} = $${values.length}`)
  }

  if (gender) {
    if (!table.columns.has('gender')) {
      const error = new Error('Gender filtering is not supported by the active database schema.')
      error.status = 400
      throw error
    }
    values.push(gender)
    conditions.push(`t.${quoteIdentifier('gender')} = $${values.length}`)
  }

  if (typeof isPresent === 'boolean') {
    if (!table.presence) {
      const error = new Error('Presence filtering is not supported by the active database schema.')
      error.status = 400
      throw error
    }
    values.push(isPresent)
    conditions.push(`${presenceExpression(table)} = $${values.length}`)
  }

  return conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''
}

async function listForeigners(options) {
  const table = await getForeignersTable()
  const values = []
  const whereClause = buildConditions(options, table, values)
  const countResult = await pool.query(
    `SELECT COUNT(*)::int AS total ${fromClause(table)} ${whereClause}`,
    values,
  )

  const limit = options.limit
  const offset = (options.page - 1) * limit
  const listValues = [...values, limit, offset]
  const listResult = await pool.query(
    `SELECT ${buildSelectList(table)}
       ${fromClause(table)}
       ${whereClause}
      ORDER BY t.${quoteIdentifier('foreigner_id')} DESC
      LIMIT $${listValues.length - 1}
      OFFSET $${listValues.length}`,
    listValues,
  )

  const total = countResult.rows[0].total
  return {
    items: listResult.rows.map(mapRow),
    fields: getAvailableFields(table),
    requiredFields: getRequiredFields(table),
    schema: table.schema,
    pagination: {
      page: options.page,
      limit,
      total,
      totalPages: Math.max(1, Math.ceil(total / limit)),
    },
  }
}

async function getForeignerById(foreignerId) {
  const table = await getForeignersTable()
  const result = await pool.query(
    `SELECT ${buildSelectList(table)}
       ${fromClause(table)}
      WHERE t.${quoteIdentifier('foreigner_id')} = $1
      LIMIT 1`,
    [foreignerId],
  )
  return result.rows[0] ? mapRow(result.rows[0]) : null
}

function splitPayload(payload) {
  const main = Object.entries(payload).filter(([key]) => WRITABLE_FIELDS.includes(key))
  const extra = Object.entries(payload).filter(([key]) => EXTRA_FIELDS.includes(key))
  return { main, extra }
}

// Upserts only the supplied extra fields; removes the row when nothing is left in it.
async function saveExtraInformation(client, table, foreignerId, extraEntries) {
  if (!table.extra || !extraEntries.length) return
  const columns = extraEntries.map(([key]) => quoteIdentifier(EXTRA_COLUMN_MAP[key]))
  const values = extraEntries.map(([, value]) => value)
  await client.query(
    `INSERT INTO ${table.extra} (${quoteIdentifier('foreigner_id')}, ${columns.join(', ')})
     VALUES ($1, ${values.map((_, index) => `$${index + 2}`).join(', ')})
     ON CONFLICT (${quoteIdentifier('foreigner_id')})
     DO UPDATE SET ${columns.map((column) => `${column} = EXCLUDED.${column}`).join(', ')}`,
    [foreignerId, ...values],
  )
  await client.query(
    `DELETE FROM ${table.extra}
      WHERE ${quoteIdentifier('foreigner_id')} = $1
        AND ${quoteIdentifier('foreign_national_id')} IS NULL
        AND ${quoteIdentifier('marital_status')} IS NULL`,
    [foreignerId],
  )
}

async function withTransaction(callback) {
  const client = await pool.connect()
  try {
    await client.query('BEGIN')
    await applyStaffContext(client)
    const result = await callback(client)
    await client.query('COMMIT')
    return result
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {})
    throw error
  } finally {
    client.release()
  }
}


function duplicateValuesFromPayload(payload) {
  return {
    firstName: payload.firstName ?? null,
    lastName: payload.lastName ?? null,
    dateOfBirth: payload.dateOfBirth ?? null,
    nationality: payload.nationality ?? null,
    gender: payload.gender ?? null,
    foreignNationalId: payload.foreignNationalId ?? null,
    maritalStatus: payload.maritalStatus ?? null,
  }
}

function duplicatePredicate(table, values, startIndex = 1) {
  const clauses = []
  const parameters = []
  for (const [field, column] of Object.entries(COLUMN_MAP)) {
    if (field === 'foreignerId' || !table.columns.has(column)) continue
    parameters.push(values[field] ?? null)
    clauses.push(`t.${quoteIdentifier(column)} IS NOT DISTINCT FROM $${startIndex + parameters.length - 1}`)
  }
  if (table.extra) {
    for (const [field, column] of Object.entries(EXTRA_COLUMN_MAP)) {
      parameters.push(values[field] ?? null)
      clauses.push(`e.${quoteIdentifier(column)} IS NOT DISTINCT FROM $${startIndex + parameters.length - 1}`)
    }
  }
  return { clauses, parameters }
}

async function lockDuplicateCandidate(client, values) {
  // Serializes identical candidate checks without adding database objects or schema changes.
  await client.query(
    'SELECT pg_advisory_xact_lock(hashtextextended($1::text, 0))',
    [JSON.stringify(values)],
  )
}

async function assertNoExactDuplicate(client, table, values, excludeForeignerId = null) {
  const predicate = duplicatePredicate(table, values)
  const exclusion = excludeForeignerId === null
    ? ''
    : ` AND t.${quoteIdentifier('foreigner_id')} <> $${predicate.parameters.length + 1}`
  const parameters = excludeForeignerId === null
    ? predicate.parameters
    : [...predicate.parameters, excludeForeignerId]
  const result = await client.query(
    `SELECT t.${quoteIdentifier('foreigner_id')}
       ${fromClause(table)}
      WHERE ${predicate.clauses.join(' AND ')}${exclusion}
      LIMIT 1`,
    parameters,
  )
  if (result.rowCount) {
    const error = new Error('An identical foreign national record already exists. Records with different or missing attribute values are not treated as duplicates.')
    error.status = 409
    error.code = 'DUPLICATE_FOREIGNER'
    throw error
  }
}

async function insertForeigner(payload) {
  payload = await normalizeForeignerNames(payload)

  const table = await getForeignersTable()
  assertSupportedPayload(table, payload)

  const requiredFields = getRequiredFields(table)
  const missingRequired = requiredFields.filter((field) => {
    const value = payload[field]
    return value === undefined || value === null || value === ''
  })
  if (missingRequired.length) {
    const error = new Error(`Required fields are missing for the active database schema: ${missingRequired.join(', ')}.`)
    error.status = 400
    throw error
  }

  const { main, extra } = splitPayload(payload)
  const foreignerId = await withTransaction(async (client) => {
    const duplicateValues = duplicateValuesFromPayload(payload)
    await lockDuplicateCandidate(client, duplicateValues)
    await assertNoExactDuplicate(client, table, duplicateValues)
    const columns = main.map(([key]) => quoteIdentifier(COLUMN_MAP[key]))
    const placeholders = main.map((_, index) => `$${index + 1}`)
    const inserted = await client.query(
      `INSERT INTO ${table.qualifiedName} (${columns.join(', ')})
       VALUES (${placeholders.join(', ')})
       RETURNING ${quoteIdentifier('foreigner_id')}`,
      main.map(([, value]) => value),
    )
    const id = String(inserted.rows[0].foreigner_id)
    await saveExtraInformation(client, table, id, extra)
    return id
  })
  return getForeignerById(foreignerId)
}

async function updateForeigner(foreignerId, payload) {
  payload = await normalizeForeignerNames(payload)
  
  const table = await getForeignersTable()
  assertSupportedPayload(table, payload)

  const requiredFields = getRequiredFields(table)
  const explicitlyClearedRequired = requiredFields.filter((field) =>
    Object.prototype.hasOwnProperty.call(payload, field)
    && (payload[field] === null || payload[field] === '' || payload[field] === undefined),
  )
  if (explicitlyClearedRequired.length) {
    const error = new Error(`Required fields cannot be cleared: ${explicitlyClearedRequired.join(', ')}.`)
    error.status = 400
    throw error
  }

  const { main, extra } = splitPayload(payload)
  if (!main.length && !extra.length) {
    const error = new Error('At least one editable field is required.')
    error.status = 400
    throw error
  }

  const found = await withTransaction(async (client) => {
    const id = quoteIdentifier('foreigner_id')
    const currentResult = await client.query(
      `SELECT ${buildSelectList(table)} ${fromClause(table)} WHERE t.${id} = $1 FOR UPDATE OF t`,
      [foreignerId],
    )
    if (!currentResult.rowCount) return false
    const current = mapRow(currentResult.rows[0])
    const duplicateValues = duplicateValuesFromPayload({ ...current, ...payload })
    await lockDuplicateCandidate(client, duplicateValues)
    await assertNoExactDuplicate(client, table, duplicateValues, foreignerId)
    const result = main.length
      ? await client.query(
        `UPDATE ${table.qualifiedName}
            SET ${main.map(([key], index) => `${quoteIdentifier(COLUMN_MAP[key])} = $${index + 1}`).join(', ')}
          WHERE ${id} = $${main.length + 1}
          RETURNING ${id}`,
        [...main.map(([, value]) => value), foreignerId],
      )
      : await client.query(`SELECT ${id} FROM ${table.qualifiedName} WHERE ${id} = $1 FOR UPDATE`, [foreignerId])
    if (!result.rowCount) return false
    await saveExtraInformation(client, table, foreignerId, extra)
    return true
  })
  return found ? getForeignerById(foreignerId) : null
}

async function processCitizenship(foreignerId) {
  await pool.query('CALL API_INTERNAL.Process_Citizenship_Transition($1, TRUE)', [foreignerId])
}

module.exports = {
  getForeignersTable,
  getAvailableFields,
  getRequiredFields,
  listForeigners,
  getForeignerById,
  insertForeigner,
  updateForeigner,
  processCitizenship,
}
