import { useEffect, useState } from 'react'
import { createResource, getPermitTypes, listResource, updateResource } from '../../services/operationalService'
import './OperationalPage.css'

const CONFIG = {
  documents: {
    title: 'Travel Documents', description: 'Manage passports and other travel identification documents.',
    columns: [['documentId', 'Document ID'], ['foreignerId', 'Foreigner ID'], ['serialNumber', 'Serial number'], ['documentType', 'Type'], ['expirationDate', 'Expiration'], ['documentStatus', 'Status']],
    fields: [
      ['foreignerId', 'Foreigner ID', 'number', true], ['serialNumber', 'Serial number', 'text', true],
      ['documentType', 'Document type', 'text', true], ['issuedDate', 'Issued date', 'date'],
      ['expirationDate', 'Expiration date', 'date'], ['issuedCountry', 'Issued country', 'text'],
      ['documentStatus', 'Status', 'select', false, ['Valid', 'Expired', 'Revoked', 'Lost']],
    ],
  },
  travel: {
    title: 'Travel Records', description: 'Review border entries and exits.',
    columns: [['travelRecordId', 'Record ID'], ['foreignerId', 'Foreigner ID'], ['entryDateTime', 'Entry'], ['enteredBorderLine', 'Entry border'], ['exitDateTime', 'Exit'], ['exitBorderLine', 'Exit border']],
    fields: [
      ['foreignerId', 'Foreigner ID', 'number', true], ['usedDocumentId', 'Used document ID', 'number'],
      ['entryDateTime', 'Entry date and time', 'datetime-local', true], ['enteredBorderLine', 'Entry border line', 'text', true],
      ['exitDateTime', 'Exit date and time', 'datetime-local'], ['exitBorderLine', 'Exit border line', 'text'],
    ],
  },
  permits: {
    title: 'Visas & Permits', description: 'Track visa and permit types, validity periods and statuses.',
    columns: [['visaPermitId', 'Permit ID'], ['foreignerId', 'Foreigner ID'], ['permitType', 'Type'], ['validFrom', 'Valid from'], ['validUntil', 'Valid until'], ['permitStatus', 'Status']],
    fields: [
      ['foreignerId', 'Foreigner ID', 'number', true], ['permitType', 'Permit type', 'select', true, []],
      ['validFrom', 'Valid from', 'date', true], ['validUntil', 'Valid until', 'date'],
      ['permitStatus', 'Status', 'select', false, ['Active', 'Expired', 'Cancelled', 'Pending']],
    ],
  },
  restrictions: {
    title: 'Restrictions', description: 'Review travel restrictions and decision details.',
    columns: [['restrictionDecisionNo', 'Decision no.'], ['foreignerId', 'Foreigner ID'], ['restrictionCode', 'Code'], ['reason', 'Reason'], ['imposedDate', 'Imposed'], ['expiryDate', 'Expiry']],
    fields: [
      ['restrictionDecisionNo', 'Decision number', 'number', true], ['foreignerId', 'Foreigner ID', 'number', true],
      ['restrictionCode', 'Restriction code', 'text', true], ['reason', 'Reason', 'textarea'],
      ['imposedDate', 'Imposed date', 'date', true], ['expiryDate', 'Expiry date', 'date'],
    ],
  },
  residency: {
    title: 'Residency', description: 'Maintain residency periods and address information.',
    columns: [['foreignerId', 'Foreigner ID'], ['validFrom', 'Valid from'], ['address', 'Address'], ['district', 'District'], ['province', 'Province'], ['residencyValidUntil', 'Valid until']],
    fields: [
      ['foreignerId', 'Foreigner ID', 'number', true], ['validFrom', 'Valid from', 'date', true],
      ['address', 'Address', 'textarea', true], ['district', 'District', 'text'],
      ['province', 'Province', 'text'], ['postalCode', 'Postal code', 'text'],
      ['residencyValidUntil', 'Residency valid until', 'date'],
    ],
  },
}

function display(value) {
  if (value === null || value === undefined || value === '') return '—'
  if (typeof value === 'boolean') return value ? 'Yes' : 'No'
  if (value instanceof Date) return value.toLocaleString()
  return String(value)
}

function emptyForm(fields) {
  return Object.fromEntries(fields.map(([key]) => [key, '']))
}

