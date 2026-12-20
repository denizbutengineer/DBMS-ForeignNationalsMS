import { useEffect, useMemo, useState } from 'react'
import {
  AlertCircle,
  ChevronLeft,
  ChevronRight,
  KeyRound,
  LoaderCircle,
  Pencil,
  Plus,
  RefreshCw,
  Search,
  ShieldCheck,
  Users,
  X,
} from 'lucide-react'
import {
  changeSystemUserPassword,
  createSystemUser,
  getSystemUsers,
  updateSystemUser,
} from '../../services/systemUsersService'
import './SystemUsers.css'

const ROLES = ['Border Police', 'Migration Officer', 'Official', 'Admin']
const EMPTY_FORM = { firstName: '', lastName: '', department: '', role: 'Migration Officer', password: '' }

function UserFormDialog({ mode, initialUser, onClose, onSave, saving, error }) {
  const [form, setForm] = useState(() => initialUser
    ? {
        firstName: initialUser.firstName,
        lastName: initialUser.lastName,
        department: initialUser.department || '',
        role: initialUser.role,
        password: '',
      }
    : EMPTY_FORM)

  function updateField(event) {
    setForm((current) => ({ ...current, [event.target.name]: event.target.value }))
  }

  function submit(event) {
    event.preventDefault()
    const payload = {
      firstName: form.firstName.trim(),
      lastName: form.lastName.trim(),
      department: form.department.trim(),
      role: form.role,
    }
    if (mode === 'create') payload.password = form.password
    onSave(payload)
  }

  return (
    <div className="fnms-modal-backdrop" role="presentation" onMouseDown={(event) => {
      if (event.target === event.currentTarget) onClose()
    }}>
      <section className="fnms-modal" role="dialog" aria-modal="true" aria-labelledby="fnms-user-dialog-title">
        <div className="fnms-modal-heading">
          <div className="fnms-modal-title-icon"><Users size={19} /></div>
          <div>
            <h2 id="fnms-user-dialog-title">{mode === 'create' ? 'Add system user' : 'Edit system user'}</h2>
            <p>{mode === 'create' ? 'Create a staff account for the application.' : `Update Staff ID ${initialUser.staffId}.`}</p>
          </div>
          <button className="fnms-icon-button" type="button" onClick={onClose} aria-label="Close dialog"><X size={18} /></button>
        </div>

        <form className="fnms-form" onSubmit={submit}>
          <div className="fnms-form-grid">
            <label className="fnms-field">
              <span>First name</span>
              <input name="firstName" value={form.firstName} onChange={updateField} maxLength={100} autoComplete="given-name" required />
            </label>
            <label className="fnms-field">
              <span>Last name</span>
              <input name="lastName" value={form.lastName} onChange={updateField} maxLength={100} autoComplete="family-name" required />
            </label>
          </div>
          <label className="fnms-field">
            <span>Department</span>
            <input name="department" value={form.department} onChange={updateField} maxLength={100} placeholder="e.g. Border Control" />
          </label>
          <label className="fnms-field">
            <span>System role</span>
            <select name="role" value={form.role} onChange={updateField} required>
              {ROLES.map((role) => <option key={role} value={role}>{role}</option>)}
            </select>
          </label>
          {mode === 'create' && (
            <label className="fnms-field">
              <span>Initial password</span>
              <input
                name="password"
                type="password"
                value={form.password}
                onChange={updateField}
                minLength={12}
                maxLength={256}
                autoComplete="new-password"
                placeholder="At least 12 characters"
                required
              />
              <small>Passwords are stored as scrypt hashes, never as plain text.</small>
            </label>
          )}
          {error && <div className="fnms-alert fnms-alert-error" role="alert">{error}</div>}
          <div className="fnms-modal-actions">
            <button className="fnms-button fnms-button-secondary" type="button" onClick={onClose}>Cancel</button>
            <button className="fnms-button fnms-button-primary" type="submit" disabled={saving}>
              {saving ? 'Saving…' : mode === 'create' ? 'Create user' : 'Save changes'}
            </button>
          </div>
        </form>
      </section>
    </div>
  )
}

