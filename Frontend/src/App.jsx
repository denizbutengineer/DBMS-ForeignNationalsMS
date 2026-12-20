import { useEffect, useState } from 'react'
import './App.css'
import SystemUsers from './pages/SystemUsers/SystemUsers'
import Foreigners from './pages/Foreigners/Foreigners'
import LoginDialog from './components/common/LoginDialog'
import { getCurrentUser, signOut } from './services/authService'

const navigation = [
  {
    heading: 'WORKSPACE',
    items: [{ id: 'dashboard', label: 'Dashboard', icon: 'dashboard' }],
  },
  {
    heading: 'RECORD MANAGEMENT',
    items: [
      { id: 'foreigners', label: 'Foreign Nationals', icon: 'users' },
      { id: 'documents', label: 'Travel Documents', icon: 'document' },
      { id: 'travel', label: 'Travel Records', icon: 'plane' },
      { id: 'permits', label: 'Visas & Permits', icon: 'permit' },
      { id: 'restrictions', label: 'Restrictions', icon: 'shield' },
      { id: 'residency', label: 'Residency', icon: 'home' },
    ],
  },
  {
    heading: 'ADMINISTRATION',
    items: [
      { id: 'staff', label: 'System Users', icon: 'staff' },
      { id: 'logs', label: 'SQL Query Logs', icon: 'logs' },
    ],
  },
]

const pageInformation = {
  dashboard: {
    title: 'Dashboard',
    description: 'A clear overview of the Foreign Nationals Management System.',
  },
  foreigners: {
    title: 'Foreign Nationals',
    description: 'Create, review and maintain foreign national records.',
    detail: 'This workspace will be connected to the THE_FOREIGNER table.',
  },
  documents: {
    title: 'Travel Documents',
    description: 'Manage passports and other travel identification documents.',
    detail: 'This workspace will be connected to the TRAVEL_DOCUMENT table.',
  },
  travel: {
    title: 'Travel Records',
    description: 'Review border entries and exits with their responsible officers.',
    detail: 'This workspace will be connected to the TRAVEL_RECORD table.',
  },
  permits: {
    title: 'Visas & Permits',
    description: 'Track visa and permit types, validity periods and statuses.',
    detail: 'This workspace will use the VISAS_AND_PERMITS and PERMIT_TYPES tables.',
  },
  restrictions: {
    title: 'Restrictions',
    description: 'Review travel restrictions and their decision details.',
    detail: 'This workspace will be connected to the RESTRICTIONS table.',
  },
  residency: {
    title: 'Residency',
    description: 'Maintain residency periods and address information.',
    detail: 'This workspace will be connected to the RESIDENCY table.',
  },
  staff: {
    title: 'System Users',
    description: 'Review staff accounts and their system roles.',
    detail: 'This workspace will be connected to the SYSTEM_USERS table.',
  },
  logs: {
    title: 'SQL Query Logs',
    description: 'Inspect SQL statements executed by the application.',
    detail: 'This workspace will display the SYSTEM_QUERY_LOG records, including execution timestamps.',
  },
}

