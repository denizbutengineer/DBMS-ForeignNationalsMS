const { pool } = require('../config/db')
const { validateOperationalPayload } = require('../utils/operationalValidation')
const { applyStaffContext } = require('../utils/staffContext')

const SCHEMA_CANDIDATES = ['entity', 'public']
const RESOURCE_DEFINITIONS = {
  documents: {
    table: 'travel_documents', id: 'document_id', relation: 'has_travel_document', relationSource: 'document_id', relationTarget: 'foreigner_id',
    fields: {
      documentId: 'document_id', serialNumber: 'serial_number', documentType: 'document_type', issuedDate: 'issued_date',
      expirationDate: 'expiration_date', issuedCountry: 'issued_country', documentStatus: 'document_status',
      foreignerId: 'foreigner_id',
    }, required: ['foreignerId', 'serialNumber', 'documentType'], search: ['serial_number', 'document_type', 'issued_country'],
  },
  travel: {
    table: 'travel_records', id: 'travel_record_id', relation: 'has_travel_record', relationSource: 'travel_record_id', relationTarget: 'foreigner_id',
    documentRelation: 'used_in_travel', documentRelationSource: 'travel_record_id', documentRelationTarget: 'document_id',
    fields: {
      travelRecordId: 'travel_record_id', entryDateTime: 'entry_date_time', enteredBorderLine: 'entered_border_line', exitDateTime: 'exit_date_time',
      exitBorderLine: 'exit_border_line', foreignerId: 'foreigner_id', usedDocumentId: 'used_document_id',
    }, required: ['foreignerId', 'entryDateTime', 'enteredBorderLine'], search: ['entered_border_line', 'exit_border_line'],
  },
  permits: {
    table: 'visas_and_permits', id: 'visa_permit_id', relation: 'has_visa_or_permit', relationSource: 'visa_permit_id', relationTarget: 'foreigner_id',
    typeRelation: 'categorized', typeRelationSource: 'visa_permit_id', typeRelationTarget: 'type_name',
    fields: { visaPermitId: 'visa_permit_id', validFrom: 'valid_from', validUntil: 'valid_until', permitStatus: 'permit_status', foreignerId: 'foreigner_id', permitType: 'permit_type' },
    required: ['foreignerId', 'validFrom'], search: ['permit_status'],
  },
  restrictions: {
    table: 'restrictions', id: 'restriction_decision_no', relation: 'subjected_to', relationSource: 'restriction_decision_no', relationTarget: 'foreigner_id',
    fields: { restrictionDecisionNo: 'restriction_decision_no', restrictionCode: 'restriction_code', reason: 'reason', imposedDate: 'imposed_date', expiryDate: 'expiry_date', foreignerId: 'foreigner_id' },
    required: ['foreignerId', 'restrictionDecisionNo', 'restrictionCode', 'imposedDate'], search: ['restriction_code', 'reason'],
  },
  residency: {
    table: 'residencies', id: 'valid_from', compositeId: 'foreigner_id',
    fields: { foreignerId: 'foreigner_id', validFrom: 'valid_from', address: 'address', district: 'district', province: 'province', postalCode: 'postal_code', residencyValidUntil: 'residency_valid_until' },
    required: ['foreignerId', 'validFrom', 'address'], search: ['address', 'district', 'province', 'postal_code'],
  },
}

const metadataCache = new Map()
function q(identifier) { return `"${String(identifier).replace(/"/g, '""')}"` }
function badRequest(message) { const error = new Error(message); error.status = 400; return error }

function getSchemaCandidates() {
  const configured = String(process.env.FNMS_ENTITY_SCHEMA || '').trim().toLowerCase()
  if (!configured) return SCHEMA_CANDIDATES
  if (!SCHEMA_CANDIDATES.includes(configured)) throw new Error('FNMS_ENTITY_SCHEMA must be entity or public.')
  return [configured]
}

async function tableInfo(schema, table) {
  const result = await pool.query(
    `SELECT column_name, is_nullable, column_default, is_identity
       FROM information_schema.columns
      WHERE table_schema = $1 AND table_name = $2
      ORDER BY ordinal_position`,
    [schema, table],
  )
  if (!result.rows.length) return null
  return {
    schema, table, columns: new Set(result.rows.map((row) => row.column_name)),
    required: new Set(result.rows.filter((row) => row.is_nullable === 'NO' && row.column_default === null && row.is_identity !== 'YES').map((row) => row.column_name)),
    qualified: `${q(schema)}.${q(table)}`,
  }
}

