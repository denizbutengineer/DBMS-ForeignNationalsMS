const { pool } = require('../config/db')

const SCHEMAS = ['entity', 'public']
function q(value) { return `"${String(value).replace(/"/g, '""')}"` }

async function findTable(tableName) {
  const candidates = process.env.FNMS_ENTITY_SCHEMA
    ? [process.env.FNMS_ENTITY_SCHEMA.toLowerCase()]
    : SCHEMAS
  for (const schema of candidates) {
    if (!SCHEMAS.includes(schema)) continue
    const result = await pool.query(
      `SELECT column_name FROM information_schema.columns WHERE table_schema = $1 AND table_name = $2`,
      [schema, tableName],
    )
    if (result.rows.length) return { schema, qualified: `${q(schema)}.${q(tableName)}`, columns: new Set(result.rows.map((row) => row.column_name)) }
  }
  return null
}

async function countRows(table, where = '') {
  if (!table) return null
  const result = await pool.query(`SELECT COUNT(*)::int AS count FROM ${table.qualified} ${where}`)
  return result.rows[0].count
}

async function getDashboardSummary() {
  const [foreigners, documents, travel, restrictions] = await Promise.all([
    findTable('foreigners'), findTable('travel_documents'), findTable('travel_records'), findTable('restrictions'),
  ])
  const [foreignNationalCount, validDocumentCount, todayEntryCount, todayExitCount, activeRestrictionCount] = await Promise.all([
    countRows(foreigners),
    documents?.columns.has('document_status')
      ? countRows(documents, `WHERE document_status = 'Valid' AND (expiration_date IS NULL OR expiration_date >= CURRENT_DATE)`)
      : countRows(documents),
    travel?.columns.has('entry_date_time') ? countRows(travel, `WHERE entry_date_time::date = CURRENT_DATE`) : Promise.resolve(null),
    travel?.columns.has('exit_date_time') ? countRows(travel, `WHERE exit_date_time::date = CURRENT_DATE`) : Promise.resolve(null),
    restrictions?.columns.has('expiry_date') ? countRows(restrictions, `WHERE imposed_date <= CURRENT_DATE AND (expiry_date IS NULL OR expiry_date >= CURRENT_DATE)`) : countRows(restrictions),
  ])
  return {
    statistics: {
      foreignNationals: foreignNationalCount,
      validTravelDocuments: validDocumentCount,
      todaysBorderMovements: todayEntryCount === null && todayExitCount === null ? null : (todayEntryCount || 0) + (todayExitCount || 0),
      activeRestrictions: activeRestrictionCount,
    },
    availability: {
      foreigners: foreignNationalCount !== null,
      documents: validDocumentCount !== null,
      travelRecords: todayEntryCount !== null || todayExitCount !== null,
      restrictions: activeRestrictionCount !== null,
    },
  }
}

module.exports = { getDashboardSummary }