function Icon({ name, size = 18 }) {
  const common = {
    width: size,
    height: size,
    viewBox: '0 0 24 24',
    fill: 'none',
    stroke: 'currentColor',
    strokeWidth: 1.8,
    strokeLinecap: 'round',
    strokeLinejoin: 'round',
    'aria-hidden': true,
  }

  const drawings = {
    dashboard: <><rect x="3.5" y="3.5" width="7" height="7" rx="1.5" /><rect x="13.5" y="3.5" width="7" height="7" rx="1.5" /><rect x="3.5" y="13.5" width="7" height="7" rx="1.5" /><rect x="13.5" y="13.5" width="7" height="7" rx="1.5" /></>,
    users: <><path d="M16 20v-1.5a3.5 3.5 0 0 0-3.5-3.5h-5A3.5 3.5 0 0 0 4 18.5V20" /><circle cx="10" cy="7.5" r="3.5" /><path d="M16 4.4a3.5 3.5 0 0 1 0 6.8M20 20v-1.5a3.5 3.5 0 0 0-2.7-3.4" /></>,
    document: <><path d="M13.5 3.5H6A2 2 0 0 0 4 5.5v13A2 2 0 0 0 6 20.5h12a2 2 0 0 0 2-2V10z" /><path d="M13 3.8v6.5h6.5M8 14h8M8 17h8" /></>,
    plane: <><path d="m21 3-7.2 18-3.6-7.2L3 10.2 21 3Z" /><path d="m10.2 13.8 4.5-4.5" /></>,
    permit: <><path d="M12 3.5 14.3 5l2.8-.1 1.1 2.6 2.3 1.6-.7 2.7.7 2.7-2.3 1.6-1.1 2.6-2.8-.1L12 20.5 9.7 19l-2.8.1-1.1-2.6-2.3-1.6.7-2.7-.7-2.7 2.3-1.6 1.1-2.6 2.8.1L12 3.5Z" /><path d="m9 12 2 2 4-4" /></>,
    shield: <><path d="M12 21s7-3.5 7-9V5l-7-2.5L5 5v7c0 5.5 7 9 7 9Z" /><path d="M9.5 12 11 13.5l3.5-3.5" /></>,
    home: <><path d="m3 10 9-7 9 7" /><path d="M5 9v11h14V9M9 20v-6h6v6" /></>,
    staff: <><circle cx="9" cy="8" r="3.2" /><path d="M3.5 20v-1.4A4.6 4.6 0 0 1 8.1 14h1.8a4.6 4.6 0 0 1 4.6 4.6V20" /><path d="M16 5.2a3.2 3.2 0 0 1 0 5.6M17 14.3a4.5 4.5 0 0 1 3.5 4.4V20" /></>,
    logs: <><path d="M5 4h14M5 8h14M5 12h9M5 16h9M5 20h14" /><circle cx="18" cy="15.5" r="2.5" /></>,
    plus: <><path d="M12 5v14M5 12h14" /></>,
    arrow: <><path d="M5 12h14M13 6l6 6-6 6" /></>,
    clock: <><circle cx="12" cy="12" r="9" /><path d="M12 7v5l3 2" /></>,
    database: <><ellipse cx="12" cy="5" rx="8" ry="3" /><path d="M4 5v14c0 1.7 3.6 3 8 3s8-1.3 8-3V5M4 12c0 1.7 3.6 3 8 3s8-1.3 8-3" /></>,
    activity: <><path d="M3 12h4l3-8 4 16 3-8h4" /></>,
    chevron: <><path d="m7 10 5 5 5-5" /></>,
    check: <><path d="m5 12 4 4L19 6" /></>,
  }

  return <svg {...common}>{drawings[name] || drawings.document}</svg>
}

function Sidebar({ activePage, onNavigate }) {
  return (
    <aside className="sidebar">
      <div className="brand-lockup">
        <div className="brand-mark">FN</div>
        <div className="brand-copy">
          <strong>FOREIGN NATIONALS</strong>
          <span>MANAGEMENT SYSTEM</span>
        </div>
      </div>

      <div className="sidebar-divider" />

      <nav className="sidebar-nav" aria-label="Main navigation">
        {navigation.map((group) => (
          <div className="nav-group" key={group.heading}>
            <div className="nav-heading">{group.heading}</div>
            {group.items.map((item) => (
              <button
                className={`nav-link ${activePage === item.id ? 'active' : ''}`}
                key={item.id}
                type="button"
                onClick={() => onNavigate(item.id)}
                aria-current={activePage === item.id ? 'page' : undefined}
              >
                <span className="nav-link-icon"><Icon name={item.icon} size={18} /></span>
                <span>{item.label}</span>
                {item.id === 'logs' && <span className="nav-link-tag">SQL</span>}
              </button>
            ))}
          </div>
        ))}
      </nav>

      <div className="sidebar-bottom">
        <div className="sidebar-help-icon"><Icon name="database" size={17} /></div>
        <div className="sidebar-help-copy">
          <strong>Database status</strong>
          <span><i className="status-dot pending" /> Connection pending</span>
        </div>
      </div>
      <div className="sidebar-version">PROJECT WORKSPACE <span>v1.0</span></div>
    </aside>
  )
}