async function getMetadata(key, force = false) {
  if (force) metadataCache.delete(key)
  if (metadataCache.has(key)) return metadataCache.get(key)
  const definition = RESOURCE_DEFINITIONS[key]
  if (!definition) throw badRequest('Unknown resource.')
  const promise = (async () => {
    const schemas = getSchemaCandidates()
    for (const schema of schemas) {
      const table = await tableInfo(schema, definition.table)
      if (!table || !table.columns.has(definition.id)) continue
      let relation = null
      let documentRelation = null
      let typeRelation = null
      if (schema === 'entity') {
        if (definition.relation) relation = await tableInfo('relation', definition.relation)
        if (definition.documentRelation) documentRelation = await tableInfo('relation', definition.documentRelation)
        if (definition.typeRelation) typeRelation = await tableInfo('relation', definition.typeRelation)
        if (definition.relation && !relation) continue
      }
      return { ...table, definition, relation, documentRelation, typeRelation }
    }
    const error = new Error(`Table ${definition.table} was not found in the configured ENTITY/public schema.`)
    error.status = 503
    throw error
  })().catch((error) => { metadataCache.delete(key); throw error })
  metadataCache.set(key, promise)
  return promise
}

function relationJoin(meta, alias = 'r') {
  if (meta.columns.has('foreigner_id')) return ''
  if (!meta.relation) return ''
  return ` LEFT JOIN ${meta.relation.qualified} ${alias} ON ${alias}.${q(meta.definition.relationSource)} = t.${q(meta.definition.id)}`
}

function selectExpression(meta, field, alias = 'r') {
  const column = meta.definition.fields[field]
  if (!column) return null
  if (meta.columns.has(column)) return `t.${q(column)} AS ${q(field)}`
  if (field === 'foreignerId' && meta.relation?.columns.has(meta.definition.relationTarget)) return `${alias}.${q(meta.definition.relationTarget)} AS ${q(field)}`
  if (field === 'usedDocumentId' && meta.documentRelation?.columns.has(meta.definition.documentRelationTarget)) return `dr.${q(meta.definition.documentRelationTarget)} AS ${q(field)}`
  if (field === 'permitType' && meta.typeRelation?.columns.has(meta.definition.typeRelationTarget)) return `tr.${q(meta.definition.typeRelationTarget)} AS ${q(field)}`
  return null
}

function joins(meta) {
  let sql = relationJoin(meta)
  if (meta.documentRelation) sql += ` LEFT JOIN ${meta.documentRelation.qualified} dr ON dr.${q(meta.definition.documentRelationSource)} = t.${q(meta.definition.id)}`
  if (meta.typeRelation) sql += ` LEFT JOIN ${meta.typeRelation.qualified} tr ON tr.${q(meta.definition.typeRelationSource)} = t.${q(meta.definition.id)}`
  return sql
}

function selectedFields(meta) {
  return Object.keys(meta.definition.fields).map((field) => selectExpression(meta, field)).filter(Boolean)
}

function safeOptions(query = {}) {
  const page = Math.max(1, Math.min(100000, Number.parseInt(query.page, 10) || 1))
  const limit = Math.max(1, Math.min(100, Number.parseInt(query.limit, 10) || 10))
  return { page, limit, search: String(query.search || '').trim().slice(0, 100), status: String(query.status || '').trim().slice(0, 50), foreignerId: String(query.foreignerId || '').trim() }
}

async function listResource(key, rawOptions = {}) {
  const meta = await getMetadata(key)
  const options = safeOptions(rawOptions)
  const values = []
  const conditions = []
  const searchColumns = meta.definition.search.filter((column) => meta.columns.has(column))
  if (options.search && searchColumns.length) {
    const parts = searchColumns.map((column) => { values.push(`%${options.search}%`); return `t.${q(column)} ILIKE $${values.length}` })
    parts.push(`CAST(t.${q(meta.definition.id)} AS TEXT) ILIKE $${values.push(`%${options.search}%`)}`)
    conditions.push(`(${parts.join(' OR ')})`)
  }
  if (options.status) {
    const statusColumn = meta.columns.has('document_status') ? 'document_status' : meta.columns.has('permit_status') ? 'permit_status' : null
    if (statusColumn) { values.push(options.status); conditions.push(`t.${q(statusColumn)} = $${values.length}`) }
  }
  if (options.foreignerId) {
    if (meta.columns.has('foreigner_id')) { values.push(options.foreignerId); conditions.push(`t.${q('foreigner_id')} = $${values.length}`) }
    else if (meta.relation) { values.push(options.foreignerId); conditions.push(`r.${q(meta.definition.relationTarget)} = $${values.length}`) }
    else throw badRequest('Foreigner filtering is not supported by this schema.')
  }
  const where = conditions.length ? `WHERE ${conditions.join(' AND ')}` : ''
  const from = `FROM ${meta.qualified} t${joins(meta)}`
  const count = await pool.query(`SELECT COUNT(*)::int AS total ${from} ${where}`, values)
  const selected = selectedFields(meta)
  if (!selected.length) throw new Error(`No supported fields found for ${key}.`)
  const listValues = [...values, options.limit, (options.page - 1) * options.limit]
  const rows = await pool.query(
    `SELECT ${selected.join(', ')} ${from} ${where}
      ORDER BY t.${q(meta.definition.id)} DESC
      LIMIT $${listValues.length - 1} OFFSET $${listValues.length}`,
    listValues,
  )
  const total = count.rows[0].total
  return { items: rows.rows, fields: Object.keys(meta.definition.fields).filter((field) => Boolean(selectExpression(meta, field))), schema: meta.schema, pagination: { page: options.page, limit: options.limit, total, totalPages: Math.max(1, Math.ceil(total / options.limit)) } }
}

