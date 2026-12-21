import { useEffect, useState } from 'react'
import { getQueryLogs } from '../../services/queryLogsService'
import './QueryLogs.css'

function formatTimestamp(value) {
  if (!value) return '—'
  return String(value).replace('T', ' ').replace(/\.\d+(?=Z?$)/, '').replace(/Z$/, ' UTC')
}

export default function QueryLogs({ currentUser, onSignIn }) {
  const [result, setResult] = useState({ items: [], pagination: { page: 1, total: 0, totalPages: 1 } })
  const [search, setSearch] = useState('')
  const [staffId, setStaffId] = useState('')
  const [dateFrom, setDateFrom] = useState('')
  const [dateTo, setDateTo] = useState('')
  const [page, setPage] = useState(1)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    if (!currentUser || currentUser.role !== 'Admin') return undefined
    let active = true
    getQueryLogs({ search, staffId, dateFrom, dateTo, page, limit: 20 })
      .then((data) => { if (active) { setResult({ items: data.items || [], pagination: data.pagination || { page: 1, total: 0, totalPages: 1 } }); setError('') } })
      .catch((err) => { if (active) setError(err.message || 'Query logs could not be loaded.') })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [currentUser, search, staffId, dateFrom, dateTo, page])

  if (!currentUser) return <section className="querylogs-panel"><div className="querylogs-empty"><h2>Sign-in required</h2><p>Sign in to inspect query logs.</p><button onClick={onSignIn}>Sign in</button></div></section>
  if (currentUser.role !== 'Admin') return <section className="querylogs-panel"><div className="querylogs-empty"><h2>Administrator access required</h2><p>Only administrators can view SQL query logs.</p></div></section>

  return (
    <section className="querylogs-panel">
      <div className="querylogs-toolbar">
        <input value={search} onChange={(e) => { setLoading(true); setSearch(e.target.value); setPage(1) }} placeholder="Search SQL statement..." aria-label="Search SQL statement" />
        <input value={staffId} onChange={(e) => { setLoading(true); setStaffId(e.target.value); setPage(1) }} placeholder="Staff ID" aria-label="Filter by Staff ID" inputMode="numeric" />
        <label className="querylogs-date-filter"><span>From</span><input type="date" value={dateFrom} max={dateTo || undefined} onChange={(e) => { setLoading(true); setDateFrom(e.target.value); setPage(1) }} aria-label="Filter from date" /></label>
        <label className="querylogs-date-filter"><span>To</span><input type="date" value={dateTo} min={dateFrom || undefined} onChange={(e) => { setLoading(true); setDateTo(e.target.value); setPage(1) }} aria-label="Filter to date" /></label>
      </div>
      {error && <div className="querylogs-error" role="alert">{error}</div>}
      <div className="querylogs-table-wrap"><table className="querylogs-table">
        <thead><tr><th>STAFF ID</th><th>SEQUENCE</th><th>EXECUTED SQL</th><th>EXECUTED AT</th></tr></thead>
        <tbody>
          {loading ? <tr><td colSpan="4">Loading query logs…</td></tr>
            : (result.items || []).length === 0 ? <tr><td colSpan="4">No query logs found.</td></tr>
              : result.items.map((item) => <tr key={`${item.staffId}-${item.sequenceNo}`}><td>{item.staffId}</td><td>{item.sequenceNo}</td><td><code>{item.query}</code></td><td>{formatTimestamp(item.executedAt)}</td></tr>)}
        </tbody>
      </table></div>
      <div className="querylogs-pagination"><span>{result.pagination.total} entries</span><div><button disabled={page <= 1 || loading} onClick={() => { setLoading(true); setPage((value) => value - 1) }}>Previous</button><button disabled={page >= result.pagination.totalPages || loading} onClick={() => { setLoading(true); setPage((value) => value + 1) }}>Next</button></div></div>
    </section>
  )
}