function PasswordDialog({ user, onClose, onSave, saving, error }) {
  const [password, setPassword] = useState('')
  const [confirmation, setConfirmation] = useState('')
  const mismatch = confirmation.length > 0 && password !== confirmation

  function submit(event) {
    event.preventDefault()
    if (password !== confirmation) return
    onSave(password)
  }

  return (
    <div className="fnms-modal-backdrop" role="presentation" onMouseDown={(event) => {
      if (event.target === event.currentTarget) onClose()
    }}>
      <section className="fnms-modal" role="dialog" aria-modal="true" aria-labelledby="fnms-password-title">
        <div className="fnms-modal-heading">
          <div className="fnms-modal-title-icon"><KeyRound size={19} /></div>
          <div>
            <h2 id="fnms-password-title">Reset password</h2>
            <p>Set a new password for {user.firstName} {user.lastName}.</p>
          </div>
          <button className="fnms-icon-button" type="button" onClick={onClose} aria-label="Close dialog"><X size={18} /></button>
        </div>
        <form className="fnms-form" onSubmit={submit}>
          <label className="fnms-field">
            <span>New password</span>
            <input type="password" value={password} onChange={(event) => setPassword(event.target.value)} minLength={12} maxLength={256} autoComplete="new-password" required />
          </label>
          <label className="fnms-field">
            <span>Confirm new password</span>
            <input type="password" value={confirmation} onChange={(event) => setConfirmation(event.target.value)} minLength={12} autoComplete="new-password" required />
          </label>
          {mismatch && <div className="fnms-alert fnms-alert-error" role="alert">Passwords do not match.</div>}
          {error && <div className="fnms-alert fnms-alert-error" role="alert">{error}</div>}
          <div className="fnms-modal-actions">
            <button className="fnms-button fnms-button-secondary" type="button" onClick={onClose}>Cancel</button>
            <button className="fnms-button fnms-button-primary" type="submit" disabled={saving || password.length < 12 || password !== confirmation}>
              {saving ? 'Updating…' : 'Update password'}
            </button>
          </div>
        </form>
      </section>
    </div>
  )
}