async function getResource(key, id, secondaryId) {
  const meta = await getMetadata(key)
  const values = []
  const conditions = []
  if (key === 'residency') {
    if (!/^\d+$/.test(String(id)) || !secondaryId) throw badRequest('A valid Foreigner ID and Valid From date are required.')
    values.push(id, secondaryId)
    conditions.push(`t.${q('foreigner_id')} = $1`, `t.${q('valid_from')} = $2`)
  } else {
    if (!/^\d+$/.test(String(id)) || id === '0') throw badRequest('A valid record ID is required.')
    values.push(id)
    conditions.push(`t.${q(meta.definition.id)} = $1`)
  }
  const selected = selectedFields(meta)
  const result = await pool.query(`SELECT ${selected.join(', ')} FROM ${meta.qualified} t${joins(meta)} WHERE ${conditions.join(' AND ')} LIMIT 1`, values)
  return result.rows[0] || null
}


async function upsertRelation(client, relation, sourceColumn, sourceId, targetColumn, targetValue) {
  if (!relation || targetValue === undefined) return
  if (targetValue === null || targetValue === '') {
    await client.query(`DELETE FROM ${relation.qualified} WHERE ${q(sourceColumn)} = $1`, [sourceId])
    return
  }
  await client.query(
    `INSERT INTO ${relation.qualified} (${q(sourceColumn)}, ${q(targetColumn)}) VALUES ($1, $2)
     ON CONFLICT (${q(sourceColumn)}) DO UPDATE SET ${q(targetColumn)} = EXCLUDED.${q(targetColumn)}`,
    [sourceId, targetValue],
  )
}

async function createResource(key, payload) {
  const meta = await getMetadata(key)
  const client = await pool.connect()
  try {
    await client.query('BEGIN')
    await applyStaffContext(client)
    const direct = Object.entries(payload).filter(([field]) => meta.definition.fields[field] && meta.columns.has(meta.definition.fields[field]))
    const suppliedColumns = new Set(direct.map(([field]) => meta.definition.fields[field]))
    const missingColumns = [...meta.required].filter((column) => !suppliedColumns.has(column))
    if (missingColumns.length) throw badRequest(`Missing required database fields for ${key}: ${missingColumns.join(', ')}.`)
    const cols = direct.map(([field]) => q(meta.definition.fields[field]))
    const vals = direct.map(([, value]) => value)
    if (!cols.length) throw badRequest('No fields from this request are supported by the active database schema.')
    const placeholders = vals.map((_, index) => `$${index + 1}`)
    const inserted = await client.query(
      `INSERT INTO ${meta.qualified} (${cols.join(', ')}) VALUES (${placeholders.join(', ')}) RETURNING ${q(meta.definition.id)}`,
      vals,
    )
    const id = inserted.rows[0][meta.definition.id]
    if (payload.foreignerId !== undefined && !meta.columns.has('foreigner_id') && meta.relation) {
      await upsertRelation(client, meta.relation, meta.definition.relationSource, id, meta.definition.relationTarget, payload.foreignerId)
    }
    if (key === 'travel' && payload.usedDocumentId && meta.documentRelation) {
      await upsertRelation(client, meta.documentRelation, meta.definition.documentRelationSource, id, meta.definition.documentRelationTarget, payload.usedDocumentId)
    }
    if (key === 'permits' && payload.permitType && meta.typeRelation) {
      await upsertRelation(client, meta.typeRelation, meta.definition.typeRelationSource, id, meta.definition.typeRelationTarget, payload.permitType)
    }
    await client.query('COMMIT')
    return await getResource(key, key === 'residency' ? payload.foreignerId : id, key === 'residency' ? payload.validFrom : undefined)
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {})
    throw error
  } finally { client.release() }
}

