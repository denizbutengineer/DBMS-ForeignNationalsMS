import { useEffect, useState } from 'react'
import { getDashboardSummary } from '../../services/dashboardService'
import './DashboardPage.css'

const cards = [
  ['Registered Foreign Nationals', 'foreignNationals', 'blue'],
  ['Valid Travel Documents', 'validTravelDocuments', 'violet'],
  ["Today's Border Movements", 'todaysBorderMovements', 'teal'],
  ['Active Restrictions', 'activeRestrictions', 'amber'],
]

export default function DashboardPage({ currentUser, onNavigate, onSignIn }) {
  const [summary, setSummary] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    if (!currentUser) return
    let active = true
    getDashboardSummary()
      .then((data) => { if (active) setSummary(data) })
      .catch((err) => { if (active) setError(err.message || 'Dashboard data could not be loaded.') })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [currentUser])

  if (!currentUser) {
    return <section className="dashboard-workspace"><div className="dashboard-empty"><h2>Welcome to FNMS</h2><p>Sign in with your staff account to view operational statistics and recent activity.</p><button type="button" onClick={onSignIn}>Sign in</button></div></section>
  }

  return (
    <section className="dashboard-workspace">
      {error && <div className="dashboard-error" role="alert">{error}</div>}
      <div className="dashboard-stat-grid">
        {cards.map(([label, key, accent]) => (
          <article className="dashboard-stat-card" key={key}>
            <span className={`dashboard-stat-icon ${accent}`} />
            <div className="dashboard-stat-label">{label}</div>
            <strong>{loading ? '…' : summary?.statistics?.[key] ?? '—'}</strong>
          </article>
        ))}
      </div>
      <div className="dashboard-lower-grid">
        <article className="dashboard-panel">
          <div className="dashboard-panel-heading"><div><h2>Record management</h2><p>Open a workspace to manage system records.</p></div></div>
          <div className="dashboard-quick-links">
            <button onClick={() => onNavigate('foreigners')}>Foreign Nationals <span>→</span></button>
            <button onClick={() => onNavigate('documents')}>Travel Documents <span>→</span></button>
            <button onClick={() => onNavigate('travel')}>Travel Records <span>→</span></button>
            <button onClick={() => onNavigate('permits')}>Visas & Permits <span>→</span></button>
            <button onClick={() => onNavigate('restrictions')}>Restrictions <span>→</span></button>
            <button onClick={() => onNavigate('residency')}>Residency <span>→</span></button>
          </div>
        </article>
        <article className="dashboard-panel">
          <div className="dashboard-panel-heading"><div><h2>System availability</h2><p>Current data connection status.</p></div></div>
          <div className="dashboard-status-row"><span>Frontend</span><strong className="is-ready">Available</strong></div>
          <div className="dashboard-status-row"><span>Backend API</span><strong className="is-ready">Available</strong></div>
          <div className="dashboard-status-row"><span>Database statistics</span><strong>{summary ? 'Available' : loading ? 'Checking…' : 'Unavailable'}</strong></div>
          <button className="dashboard-text-button" onClick={() => onNavigate('logs')}>View SQL query logs →</button>
        </article>
      </div>
    </section>
  )
}