export default function SystemUsers({ currentUser, onSignIn }) {
  const [users, setUsers] = useState([])
  const [pagination, setPagination] = useState({ page: 1, limit: 10, total: 0, totalPages: 1 })
  const [searchInput, setSearchInput] = useState('')
  const [search, setSearch] = useState('')
  const [role, setRole] = useState('')
  const [loading, setLoading] = useState(true)
  const [pageError, setPageError] = useState('')
  const [notice, setNotice] = useState('')
  const [dialog, setDialog] = useState(null)
  const [saving, setSaving] = useState(false)
  const [dialogError, setDialogError] = useState('')
  const [refreshKey, setRefreshKey] = useState(0)

  useEffect(() => {
    const timer = window.setTimeout(() => setSearch(searchInput.trim()), 300)
    return () => window.clearTimeout(timer)
  }, [searchInput])

  useEffect(() => {
    if (currentUser?.role !== 'Admin') return undefined

    let active = true
    getSystemUsers({ search, role, page: pagination.page, limit: pagination.limit })
      .then((result) => {
        if (!active) return
        setPageError('')
        setUsers(result.items || [])
        setPagination(result.pagination || { page: 1, limit: 10, total: 0, totalPages: 1 })
      })
      .catch((error) => {
        if (!active) return
        setPageError(error.message || 'Unable to load system users.')
        setUsers([])
      })
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => { active = false }
  }, [currentUser?.role, search, role, pagination.page, pagination.limit, refreshKey])

  const roleCounts = useMemo(() => users.reduce((counts, user) => {
    counts[user.role] = (counts[user.role] || 0) + 1
    return counts
  }, {}), [users])

  async function saveUser(payload) {
    setSaving(true)
    setDialogError('')
    try {
      if (dialog.mode === 'create') {
        await createSystemUser(payload)
        setNotice('System user created successfully.')
      } else {
        await updateSystemUser(dialog.user.staffId, payload)
        setNotice('System user updated successfully.')
      }
      setDialog(null)
      setPagination((current) => ({ ...current, page: 1 }))
      setLoading(true)
      setRefreshKey((value) => value + 1)
    } catch (error) {
      setDialogError(error.message || 'Unable to save the system user.')
    } finally {
      setSaving(false)
    }
  }

  async function savePassword(password) {
    setSaving(true)
    setDialogError('')
    try {
      await changeSystemUserPassword(dialog.user.staffId, password)
      setNotice(`Password updated for Staff ID ${dialog.user.staffId}.`)
      setDialog(null)
    } catch (error) {
      setDialogError(error.message || 'Unable to update the password.')
    } finally {
      setSaving(false)
    }
  }

  if (!currentUser) {
    return (
      <section className="fnms-access-panel panel">
        <div className="fnms-empty-icon"><ShieldCheck size={24} /></div>
        <h2>Administrator sign-in required</h2>
        <p>System user records are restricted to authorized administrators.</p>
        <button className="fnms-button fnms-button-primary" type="button" onClick={onSignIn}>Sign in</button>
      </section>
    )
  }

  if (currentUser.role !== 'Admin') {
    return (
      <section className="fnms-access-panel panel">
        <div className="fnms-empty-icon"><ShieldCheck size={24} /></div>
        <h2>Insufficient permissions</h2>
        <p>Your current role does not allow you to manage system users.</p>
      </section>
    )
  }

  return (
    <section className="fnms-users-page">
      <div className="fnms-users-toolbar panel">
        <div className="fnms-users-toolbar-copy">
          <div className="fnms-users-icon"><Users size={20} /></div>
          <div>
            <strong>Staff directory</strong>
            <span>Manage staff accounts and application roles.</span>
          </div>
        </div>
        <button className="fnms-button fnms-button-primary" type="button" onClick={() => {
          setDialogError('')
          setDialog({ mode: 'create' })
        }}>
          <Plus size={16} /> Add system user
        </button>
      </div>

      <div className="fnms-user-summary">
        <div className="fnms-summary-card panel">
          <span>Total users on this page</span>
          <strong>{users.length}</strong>
        </div>
        <div className="fnms-summary-card panel">
          <span>Administrators on this page</span>
          <strong>{roleCounts.Admin || 0}</strong>
        </div>
        <div className="fnms-summary-card panel">
          <span>All matching users</span>
          <strong>{pagination.total}</strong>
        </div>
      </div>

      <div className="fnms-users-table-panel panel">
        <div className="fnms-table-toolbar">
          <label className="fnms-search-box">
            <Search size={17} />
            <input value={searchInput} onChange={(event) => {
              setLoading(true)
              setSearchInput(event.target.value)
              setPagination((current) => ({ ...current, page: 1 }))
            }} placeholder="Search by name, department or Staff ID" aria-label="Search system users" />
          </label>
          <select className="fnms-role-filter" value={role} onChange={(event) => {
            setLoading(true)
            setRole(event.target.value)
            setPagination((current) => ({ ...current, page: 1 }))
          }} aria-label="Filter by role">
            <option value="">All roles</option>
            {ROLES.map((item) => <option value={item} key={item}>{item}</option>)}
          </select>
          <button className="fnms-icon-button fnms-refresh-button" type="button" onClick={() => { setLoading(true); setRefreshKey((value) => value + 1) }} disabled={loading} aria-label="Refresh system users">
            {loading ? <LoaderCircle size={17} className="fnms-spin" /> : <RefreshCw size={17} />}
          </button>
        </div>

        {notice && <div className="fnms-alert fnms-alert-success">{notice}<button type="button" onClick={() => setNotice('')} aria-label="Dismiss notification"><X size={14} /></button></div>}
        {pageError && <div className="fnms-alert fnms-alert-error"><AlertCircle size={16} /> <span>{pageError}</span><button type="button" onClick={() => { setLoading(true); setRefreshKey((value) => value + 1) }}>Retry</button></div>}

        <div className="fnms-table-scroll">
          <table className="fnms-users-table">
            <thead>
              <tr>
                <th>STAFF ID</th>
                <th>STAFF MEMBER</th>
                <th>DEPARTMENT</th>
                <th>ROLE</th>
                <th className="fnms-actions-heading">ACTIONS</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan="5" className="fnms-table-state"><LoaderCircle size={20} className="fnms-spin" /> Loading system users…</td></tr>
              ) : users.length === 0 ? (
                <tr><td colSpan="5" className="fnms-table-state">
                  <Users size={24} />
                  <strong>{pageError ? 'Users could not be loaded' : 'No system users found'}</strong>
                  <span>{pageError ? 'Check the API and database connection, then retry.' : 'Try changing the search or role filter.'}</span>
                </td></tr>
              ) : users.map((user) => (
                <tr key={user.staffId}>
                  <td><span className="fnms-staff-id">#{user.staffId}</span></td>
                  <td>
                    <div className="fnms-user-cell">
                      <span className="fnms-user-avatar">{`${user.firstName[0] || ''}${user.lastName[0] || ''}`.toUpperCase()}</span>
                      <span><strong>{user.firstName} {user.lastName}</strong><small>{user.department || 'Department not set'}</small></span>
                    </div>
                  </td>
                  <td>{user.department || <span className="fnms-muted">—</span>}</td>
                  <td><span className={`fnms-role-badge ${user.role === 'Admin' ? 'is-admin' : ''}`}>{user.role}</span></td>
                  <td>
                    <div className="fnms-row-actions">
                      <button type="button" className="fnms-icon-button" title="Edit user" aria-label={`Edit ${user.firstName} ${user.lastName}`} onClick={() => {
                        setDialogError('')
                        setDialog({ mode: 'edit', user })
                      }}><Pencil size={15} /></button>
                      <button type="button" className="fnms-icon-button" title="Reset password" aria-label={`Reset password for ${user.firstName} ${user.lastName}`} onClick={() => {
                        setDialogError('')
                        setDialog({ mode: 'password', user })
                      }}><KeyRound size={15} /></button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        <div className="fnms-pagination">
          <span>Showing {users.length ? (pagination.page - 1) * pagination.limit + 1 : 0}–{(pagination.page - 1) * pagination.limit + users.length} of {pagination.total}</span>
          <div>
            <button className="fnms-icon-button" type="button" disabled={pagination.page <= 1 || loading} onClick={() => { setLoading(true); setPagination((current) => ({ ...current, page: current.page - 1 })) }} aria-label="Previous page"><ChevronLeft size={17} /></button>
            <strong>{pagination.page} / {pagination.totalPages}</strong>
            <button className="fnms-icon-button" type="button" disabled={pagination.page >= pagination.totalPages || loading} onClick={() => { setLoading(true); setPagination((current) => ({ ...current, page: current.page + 1 })) }} aria-label="Next page"><ChevronRight size={17} /></button>
          </div>
        </div>
      </div>

      <p className="fnms-users-footnote">For audit integrity, staff accounts are not deleted from this screen. Passwords can be reset and staff details or roles can be updated.</p>

      {dialog?.mode === 'create' && <UserFormDialog mode="create" onClose={() => setDialog(null)} onSave={saveUser} saving={saving} error={dialogError} />}
      {dialog?.mode === 'edit' && <UserFormDialog mode="edit" initialUser={dialog.user} onClose={() => setDialog(null)} onSave={saveUser} saving={saving} error={dialogError} />}
      {dialog?.mode === 'password' && <PasswordDialog user={dialog.user} onClose={() => setDialog(null)} onSave={savePassword} saving={saving} error={dialogError} />}
    </section>
  )
}