async function updateResource(key, id, secondaryId, payload) {
  const meta = await getMetadata(key)
  const client = await pool.connect()
  try {
    await client.query('BEGIN')
    await applyStaffContext(client)
    const direct = Object.entries(payload).filter(([field]) => meta.definition.fields[field] && meta.columns.has(meta.definition.fields[field]) && !(key === 'residency' && ['foreignerId', 'validFrom'].includes(field)) && !(key === 'restrictions' && field === 'restrictionDecisionNo'))
    if (key === 'residency') {
      if (!/^\d+$/.test(String(id)) || !secondaryId) throw badRequest('A valid Foreigner ID and Valid From date are required.')
    } else if (!/^\d+$/.test(String(id)) || id === '0') throw badRequest('A valid record ID is required.')
    if (direct.length) {
      const assignments = direct.map(([field], index) => `${q(meta.definition.fields[field])} = $${index + 1}`)
      const values = direct.map(([, value]) => value)
      if (key === 'residency') values.push(id, secondaryId)
      else values.push(id)
      const where = key === 'residency'
        ? `${q('foreigner_id')} = $${values.length - 1} AND ${q('valid_from')} = $${values.length}`
        : `${q(meta.definition.id)} = $${values.length}`
      const updated = await client.query(`UPDATE ${meta.qualified} SET ${assignments.join(', ')} WHERE ${where} RETURNING ${q(meta.definition.id)}`, values)
      if (!updated.rowCount) { const error = new Error('Record not found.'); error.status = 404; throw error }
    }
    const hasRelationUpdate = (payload.foreignerId !== undefined && !meta.columns.has('foreigner_id') && Boolean(meta.relation))
      || (key === 'travel' && payload.usedDocumentId !== undefined && Boolean(meta.documentRelation))
      || (key === 'permits' && payload.permitType !== undefined && Boolean(meta.typeRelation))
    if (!direct.length && !hasRelationUpdate) throw badRequest('No supplied fields can be updated in the active database schema.')
    if (payload.foreignerId !== undefined && !meta.columns.has('foreigner_id') && meta.relation) {
      await upsertRelation(client, meta.relation, meta.definition.relationSource, id, meta.definition.relationTarget, payload.foreignerId)
    }
    if (key === 'travel' && payload.usedDocumentId !== undefined && meta.documentRelation) {
      await upsertRelation(client, meta.documentRelation, meta.definition.documentRelationSource, id, meta.definition.documentRelationTarget, payload.usedDocumentId)
    }
    if (key === 'permits' && payload.permitType !== undefined && meta.typeRelation) {
      await upsertRelation(client, meta.typeRelation, meta.definition.typeRelationSource, id, meta.definition.typeRelationTarget, payload.permitType)
    }
    await client.query('COMMIT')
    return await getResource(key, id, key === 'residency' ? secondaryId : undefined)
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {})
    throw error
  } finally { client.release() }
}

async function listPermitTypes() {
  const schemas = getSchemaCandidates()
  for (const schema of schemas) {
    const table = await tableInfo(schema, 'permit_types')
    if (!table || !table.columns.has('type_name')) continue
    const columns = ['type_name', 'category', 'max_allowed_days'].filter((column) => table.columns.has(column))
    const result = await pool.query(`SELECT ${columns.map(q).join(', ')} FROM ${table.qualified} ORDER BY ${q('type_name')}`)
    return result.rows
  }
  return []
}

// B.10-B.13 remove the relation rows together with the entity row.
const DELETE_PROCEDURES = {
  documents: 'CALL API_INTERNAL.Delete_Travel_Document($1)',
  permits: 'CALL API_INTERNAL.Delete_Visa_Permit($1)',
  restrictions: 'CALL API_INTERNAL.Delete_Restriction($1)',
  residency: 'CALL API_INTERNAL.Delete_Residency($1, $2)',
}

async function deleteResource(key, id, secondaryId) {
  const statement = DELETE_PROCEDURES[key]
  if (!statement) throw badRequest('This record type cannot be deleted.')
  if (!/^\d+$/.test(String(id)) || /^0+$/.test(String(id))) throw badRequest('A valid record ID is required.')
  if (key === 'residency') {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(String(secondaryId))) throw badRequest('Valid From must use YYYY-MM-DD format.')
    await pool.query(statement, [id, secondaryId])
    return
  }
  await pool.query(statement, [id])
}

module.exports = { RESOURCE_DEFINITIONS, DELETE_PROCEDURES, getMetadata, safeOptions, listResource, getResource, validatePayload: validateOperationalPayload, createResource, updateResource, deleteResource, listPermitTypes }
