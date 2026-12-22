const { pool } = require('../config/db')
const { runWithoutAudit } = require('../utils/auditContext')

const CANDIDATES = ['app_internal', 'utility', 'public']
// Identical queries by the same officer inside one window are listed once with a repeat count.
const GROUP_WINDOWS = ['none', 'second', 'minute', 'hour']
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

// B.8 allocates the per-officer sequence number under a row lock and stamps the time.
async function recordQuery(staffId, statement) {
  return runWithoutAudit(() => pool.query('CALL APP_INTERNAL.Log_Query($1, $2)', [staffId, statement]))
}

function repeatLabel(count) {
  return count > 1 ? `×${count}` : null
}

async function listQueryLogs({ page = 1, limit = 20, staffId = '', search = '', dateFrom = '', dateTo = '', window = 'minute' } = {}) {
  const table = await findLogTable()
  const values = []
  const conditions = []
  if (staffId) { values.push(staffId); conditions.push(`l.staff_id = $${values.length}`) }
  if (search) { values.push(`%${search}%`); conditions.push(`l.executed_sql_query ILIKE $${values.length}`) }
  if (dateFrom) { values.push(dateFrom); conditions.push(`l.execution_timestamp >= $${values.length}::date`) }
  if (dateTo) { values.push(dateTo); conditions.push(`l.execution_timestamp < ($${values.length}::date + INTERVAL '1 day')`) }
  const where = conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''

  let grouped
  if (window === 'none') {
    grouped = `SELECT l.staff_id, l.executed_sql_query, 1 AS repeat_count,
                      l.query_sequence_no AS first_sequence_no, l.query_sequence_no AS last_sequence_no,
                      l.execution_timestamp AS first_executed_at, l.execution_timestamp AS last_executed_at
                 FROM ${table.qualified} l ${where}`
  } else {
    values.push(window)
    grouped = `SELECT l.staff_id, l.executed_sql_query, COUNT(*)::int AS repeat_count,
                      MIN(l.query_sequence_no) AS first_sequence_no, MAX(l.query_sequence_no) AS last_sequence_no,
                      MIN(l.execution_timestamp) AS first_executed_at, MAX(l.execution_timestamp) AS last_executed_at
                 FROM ${table.qualified} l ${where}
                GROUP BY l.staff_id, l.executed_sql_query, date_trunc($${values.length}, l.execution_timestamp)`
  }

  const count = await pool.query(
    `SELECT COUNT(*)::int AS total, COALESCE(SUM(g.repeat_count), 0)::int AS queries FROM (${grouped}) g`,
    values,
  )
  const queryValues = [...values, limit, (page - 1) * limit]
  const rows = await pool.query(
    `SELECT g.staff_id AS "staffId", g.last_sequence_no AS "sequenceNo", g.first_sequence_no AS "firstSequenceNo",
            g.executed_sql_query AS "query", g.last_executed_at AS "executedAt", g.first_executed_at AS "firstExecutedAt",
            g.repeat_count AS "repeatCount"
       FROM (${grouped}) g
      ORDER BY g.last_executed_at DESC, g.staff_id DESC, g.last_sequence_no DESC
      LIMIT $${queryValues.length - 1} OFFSET $${queryValues.length}`,
    queryValues,
  )
  const { total, queries } = count.rows[0]
  return {
    items: rows.rows.map((row) => ({ ...row, staffId: String(row.staffId), repeatLabel: repeatLabel(row.repeatCount) })),
    window,
    pagination: { page, limit, total, totalQueries: queries, totalPages: Math.max(1, Math.ceil(total / limit)) },
  }
}

module.exports = { GROUP_WINDOWS, findLogTable, recordQuery, listQueryLogs }