function toInputValue(value, type) {
  if (value === null || value === undefined) return ''
  if (type === 'date') {
    const date = value instanceof Date ? value : new Date(value)
    return Number.isNaN(date.getTime()) ? String(value).slice(0, 10) : date.toISOString().slice(0, 10)
  }
  if (type === 'datetime-local') {
    const date = value instanceof Date ? value : new Date(value)
    if (Number.isNaN(date.getTime())) return String(value).slice(0, 16)
    const localDate = new Date(date.getTime() - date.getTimezoneOffset() * 60_000)
    return localDate.toISOString().slice(0, 16)
  }
  return String(value)
}

export default function OperationalPage({ resourceKey, currentUser, onSignIn }) {
  const config = CONFIG[resourceKey]
  const [items, setItems] = useState([])
  const [fields, setFields] = useState([])
  const [pagination, setPagination] = useState({ page: 1, limit: 10, total: 0, totalPages: 1 })
  const [search, setSearch] = useState('')
  const [page, setPage] = useState(1)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [modalOpen, setModalOpen] = useState(false)
  const [editing, setEditing] = useState(null)
  const [form, setForm] = useState(() => emptyForm(config?.fields || []))
  const [saving, setSaving] = useState(false)
  const [refreshKey, setRefreshKey] = useState(0)
  const [permitTypes, setPermitTypes] = useState([])
  const [permitTypesError, setPermitTypesError] = useState('')
  const columns = config?.columns || []

  useEffect(() => {
    if (!currentUser || !config) return undefined
    let active = true
    listResource(resourceKey, { search, page, limit: 10 })
      .then((result) => {
        if (!active) return
        setItems(result.items || [])
        setFields(result.fields || [])
        setPagination(result.pagination || { page: 1, limit: 10, total: 0, totalPages: 1 })
        setError('')
      })
      .catch((err) => { if (active) setError(err.message || 'Records could not be loaded.') })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [currentUser, resourceKey, search, page, refreshKey, config])

  useEffect(() => {
    if (resourceKey !== 'permits' || !currentUser) return undefined
    let active = true
    getPermitTypes()
      .then((result) => {
        if (active) {
          setPermitTypes(Array.isArray(result?.items) ? result.items : [])
          setPermitTypesError('')
        }
      })
      .catch((err) => {
        if (active) setPermitTypesError(err.message || 'Permit types could not be loaded.')
      })
    return () => { active = false }
  }, [resourceKey, currentUser])

  if (!config) {
    return <section className="operational-panel"><div className="op-empty"><h2>Workspace unavailable</h2><p>The requested record workspace is not configured.</p></div></section>
  }

  function openCreate() {
    setError('')
    setEditing(null)
    setForm(emptyForm(config.fields))
    setModalOpen(true)
  }

  function openEdit(item) {
    setError('')
    const values = emptyForm(config.fields)
    config.fields.forEach(([key, , type]) => { values[key] = toInputValue(item[key], type) })
    setEditing(item)
    setForm(values)
    setModalOpen(true)
  }

  function setValue(key, value) { setForm((old) => ({ ...old, [key]: value })) }

  async function submit(event) {
    event.preventDefault()
    setSaving(true)
    setError('')
    setNotice('')
    const immutableFields = editing
      ? (resourceKey === 'residency' ? ['foreignerId', 'validFrom']
        : resourceKey === 'restrictions' ? ['restrictionDecisionNo'] : [])
      : []
    const payload = Object.fromEntries(
      Object.entries(form).filter(([key, value]) => value !== '' && !immutableFields.includes(key)),
    )
    try {
      if (editing) {
        if (resourceKey === 'residency') {
          await updateResource(resourceKey, editing.foreignerId, payload, editing.validFrom)
        } else {
          const idKey = config.columns[0][0]
          await updateResource(resourceKey, editing[idKey], payload)
        }
        setNotice('Record updated successfully.')
      } else {
        await createResource(resourceKey, payload)
        setNotice('Record created successfully.')
      }
      setModalOpen(false)
      setLoading(true)
      setRefreshKey((value) => value + 1)
    } catch (err) {
      setError(err.message || 'The operation could not be completed.')
    } finally { setSaving(false) }
  }

  if (!currentUser) {
    return <section className="operational-panel"><div className="op-empty"><h2>Sign-in required</h2><p>Sign in with an authorized staff account to access {config.title.toLowerCase()}.</p><button type="button" className="op-primary" onClick={onSignIn}>Sign in</button></div></section>
  }

  return (
    <section className="operational-panel">
      <div className="op-toolbar">
        <div className="op-search"><input value={search} onChange={(e) => { setLoading(true); setSearch(e.target.value); setPage(1) }} placeholder={`Search ${config.title.toLowerCase()}...`} aria-label={`Search ${config.title}`} /></div>
        <button type="button" className="op-primary" onClick={openCreate}>+ New record</button>
      </div>
      {notice && <div className="op-notice" role="status">{notice}</div>}
      {error && <div className="op-error" role="alert">{error}</div>}
      {resourceKey === 'permits' && permitTypesError && <div className="op-error" role="alert">{permitTypesError}</div>}
      <div className="op-table-wrap">
        <table className="op-table">
          <thead><tr>{columns.filter(([key]) => key === config.columns[0][0] || fields.includes(key) || key === 'foreignerId').map(([key, label]) => <th key={key}>{label}</th>)}<th>Actions</th></tr></thead>
          <tbody>
            {loading ? <tr><td colSpan={columns.length + 1}>Loading records...</td></tr>
              : items.length === 0 ? <tr><td colSpan={columns.length + 1}>No records found.</td></tr>
                : items.map((item, index) => (
                  <tr key={`${resourceKey}-${item[config.columns[0][0]] || item.foreignerId}-${item.validFrom || index}`}>
                    {columns.filter(([key]) => key === config.columns[0][0] || fields.includes(key) || key === 'foreignerId').map(([key]) => <td key={key}>{display(item[key])}</td>)}
                    <td><button type="button" className="op-link" onClick={() => openEdit(item)}>Edit</button></td>
                  </tr>
                ))}
          </tbody>
        </table>
      </div>
      <div className="op-pagination">
        <span>{pagination.total} records · Page {pagination.page} of {pagination.totalPages}</span>
        <div><button type="button" disabled={page <= 1 || loading} onClick={() => { setLoading(true); setPage((p) => Math.max(1, p - 1)) }}>Previous</button><button type="button" disabled={page >= pagination.totalPages || loading} onClick={() => { setLoading(true); setPage((p) => p + 1) }}>Next</button></div>
      </div>
      {modalOpen && <div className="op-modal-backdrop" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget && !saving) setModalOpen(false) }}><form className="op-modal" role="dialog" aria-modal="true" aria-labelledby="op-modal-title" onSubmit={submit}>
        <div className="op-modal-header"><div><h2 id="op-modal-title">{editing ? 'Edit record' : 'Create record'}</h2><p>{config.title}</p></div><button type="button" onClick={() => setModalOpen(false)} disabled={saving} aria-label="Close">×</button></div>
        <div className="op-form-grid">
          {config.fields.map(([key, label, type, required, options]) => (
            <label key={key} className={type === 'textarea' ? 'op-full' : ''}>{label}
              {type === 'select' ? <select value={form[key]} required={required} disabled={Boolean(editing) && ((resourceKey === 'residency' && ['foreignerId', 'validFrom'].includes(key)) || (resourceKey === 'restrictions' && key === 'restrictionDecisionNo'))} onChange={(e) => setValue(key, e.target.value)}><option value="">Select...</option>{(key === 'permitType' ? permitTypes.map((item) => item.type_name || item.typeName || item.name).filter(Boolean) : options).map((option) => <option key={option} value={option}>{option}</option>)}</select>
                : type === 'textarea' ? <textarea maxLength={key === 'reason' || key === 'address' ? 2000 : 200} value={form[key]} required={required} disabled={Boolean(editing) && ((resourceKey === 'residency' && ['foreignerId', 'validFrom'].includes(key)) || (resourceKey === 'restrictions' && key === 'restrictionDecisionNo'))} onChange={(e) => setValue(key, e.target.value)} rows={3}/>
                  : <input type={type} min={type === 'number' ? 1 : undefined} step={type === 'number' ? 1 : undefined} maxLength={type === 'text' ? (key === 'reason' || key === 'address' ? 2000 : 200) : undefined} value={form[key]} required={required} disabled={Boolean(editing) && ((resourceKey === 'residency' && ['foreignerId', 'validFrom'].includes(key)) || (resourceKey === 'restrictions' && key === 'restrictionDecisionNo'))} onChange={(e) => setValue(key, e.target.value)} />}
            </label>
          ))}
        </div>
        {error && <div className="op-error" role="alert">{error}</div>}
        <div className="op-modal-actions"><button type="button" className="op-secondary" onClick={() => setModalOpen(false)}>Cancel</button><button type="submit" className="op-primary" disabled={saving}>{saving ? 'Saving...' : 'Save record'}</button></div>
      </form></div>}
    </section>
  )
}
