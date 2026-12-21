import { useState } from 'react'
import { LockKeyhole, X } from 'lucide-react'
import { signIn } from '../../services/authService'

export default function LoginDialog({ open, onClose, onSuccess }) {
  const [staffId, setStaffId] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [submitting, setSubmitting] = useState(false)

  if (!open) return null

  async function handleSubmit(event) {
    event.preventDefault()
    setError('')
    setSubmitting(true)

    try {
      const result = await signIn(staffId.trim(), password)
      setPassword('')
      onSuccess(result.user)
    } catch (requestError) {
      setError(requestError.message || 'Sign-in failed.')
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="fnms-modal-backdrop" role="presentation" onMouseDown={(event) => {
      if (event.target === event.currentTarget) onClose()
    }}>
      <section className="fnms-modal fnms-login-modal" role="dialog" aria-modal="true" aria-labelledby="fnms-login-title">
        <div className="fnms-modal-heading">
          <div className="fnms-modal-title-icon"><LockKeyhole size={19} /></div>
          <div>
            <h2 id="fnms-login-title">Staff sign in</h2>
            <p>Sign in with your assigned Staff ID.</p>
          </div>
          <button className="fnms-icon-button" type="button" onClick={onClose} aria-label="Close sign in dialog">
            <X size={18} />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="fnms-form">
          <label className="fnms-field">
            <span>Staff ID</span>
            <input
              autoFocus
              inputMode="numeric"
              autoComplete="username"
              value={staffId}
              onChange={(event) => setStaffId(event.target.value)}
              placeholder="Enter your Staff ID"
              required
            />
          </label>
          <label className="fnms-field">
            <span>Password</span>
            <input
              type="password"
              maxLength={256}
              autoComplete="current-password"
              value={password}
              onChange={(event) => setPassword(event.target.value)}
              placeholder="Enter your password"
              required
            />
          </label>

          {error && <div className="fnms-alert fnms-alert-error" role="alert">{error}</div>}

          <div className="fnms-modal-actions">
            <button className="fnms-button fnms-button-secondary" type="button" onClick={onClose}>Cancel</button>
            <button className="fnms-button fnms-button-primary" type="submit" disabled={submitting || !staffId.trim() || !password}>
              {submitting ? 'Signing in…' : 'Sign in'}
            </button>
          </div>
        </form>
      </section>
    </div>
  )
}
