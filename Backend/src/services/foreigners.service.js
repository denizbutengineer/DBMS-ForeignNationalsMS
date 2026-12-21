const { pool } = require('../config/db')

const DEFAULT_SCHEMA_CANDIDATES = ['entity', 'public']
const COLUMN_MAP = {
  foreignerId: 'foreigner_id',
  firstName: 'first_name',
  lastName: 'last_name',
  dateOfBirth: 'date_of_birth',
  nationality: 'nationality',
  gender: 'gender',
  foreignNationalId: 'foreign_national_id',
  maritalStatus: 'marital_status',
  isPresent: 'is_present',
}
const WRITABLE_FIELDS = [
  'firstName',
  'lastName',
  'dateOfBirth',
  'nationality',
  'gender',
  'foreignNationalId',
  'maritalStatus',
  'isPresent',
]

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

        return {
          schema,
          table: 'foreigners',
          columns,
          requiredColumns: requiredBySchema.get(schema) || new Set(),
          qualifiedName: `${quoteIdentifier(schema)}.${quoteIdentifier('foreigners')}`,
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

function getAvailableFields(table) {
  return Object.fromEntries(
    Object.entries(COLUMN_MAP)
      .filter(([key, column]) => key === 'foreignerId' || table.columns.has(column))
      .map(([key]) => [key, true]),
  )
}

function getRequiredFields(table) {
  return Object.entries(COLUMN_MAP)
    .filter(([, column]) => table.requiredColumns.has(column))
    .map(([key]) => key)
}

function buildSelectList(table) {
  return Object.entries(COLUMN_MAP)
    .filter(([, column]) => table.columns.has(column))
    .map(([key, column]) => `${quoteIdentifier(column)} AS ${quoteIdentifier(key === 'foreignerId' ? 'foreignerId' : key)}`)
    .join(', ')
}

function mapRow(row) {
  return {
    foreignerId: String(row.foreignerId),
    firstName: row.firstName,
    lastName: row.lastName,
    dateOfBirth: row.dateOfBirth,
    nationality: row.nationality,
    gender: row.gender,
    foreignNationalId: row.foreignNationalId,
    maritalStatus: row.maritalStatus,
    isPresent: row.isPresent,
  }
}

function assertSupportedPayload(table, payload) {
  const unsupported = Object.keys(payload).filter((key) => {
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
    const searchableColumns = ['first_name', 'last_name', 'nationality', 'foreign_national_id']
      .filter((column) => table.columns.has(column))
    const pattern = `%${search}%`
    const searchParts = searchableColumns.map((column) => {
      values.push(pattern)
      return `${quoteIdentifier(column)} ILIKE $${values.length}`
    })
    values.push(pattern)
    searchParts.push(`CAST(${quoteIdentifier('foreigner_id')} AS TEXT) ILIKE $${values.length}`)
    conditions.push(`(${searchParts.join(' OR ')})`)
  }

  if (nationality) {
    if (!table.columns.has('nationality')) {
      const error = new Error('Nationality filtering is not supported by the active database schema.')
      error.status = 400
      throw error
    }
    values.push(nationality)
    conditions.push(`${quoteIdentifier('nationality')} = $${values.length}`)
  }

  if (gender) {
    if (!table.columns.has('gender')) {
      const error = new Error('Gender filtering is not supported by the active database schema.')
      error.status = 400
      throw error
    }
    values.push(gender)
    conditions.push(`${quoteIdentifier('gender')} = $${values.length}`)
  }

  if (typeof isPresent === 'boolean') {
    if (!table.columns.has('is_present')) {
      const error = new Error('Presence filtering is not supported by the active database schema.')
      error.status = 400
      throw error
    }
    values.push(isPresent)
    conditions.push(`${quoteIdentifier('is_present')} = $${values.length}`)
  }

  return conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''
}

async function listForeigners(options) {
  const table = await getForeignersTable()
  const values = []
  const whereClause = buildConditions(options, table, values)
  const countResult = await pool.query(
    `SELECT COUNT(*)::int AS total FROM ${table.qualifiedName} ${whereClause}`,
    values,
  )

  const limit = options.limit
  const offset = (options.page - 1) * limit
  const listValues = [...values, limit, offset]
  const listResult = await pool.query(
    `SELECT ${buildSelectList(table)}
       FROM ${table.qualifiedName}
       ${whereClause}
      ORDER BY ${quoteIdentifier('foreigner_id')} DESC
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
       FROM ${table.qualifiedName}
      WHERE ${quoteIdentifier('foreigner_id')} = $1
      LIMIT 1`,
    [foreignerId],
  )
  return result.rows[0] ? mapRow(result.rows[0]) : null
}

async function insertForeigner(payload) {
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

  const entries = Object.entries(payload).filter(([key]) => WRITABLE_FIELDS.includes(key))
  const columns = entries.map(([key]) => quoteIdentifier(COLUMN_MAP[key]))
  const placeholders = entries.map((_, index) => `$${index + 1}`)
  const values = entries.map(([, value]) => value)

  const result = await pool.query(
    `INSERT INTO ${table.qualifiedName} (${columns.join(', ')})
     VALUES (${placeholders.join(', ')})
     RETURNING ${buildSelectList(table)}`,
    values,
  )
  return mapRow(result.rows[0])
}

async function updateForeigner(foreignerId, payload) {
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

  const entries = Object.entries(payload).filter(([key]) => WRITABLE_FIELDS.includes(key))
  if (!entries.length) {
    const error = new Error('At least one editable field is required.')
    error.status = 400
    throw error
  }

  const assignments = entries.map(([key], index) => `${quoteIdentifier(COLUMN_MAP[key])} = $${index + 1}`)
  const values = entries.map(([, value]) => value)
  values.push(foreignerId)

  const result = await pool.query(
    `UPDATE ${table.qualifiedName}
        SET ${assignments.join(', ')}
      WHERE ${quoteIdentifier('foreigner_id')} = $${values.length}
      RETURNING ${buildSelectList(table)}`,
    values,
  )
  return result.rows[0] ? mapRow(result.rows[0]) : null
}

module.exports = {
  getForeignersTable,
  getAvailableFields,
  getRequiredFields,
  listForeigners,
  getForeignerById,
  insertForeigner,
  updateForeigner,
}
