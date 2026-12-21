const { pool } = require('../config/db')
const { runWithoutAudit } = require('../utils/auditContext')

const CANDIDATES = ['app_internal', 'utility', 'public']
function q(value) { return `"${String(value).replace(/"/g, '""')}"` }

async function findLogTable() {
  const result = await pool.query(
    `SELECT table_schema, column_name
       FROM information_schema.columns
      WHERE table_name = 'system_query_logs'
        AND table_schema = ANY($1::text[])
      ORDER BY array_position($1::text[], table_schema), ordinal_position`,
    [CANDIDATES],
  )
  const schemas = new Map()
  for (const row of result.rows) {
    if (!schemas.has(row.table_schema)) schemas.set(row.table_schema, new Set())
    schemas.get(row.table_schema).add(row.column_name)
  }
  for (const schema of CANDIDATES) {
    const columns = schemas.get(schema)
    if (columns && ['staff_id', 'query_sequence_no', 'executed_sql_query', 'execution_timestamp'].every((c) => columns.has(c))) {
      return { schema, qualified: `${q(schema)}.${q('system_query_logs')}` }
    }
  }
  const error = new Error('System_Query_Logs table was not found in APP_INTERNAL, UTILITY or public.')
  error.status = 503
  throw error
}

async function recordQuery(staffId, statement) {
  return runWithoutAudit(async () => {
    const table = await findLogTable()
    const client = await pool.connect()
    try {
      await client.query('BEGIN')
      // Serialize sequence allocation per staff member to prevent duplicate sequence numbers.
      await client.query('SELECT pg_advisory_xact_lock($1::bigint)', [String(staffId)])
      const next = await client.query(
        `SELECT COALESCE(MAX(query_sequence_no), 0) + 1 AS next_sequence
           FROM ${table.qualified} WHERE staff_id = $1`,
        [staffId],
      )
      await client.query(
        `INSERT INTO ${table.qualified}
          (staff_id, query_sequence_no, executed_sql_query, execution_timestamp)
         VALUES ($1, $2, $3, CURRENT_TIMESTAMP)`,
        [staffId, next.rows[0].next_sequence, statement],
      )
      await client.query('COMMIT')
    } catch (error) {
      await client.query('ROLLBACK').catch(() => {})
      throw error
    } finally {
      client.release()
    }
  })
}

async function listQueryLogs({ page = 1, limit = 20, staffId = '', search = '', dateFrom = '', dateTo = '' } = {}) {
  const table = await findLogTable()
  const values = []
  const conditions = []
  if (staffId) { values.push(staffId); conditions.push(`l.staff_id = $${values.length}`) }
  if (search) { values.push(`%${search}%`); conditions.push(`l.executed_sql_query ILIKE $${values.length}`) }
  if (dateFrom) { values.push(dateFrom); conditions.push(`l.execution_timestamp >= $${values.length}::date`) }
  if (dateTo) { values.push(dateTo); conditions.push(`l.execution_timestamp < ($${values.length}::date + INTERVAL '1 day')`) }
  const where = conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''
  const count = await pool.query(`SELECT COUNT(*)::int AS total FROM ${table.qualified} l ${where}`, values)
  const queryValues = [...values, limit, (page - 1) * limit]
  const rows = await pool.query(
    `SELECT l.staff_id AS "staffId", l.query_sequence_no AS "sequenceNo",
            l.executed_sql_query AS "query", l.execution_timestamp AS "executedAt"
       FROM ${table.qualified} l ${where}
      ORDER BY l.execution_timestamp DESC, l.staff_id DESC, l.query_sequence_no DESC
      LIMIT $${queryValues.length - 1} OFFSET $${queryValues.length}`,
    queryValues,
  )
  const total = count.rows[0].total
  return { items: rows.rows, pagination: { page, limit, total, totalPages: Math.max(1, Math.ceil(total / limit)) } }
}

module.exports = { findLogTable, recordQuery, listQueryLogs }
