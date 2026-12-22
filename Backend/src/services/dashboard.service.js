const { pool } = require('../config/db')

// All figures come from the API_INTERNAL.Operational_Statistics view (C.9).
async function getDashboardSummary() {
  const result = await pool.query(
    `SELECT
        AStats.Total_Foreigners AS "foreignNationals",
        AStats.Currently_Present_Foreigners AS "currentlyPresent",
        AStats.Total_Travel_Documents AS "totalTravelDocuments",
        AStats.Valid_Travel_Documents AS "validTravelDocuments",
        AStats.Total_Visas_And_Permits AS "totalVisasAndPermits",
        AStats.Valid_Visas_And_Permits AS "validVisasAndPermits",
        AStats.Total_Travel_Records AS "totalTravelRecords",
        AStats.Todays_Entries AS "todaysEntries",
        AStats.Todays_Exits AS "todaysExits",
        AStats.Active_Restriction_Decisions AS "activeRestrictions",
        AStats.Foreigners_With_Active_Restrictions AS "foreignersWithActiveRestrictions",
        AStats.Foreigners_With_Valid_Residency AS "foreignersWithValidResidency"
       FROM API_INTERNAL.Operational_Statistics AS AStats`,
  )
  const statistics = Object.fromEntries(
    Object.entries(result.rows[0]).map(([key, value]) => [key, Number(value)]),
  )
  statistics.todaysBorderMovements = statistics.todaysEntries + statistics.todaysExits

  return {
    statistics,
    // Kept for existing clients; every figure is always available now.
    availability: { foreigners: true, documents: true, travelRecords: true, restrictions: true },
  }
}

module.exports = { getDashboardSummary }
