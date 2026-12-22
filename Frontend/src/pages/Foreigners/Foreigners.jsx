import { useEffect, useMemo, useState } from 'react'
import {
  AlertCircle,
  ChevronLeft,
  ChevronRight,
  LoaderCircle,
  Pencil,
  Plus,
  RefreshCw,
  Search,
  Users,
  X,
} from 'lucide-react'
import {
  createForeigner,
  getForeigners,
  updateForeigner,
  processCitizenship,
} from '../../services/foreignersService'
import './Foreigners.css'

const EMPTY_FORM = {
  firstName: '',
  lastName: '',
  dateOfBirth: '',
  nationality: '',
  gender: '',
  foreignNationalId: '',
  maritalStatus: '',
  isPresent: false,
}

const GENDERS = ['Male', 'Female', 'Other']
const MARITAL_STATUSES = ['Single', 'Married', 'Divorced', 'Widowed', 'Other']
const TODAY = new Date().toISOString().slice(0, 10)

function formatDate(value) {
  if (!value) return '—'
  const date = new Date(`${String(value).slice(0, 10)}T00:00:00`)
  return Number.isNaN(date.getTime())
    ? String(value)
    : new Intl.DateTimeFormat('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }).format(date)
}

function ForeignerDialog({ initialValue, fields, requiredFields, saving, error, onClose, onSave }) {
  const [form, setForm] = useState(() => ({
    ...EMPTY_FORM,
    ...(initialValue || {}),
    dateOfBirth: initialValue?.dateOfBirth ? String(initialValue.dateOfBirth).slice(0, 10) : '',
  }))

  function updateField(event) {
    const { name, value, type, checked } = event.target
    setForm((current) => ({ ...current, [name]: type === 'checkbox' ? checked : value }))
  }

  function submit(event) {
    event.preventDefault()
    const payload = {
      firstName: form.firstName.trim(),
      lastName: form.lastName.trim(),
    }
    if (fields.dateOfBirth) payload.dateOfBirth = form.dateOfBirth || null
    if (fields.nationality) payload.nationality = form.nationality.trim()
    if (fields.gender) payload.gender = form.gender
    if (fields.foreignNationalId) payload.foreignNationalId = form.foreignNationalId.trim()
    if (fields.maritalStatus) payload.maritalStatus = form.maritalStatus
    if (fields.isPresent) payload.isPresent = Boolean(form.isPresent)
    onSave(payload)
  }

  return (
    <div className="fnms-modal-backdrop" role="presentation" onMouseDown={(event) => {
      if (event.target === event.currentTarget) onClose()
    }}>
      <section className="fnms-modal fnms-foreigner-dialog" role="dialog" aria-modal="true" aria-labelledby="foreigner-dialog-title">
        <div className="fnms-modal-heading">
          <div className="fnms-modal-title-icon"><Users size={19} /></div>
          <div>
            <h2 id="foreigner-dialog-title">{initialValue ? 'Edit foreign national' : 'Register foreign national'}</h2>
            <p>{initialValue ? `Foreigner ID ${initialValue.foreignerId}` : 'Enter the personal information available in the system.'}</p>
          </div>
          <button className="fnms-icon-button" type="button" onClick={onClose} aria-label="Close dialog"><X size={18} /></button>
        </div>

        <form className="fnms-form" onSubmit={submit}>
          <div className="fnms-form-grid">
            <label className="fnms-field">
              <span>First name *</span>
              <input name="firstName" value={form.firstName} onChange={updateField} maxLength={100} autoComplete="given-name" required />
            </label>
            <label className="fnms-field">
              <span>Last name *</span>
              <input name="lastName" value={form.lastName} onChange={updateField} maxLength={100} autoComplete="family-name" required />
            </label>
          </div>

          {fields.foreignNationalId && (
            <label className="fnms-field">
              <span>Foreign National ID</span>
              <input name="foreignNationalId" value={form.foreignNationalId || ''} onChange={updateField} maxLength={20} required={requiredFields.includes('foreignNationalId')} />
            </label>
          )}

          <div className="fnms-form-grid">
            {fields.dateOfBirth && (
              <label className="fnms-field">
                <span>Date of birth</span>
                <input name="dateOfBirth" type="date" value={form.dateOfBirth || ''} onChange={updateField} max={TODAY} />
              </label>
            )}
            {fields.nationality && (
              <label className="fnms-field">
                <span>Nationality</span>
                <input name="nationality" value={form.nationality || ''} onChange={updateField} maxLength={100} />
              </label>
            )}
            {fields.gender && (
              <label className="fnms-field">
                <span>Gender</span>
                <select name="gender" value={form.gender || ''} onChange={updateField}>
                  <option value="">Select gender</option>
                  {GENDERS.map((value) => <option key={value} value={value}>{value}</option>)}
                </select>
              </label>
            )}
            {fields.maritalStatus && (
              <label className="fnms-field">
                <span>Marital status</span>
                <select name="maritalStatus" value={form.maritalStatus || ''} onChange={updateField}>
                  <option value="">Select status</option>
                  {MARITAL_STATUSES.map((value) => <option key={value} value={value}>{value}</option>)}
                </select>
              </label>
            )}
          </div>

          {fields.isPresent && (
            <label className="fnms-checkbox-field">
              <input name="isPresent" type="checkbox" checked={Boolean(form.isPresent)} onChange={updateField} />
              <span>Currently present in the country</span>
            </label>
          )}

          {error && <div className="fnms-alert fnms-alert-error" role="alert"><AlertCircle size={16} />{error}</div>}
          <div className="fnms-modal-actions">
            <button className="fnms-button fnms-button-secondary" type="button" onClick={onClose}>Cancel</button>
            <button className="fnms-button fnms-button-primary" type="submit" disabled={saving}>
              {saving ? 'Saving…' : initialValue ? 'Save changes' : 'Create record'}
            </button>
          </div>
        </form>
      </section>
    </div>
  )
}

export default function Foreigners({ currentUser, onSignIn }) {
  const [items, setItems] = useState([])
  const [fields, setFields] = useState({})
  const [requiredFields, setRequiredFields] = useState([])
  const [pagination, setPagination] = useState({ page: 1, limit: 10, total: 0, totalPages: 1 })
  const [searchInput, setSearchInput] = useState('')
  const [search, setSearch] = useState('')
  const [nationality, setNationality] = useState('')
  const [gender, setGender] = useState('')
  const [isPresent, setIsPresent] = useState('')
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [transitioningId, setTransitioningId] = useState(null)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [dialogValue, setDialogValue] = useState(null)
  const [dialogError, setDialogError] = useState('')
  const [reloadKey, setReloadKey] = useState(0)

  const canAccess = Boolean(currentUser)
  const filters = useMemo(() => ({ search, nationality, gender, isPresent, page: pagination.page, limit: pagination.limit }), [search, nationality, gender, isPresent, pagination.page, pagination.limit])

  useEffect(() => {
    if (!canAccess) return undefined

    let active = true
    getForeigners(filters)
      .then((result) => {
        if (!active) return
        setError('')
        setItems(result.items || [])
        setFields(result.fields || {})
        setRequiredFields(result.requiredFields || [])
        setPagination((current) => ({ ...current, ...(result.pagination || {}) }))
      })
      .catch((loadError) => {
        if (active) setError(loadError.message || 'Foreign nationals could not be loaded.')
      })
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => { active = false }
  }, [canAccess, filters, reloadKey])

  function applySearch(event) {
    event.preventDefault()
    setLoading(true)
    setPagination((current) => ({ ...current, page: 1 }))
    setSearch(searchInput.trim())
  }

  function changeFilter(setter, value) {
    setLoading(true)
    setter(value)
    setPagination((current) => ({ ...current, page: 1 }))
  }

  async function handleCitizenshipTransition(item) {
    const confirmed = window.confirm(
      `Confirm that ${item.firstName} ${item.lastName} has acquired the citizenship recognized by the jurisdiction operating this system?\n\nThis operation permanently removes the foreign-national record and its associated records. It cannot be undone.`,
    )
    if (!confirmed) return
    setTransitioningId(item.foreignerId)
    setError('')
    setNotice('')
    try {
      await processCitizenship(item.foreignerId)
      setNotice('Citizenship transition completed. The foreign-national record and associated records were removed.')
      setLoading(true)
      setReloadKey((value) => value + 1)
    } catch (transitionError) {
      setError(transitionError.message || 'The citizenship transition could not be completed.')
    } finally {
      setTransitioningId(null)
    }
  }

  async function saveForeigner(payload) {
    setSaving(true)
    setDialogError('')
    try {
      if (dialogValue?.foreignerId) {
        await updateForeigner(dialogValue.foreignerId, payload)
        setNotice('Foreign national updated successfully.')
      } else {
        await createForeigner(payload)
        setNotice('Foreign national registered successfully.')
      }
      setDialogValue(null)
      setLoading(true)
      setReloadKey((value) => value + 1)
    } catch (saveError) {
      setDialogError(saveError.message || 'The record could not be saved.')
    } finally {
      setSaving(false)
    }
  }

  if (!canAccess) {
    return (
      <section className="fnms-foreigners-access panel">
        <div className="fnms-foreigners-access-icon"><Users size={25} /></div>
        <h2>Sign in required</h2>
        <p>Please sign in with an authorized staff account to access foreign national records.</p>
        <button className="fnms-button fnms-button-primary" type="button" onClick={onSignIn}>Sign in</button>
      </section>
    )
  }

  return (
    <section className="fnms-foreigners-workspace">
      <div className="fnms-foreigners-toolbar">
        <form className="fnms-foreigners-search" onSubmit={applySearch}>
          <Search size={17} />
          <input value={searchInput} onChange={(event) => setSearchInput(event.target.value)} placeholder="Search by name, nationality or ID…" aria-label="Search foreign nationals" />
          <button type="submit">Search</button>
        </form>
        <div className="fnms-foreigners-actions">
          <button className="fnms-button fnms-button-secondary" type="button" onClick={() => { setLoading(true); setReloadKey((value) => value + 1) }} disabled={loading}>
            <RefreshCw size={15} /> Refresh
          </button>
          <button className="fnms-button fnms-button-primary" type="button" onClick={() => { setDialogError(''); setDialogValue({}) }}>
            <Plus size={16} /> Register foreign national
          </button>
        </div>
      </div>

      <div className="fnms-foreigners-filters">
        {fields.nationality && (
          <label><span>Nationality</span><input value={nationality} onChange={(event) => changeFilter(setNationality, event.target.value)} placeholder="All nationalities" /></label>
        )}
        {fields.gender && (
          <label><span>Gender</span><select value={gender} onChange={(event) => changeFilter(setGender, event.target.value)}><option value="">All genders</option>{GENDERS.map((value) => <option key={value}>{value}</option>)}</select></label>
        )}
        {fields.isPresent && (
          <label><span>Presence</span><select value={isPresent} onChange={(event) => changeFilter(setIsPresent, event.target.value)}><option value="">All</option><option value="true">Present</option><option value="false">Not present</option></select></label>
        )}
      </div>

      {notice && <div className="fnms-foreigners-notice" role="status">{notice}<button type="button" onClick={() => setNotice('')} aria-label="Dismiss notification"><X size={14} /></button></div>}
      {error && <div className="fnms-alert fnms-alert-error fnms-foreigners-error" role="alert"><AlertCircle size={16} />{error}</div>}

      <section className="fnms-foreigners-table-panel panel">
        <div className="fnms-foreigners-table-heading">
          <div><h2>Foreign national records</h2><p>{pagination.total.toLocaleString()} records</p></div>
          {loading && <span className="fnms-loading-label"><LoaderCircle size={15} /> Loading</span>}
        </div>
        <div className="fnms-foreigners-table-scroll">
          <table className="fnms-foreigners-table">
            <thead>
              <tr>
                <th>FOREIGNER ID</th>
                {fields.foreignNationalId && <th>NATIONAL ID</th>}
                <th>FIRST NAME</th>
                <th>LAST NAME</th>
                {fields.nationality && <th>NATIONALITY</th>}
                {fields.dateOfBirth && <th>DATE OF BIRTH</th>}
                {fields.gender && <th>GENDER</th>}
                {fields.isPresent && <th>PRESENCE</th>}
                <th>ACTIONS</th>
              </tr>
            </thead>
            <tbody>
              {!loading && items.length === 0 && (
                <tr><td colSpan={3 + Object.values(fields).filter(Boolean).length} className="fnms-foreigners-empty">No foreign national records found.</td></tr>
              )}
              {items.map((item) => (
                <tr key={item.foreignerId}>
                  <td className="fnms-id-cell">{item.foreignerId}</td>
                  {fields.foreignNationalId && <td>{item.foreignNationalId || '—'}</td>}
                  <td>{item.firstName}</td>
                  <td>{item.lastName}</td>
                  {fields.nationality && <td>{item.nationality || '—'}</td>}
                  {fields.dateOfBirth && <td>{formatDate(item.dateOfBirth)}</td>}
                  {fields.gender && <td>{item.gender || '—'}</td>}
                  {fields.isPresent && <td><span className={`fnms-presence-pill ${item.isPresent ? 'present' : 'away'}`}>{item.isPresent ? 'Present' : 'Not present'}</span></td>}
                  <td className="fnms-foreigner-actions-cell">
                    <button className="fnms-icon-button" type="button" onClick={() => { setDialogError(''); setDialogValue(item) }} aria-label={`Edit ${item.firstName} ${item.lastName}`}><Pencil size={15} /></button>
                    {['Admin', 'Migration Officer'].includes(currentUser?.role) && (
                      <button className="fnms-danger-text-button" type="button" onClick={() => handleCitizenshipTransition(item)} disabled={transitioningId !== null || loading}>
                        {transitioningId === item.foreignerId ? 'Processing…' : 'Citizenship acquired'}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <div className="fnms-foreigners-pagination">
          <span>Page {pagination.page} of {pagination.totalPages}</span>
          <div>
            <button className="fnms-icon-button" type="button" aria-label="Previous page" disabled={pagination.page <= 1 || loading} onClick={() => setPagination((current) => ({ ...current, page: current.page - 1 }))}><ChevronLeft size={17} /></button>
            <button className="fnms-icon-button" type="button" aria-label="Next page" disabled={pagination.page >= pagination.totalPages || loading} onClick={() => setPagination((current) => ({ ...current, page: current.page + 1 }))}><ChevronRight size={17} /></button>
          </div>
        </div>
      </section>
      <p className="fnms-foreigners-footnote">Foreign-national records are retained during normal operations. Removal is performed only through the authorized citizenship-transition process when the person acquires the citizenship recognized by the jurisdiction operating the system.</p>

      {dialogValue && (
        <ForeignerDialog
          initialValue={dialogValue.foreignerId ? dialogValue : null}
          fields={fields}
          requiredFields={requiredFields}
          saving={saving}
          error={dialogError}
          onClose={() => { if (!saving) setDialogValue(null) }}
          onSave={saveForeigner}
        />
      )}
    </section>
  )
}