function StatCard({ label, icon, accent }) {
  return (
    <article className="stat-card">
      <div className={`stat-icon ${accent}`}><Icon name={icon} size={19} /></div>
      <div className="stat-label">{label}</div>
      <div className="stat-value">—</div>
      <div className="stat-note"><span className="note-dot" /> Awaiting database connection</div>
    </article>
  )
}

function Dashboard({ onNavigate }) {
  return (
    <>
      <section className="stats-grid" aria-label="System statistics">
        <StatCard label="Registered Foreign Nationals" icon="users" accent="blue" />
        <StatCard label="Valid Travel Documents" icon="document" accent="violet" />
        <StatCard label="Today's Border Movements" icon="plane" accent="teal" />
        <StatCard label="Active Restrictions" icon="shield" accent="amber" />
      </section>

      <section className="dashboard-grid">
        <article className="panel activity-panel">
          <div className="panel-heading-row">
            <div>
              <h2>Recent system activity</h2>
              <p>Latest operations recorded by the application</p>
            </div>
            <button className="text-action" type="button" onClick={() => onNavigate('logs')}>
              View query logs <Icon name="arrow" size={15} />
            </button>
          </div>

          <div className="table-wrap">
            <table className="activity-table">
              <thead>
                <tr>
                  <th>ACTIVITY</th>
                  <th>STAFF MEMBER</th>
                  <th>DATE &amp; TIME</th>
                  <th>STATUS</th>
                </tr>
              </thead>
            </table>
            <div className="empty-state">
              <div className="empty-state-icon"><Icon name="activity" size={23} /></div>
              <strong>No activity to display yet</strong>
              <p>Activity will appear here after the application is connected to the database.</p>
            </div>
          </div>
        </article>

        <article className="panel connection-panel">
          <div className="panel-heading-row">
            <div>
              <h2>System status</h2>
              <p>Application components</p>
            </div>
            <span className="status-pill pending"><i className="status-dot pending" /> In setup</span>
          </div>

          <div className="connection-banner">
            <div className="connection-banner-icon"><Icon name="database" size={20} /></div>
            <div>
              <strong>Database not connected</strong>
              <span>Live data will appear when the API is configured.</span>
            </div>
          </div>

          <div className="component-list">
            <div className="component-row">
              <span className="component-indicator ready" />
              <div className="component-copy"><strong>Frontend</strong><span>React + Vite</span></div>
              <span className="component-status ready-text">Ready</span>
            </div>
            <div className="component-row">
              <span className="component-indicator pending" />
              <div className="component-copy"><strong>Backend API</strong><span>Node.js + Express</span></div>
              <span className="component-status pending-text">Pending</span>
            </div>
            <div className="component-row">
              <span className="component-indicator pending" />
              <div className="component-copy"><strong>Relational database</strong><span>PostgreSQL · Neon</span></div>
              <span className="component-status pending-text">Pending</span>
            </div>
          </div>
        </article>
      </section>

      <section className="quick-section">
        <div className="section-heading">
          <div>
            <h2>Quick actions</h2>
            <p>Go directly to a frequently used workspace</p>
          </div>
        </div>
        <div className="quick-grid">
          <button className="quick-card" type="button" onClick={() => onNavigate('foreigners')}>
            <span className="quick-icon blue"><Icon name="users" size={20} /></span>
            <span className="quick-copy"><strong>Register a foreign national</strong><small>Create a new personal record</small></span>
            <Icon name="arrow" size={17} />
          </button>
          <button className="quick-card" type="button" onClick={() => onNavigate('travel')}>
            <span className="quick-icon teal"><Icon name="plane" size={20} /></span>
            <span className="quick-copy"><strong>Record border movement</strong><small>Manage an entry or exit record</small></span>
            <Icon name="arrow" size={17} />
          </button>
          <button className="quick-card" type="button" onClick={() => onNavigate('documents')}>
            <span className="quick-icon violet"><Icon name="document" size={20} /></span>
            <span className="quick-copy"><strong>Manage travel documents</strong><small>Review passport information</small></span>
            <Icon name="arrow" size={17} />
          </button>
        </div>
      </section>
    </>
  )
}

