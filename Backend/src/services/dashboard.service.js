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
  const documentConditions = []
  if (documents?.columns.has('document_status')) documentConditions.push(`document_status = 'Valid'`)
  if (documents?.columns.has('expiration_date')) documentConditions.push(`(expiration_date IS NULL OR expiration_date >= CURRENT_DATE)`)
  const restrictionConditions = []
  if (restrictions?.columns.has('imposed_date')) restrictionConditions.push(`imposed_date <= CURRENT_DATE`)
  if (restrictions?.columns.has('expiry_date')) restrictionConditions.push(`(expiry_date IS NULL OR expiry_date >= CURRENT_DATE)`)

  const [foreignNationalCount, validDocumentCount, todayEntryCount, todayExitCount, activeRestrictionCount] = await Promise.all([
    countRows(foreigners),
    documents ? countRows(documents, documentConditions.length ? `WHERE ${documentConditions.join(' AND ')}` : '') : null,
    travel?.columns.has('entry_date_time') ? countRows(travel, `WHERE entry_date_time::date = CURRENT_DATE`) : Promise.resolve(null),
    travel?.columns.has('exit_date_time') ? countRows(travel, `WHERE exit_date_time::date = CURRENT_DATE`) : Promise.resolve(null),
    restrictions ? countRows(restrictions, restrictionConditions.length ? `WHERE ${restrictionConditions.join(' AND ')}` : '') : null,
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
