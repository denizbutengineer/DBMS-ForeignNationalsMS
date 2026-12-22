const { pool } = require('../config/db')
const { withStaffTransaction } = require('../utils/staffContext')

const SCHEMA_CANDIDATES = ['app_internal', 'utility', 'public']
const REQUIRED_COLUMNS = [
  'staff_id',
  'first_name',
  'last_name',
  'department',
  'role',
  'password_hash',
]

let tableMetadataPromise

function quoteIdentifier(identifier) {
  return `"${String(identifier).replace(/"/g, '""')}"`
}

async function getSystemUsersTable(forceRefresh = false) {
  if (forceRefresh) tableMetadataPromise = undefined

  if (!tableMetadataPromise) {
    tableMetadataPromise = (async () => {
      const result = await pool.query(
        `SELECT table_schema, column_name
           FROM information_schema.columns
          WHERE table_name = 'system_users'
            AND table_schema = ANY($1::text[])
          ORDER BY array_position($1::text[], table_schema), ordinal_position`,
        [SCHEMA_CANDIDATES],
      )

      const grouped = new Map()
      for (const row of result.rows) {
        if (!grouped.has(row.table_schema)) grouped.set(row.table_schema, new Set())
        grouped.get(row.table_schema).add(row.column_name)
      }

      for (const schema of SCHEMA_CANDIDATES) {
        const columns = grouped.get(schema)
        if (!columns) continue

        const missing = REQUIRED_COLUMNS.filter((column) => !columns.has(column))
        if (missing.length > 0) continue

        return {
          schema,
          table: 'system_users',
          columns,
          qualifiedName: `${quoteIdentifier(schema)}.${quoteIdentifier('system_users')}`,
        }
      }

      const error = new Error(
        'System_Users table was not found in APP_INTERNAL, UTILITY or public, or its columns do not match the application contract.',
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

function toPublicUser(row) {
  return {
    staffId: String(row.staff_id),
    firstName: row.first_name,
    lastName: row.last_name,
    department: row.department,
    role: row.role,
  }
}

async function findUserForAuthentication(staffId) {
  const table = await getSystemUsersTable()
  const result = await pool.query(
    `SELECT staff_id, first_name, last_name, department, role, password_hash
       FROM ${table.qualifiedName}
      WHERE staff_id = $1
      LIMIT 1`,
    [staffId],
  )
  return result.rows[0] || null
}

async function findPublicUserById(staffId) {
  const table = await getSystemUsersTable()
  const result = await pool.query(
    `SELECT staff_id, first_name, last_name, department, role
       FROM ${table.qualifiedName}
      WHERE staff_id = $1
      LIMIT 1`,
    [staffId],
  )
  return result.rows[0] ? toPublicUser(result.rows[0]) : null
}

async function listSystemUsers({ search = '', role = '', page = 1, limit = 10 }) {
  const table = await getSystemUsersTable()
  const normalizedSearch = search.trim()
  const offset = (page - 1) * limit
  const values = []
  const conditions = []

  if (normalizedSearch) {
    values.push(`%${normalizedSearch}%`)
    const index = values.length
    conditions.push(`(
      first_name ILIKE $${index}
      OR last_name ILIKE $${index}
      OR COALESCE(department, '') ILIKE $${index}
      OR CAST(staff_id AS TEXT) ILIKE $${index}
    )`)
  }

  if (role) {
    values.push(role)
    conditions.push(`role = $${values.length}`)
  }

  const whereClause = conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''
  const countResult = await pool.query(
    `SELECT COUNT(*)::int AS total FROM ${table.qualifiedName} ${whereClause}`,
    values,
  )

  const listValues = [...values, limit, offset]
  const listResult = await pool.query(
    `SELECT staff_id, first_name, last_name, department, role
       FROM ${table.qualifiedName}
       ${whereClause}
      ORDER BY staff_id ASC
      LIMIT $${listValues.length - 1}
      OFFSET $${listValues.length}`,
    listValues,
  )

  return {
    items: listResult.rows.map(toPublicUser),
    pagination: {
      page,
      limit,
      total: countResult.rows[0].total,
      totalPages: Math.max(1, Math.ceil(countResult.rows[0].total / limit)),
    },
  }
}

async function createSystemUser({ firstName, lastName, department, role, passwordHash }) {
  const table = await getSystemUsersTable()
  const result = await withStaffTransaction((client) => client.query(
    `INSERT INTO ${table.qualifiedName}
      (first_name, last_name, department, role, password_hash)
     VALUES ($1, $2, $3, $4, $5)
     RETURNING staff_id, first_name, last_name, department, role`,
    [firstName, lastName, department || null, role, passwordHash],
  ))
  return toPublicUser(result.rows[0])
}

async function updateSystemUser(staffId, { firstName, lastName, department, role }) {
  const table = await getSystemUsersTable()
  const result = await withStaffTransaction((client) => client.query(
    `UPDATE ${table.qualifiedName}
        SET first_name = $1,
            last_name = $2,
            department = $3,
            role = $4
      WHERE staff_id = $5
      RETURNING staff_id, first_name, last_name, department, role`,
    [firstName, lastName, department || null, role, staffId],
  ))
  return result.rows[0] ? toPublicUser(result.rows[0]) : null
}

async function updatePassword(staffId, passwordHash) {
  const table = await getSystemUsersTable()
  const result = await withStaffTransaction((client) => client.query(
    `UPDATE ${table.qualifiedName}
        SET password_hash = $1
      WHERE staff_id = $2
      RETURNING staff_id`,
    [passwordHash, staffId],
  ))
  return result.rowCount > 0
}

async function countAdministrators() {
  const table = await getSystemUsersTable()
  const result = await pool.query(
    `SELECT COUNT(*)::int AS total
       FROM ${table.qualifiedName}
      WHERE role = 'Admin'`,
  )
  return result.rows[0].total
}

module.exports = {
  getSystemUsersTable,
  findUserForAuthentication,
  findPublicUserById,
  listSystemUsers,
  createSystemUser,
  updateSystemUser,
  updatePassword,
  countAdministrators,
}