function ModulePlaceholder({ page, onNavigate }) {
  return (
    <section className="module-placeholder panel">
      <div className="module-placeholder-icon"><Icon name={page.id === 'logs' ? 'logs' : page.icon} size={27} /></div>
      <span className="eyebrow">WORKSPACE SETUP</span>
      <h2>{page.title} workspace</h2>
      <p className="module-description">{page.description}</p>
      <div className="module-schema-note"><Icon name="database" size={17} /> {page.detail}</div>
      <p className="module-next-step">The page layout will be implemented next, then connected to the corresponding database operations.</p>
      <button className="primary-button" type="button" onClick={() => onNavigate('dashboard')}>
        <Icon name="dashboard" size={17} /> Back to dashboard
      </button>
    </section>
  )
}

function App() {
  const [activePage, setActivePage] = useState('dashboard')
  const [currentUser, setCurrentUser] = useState(null)
  const [loginOpen, setLoginOpen] = useState(false)

  useEffect(() => {
    let cancelled = false
    getCurrentUser()
      .then((result) => { if (!cancelled) setCurrentUser(result.user) })
      .catch(() => { if (!cancelled) setCurrentUser(null) })
    return () => { cancelled = true }
  }, [])

  async function handleSignOut() {
    try { await signOut() } catch { /* Clear local UI state even if the API is unavailable. */ }
    setCurrentUser(null)
    setActivePage('dashboard')
  }
  const page = pageInformation[activePage]
  const currentDate = new Intl.DateTimeFormat('en-GB', {
    day: '2-digit', month: 'long', year: 'numeric',
  }).format(new Date())

  return (
    <div className="app-shell">
      <Sidebar activePage={activePage} onNavigate={setActivePage} />

      <main className="main-area">
        <header className="topbar">
          <div className="breadcrumb"><span>Workspace</span><span className="breadcrumb-separator">/</span><strong>{page.title}</strong></div>
          <div className="topbar-right">
            <div className="date-display"><Icon name="clock" size={16} /><span>{currentDate}</span></div>
            <div className="preview-badge"><span className="preview-dot" /> UI Preview</div>
            {currentUser ? (
              <>
                <span className="auth-user-label">{currentUser.firstName} {currentUser.lastName}</span>
                <button className="auth-action" type="button" onClick={handleSignOut}>Sign out</button>
              </>
            ) : (
              <button className="auth-action" type="button" onClick={() => setLoginOpen(true)}>Sign in</button>
            )}
          </div>
        </header>

        <div className="page-content">
          <div className="page-heading">
            <div>
              <div className="page-kicker">FOREIGN NATIONALS MANAGEMENT SYSTEM</div>
              <h1>{page.title}</h1>
              <p>{page.description}</p>
            </div>
            {activePage === 'dashboard' && (
              <button className="primary-button" type="button" onClick={() => setActivePage('foreigners')}>
                <Icon name="plus" size={17} /> New record
              </button>
            )}
          </div>

          {activePage === 'dashboard'
            ? <Dashboard onNavigate={setActivePage} />
            : activePage === 'staff'
              ? <SystemUsers currentUser={currentUser} onSignIn={() => setLoginOpen(true)} />
              : activePage === 'foreigners'
                ? <Foreigners currentUser={currentUser} onSignIn={() => setLoginOpen(true)} />
                : <ModulePlaceholder page={{ ...page, id: activePage, icon: navigation.flatMap((group) => group.items).find((item) => item.id === activePage)?.icon }} onNavigate={setActivePage} />}

          <footer className="page-footer">
            <span>Foreign Nationals Management System</span>
            <span>Phase II · Web Application</span>
          </footer>
        </div>
      </main>
      <LoginDialog
        open={loginOpen}
        onClose={() => setLoginOpen(false)}
        onSuccess={(user) => { setCurrentUser(user); setLoginOpen(false) }}
      />
    </div>
  )
}

export default App
