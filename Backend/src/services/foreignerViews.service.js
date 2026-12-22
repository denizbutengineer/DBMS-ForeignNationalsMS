const { pool } = require('../config/db')

function notFound() {
  const error = new Error('Foreign national not found.')
  error.status = 404
  error.publicCode = 'NOT_FOUND'
  return error
}

async function assertForeignerExists(foreignerId) {
  const result = await pool.query('SELECT 1 FROM ENTITY.Foreigners WHERE Foreigner_ID = $1', [foreignerId])
  if (!result.rowCount) throw notFound()
}

// C.2 - every entry/exit of one foreigner, newest first.
async function getTravelHistory(foreignerId, { page, limit }) {
  await assertForeignerExists(foreignerId)
  const count = await pool.query(
    'SELECT COUNT(*)::int AS total FROM API_INTERNAL.Foreigner_Travel_History WHERE Foreigner_ID = $1',
    [foreignerId],
  )
  const rows = await pool.query(
    `SELECT
        AHistory.Travel_Record_ID::text AS "travelRecordId",
        AHistory.Entry_Date_Time AS "entryDateTime",
        AHistory.Entered_Border_Line AS "enteredBorderLine",
        AHistory.Exit_Date_Time AS "exitDateTime",
        AHistory.Exit_Border_Line AS "exitBorderLine",
        AHistory.Document_ID::text AS "documentId",
        AHistory.Serial_Number AS "serialNumber",
        AHistory.Entry_Staff_ID::text AS "entryStaffId",
        AHistory.Exit_Staff_ID::text AS "exitStaffId"
       FROM API_INTERNAL.Foreigner_Travel_History AS AHistory
      WHERE AHistory.Foreigner_ID = $1
      ORDER BY AHistory.Entry_Date_Time DESC
      LIMIT $2 OFFSET $3`,
    [foreignerId, limit, (page - 1) * limit],
  )
  const total = count.rows[0].total
  return {
    foreignerId: String(foreignerId),
    items: rows.rows,
    pagination: { page, limit, total, totalPages: Math.max(1, Math.ceil(total / limit)) },
  }
}

// C.8 flags plus the records behind them (C.1, C.3, C.4, C.5) for the border officer screen.
async function getCheckpoint(foreignerId) {
  const overview = await pool.query(
    `SELECT
        ACheck.Foreigner_ID::text AS "foreignerId",
        ACheck.First_Name AS "firstName",
        ACheck.Last_Name AS "lastName",
        ACheck.Nationality AS "nationality",
        ACheck.Has_Valid_Document = 1 AS "hasValidDocument",
        ACheck.Has_Valid_Permit = 1 AS "hasValidPermit",
        ACheck.Has_Active_Restriction = 1 AS "hasActiveRestriction",
        ACheck.Is_Currently_Present = 1 AS "isCurrentlyPresent"
       FROM API_INTERNAL.Border_Checkpoint_Overview AS ACheck
      WHERE ACheck.Foreigner_ID = $1`,
    [foreignerId],
  )
  if (!overview.rowCount) throw notFound()

  const [documents, permits, restrictions, openTravel] = await Promise.all([
    pool.query(
      `SELECT ADocument.Document_ID::text AS "documentId", ADocument.Serial_Number AS "serialNumber",
              ADocument.Document_Type AS "documentType", ADocument.Issued_Country AS "issuedCountry",
              ADocument.Expiration_Date AS "expirationDate"
         FROM API_INTERNAL.Travel_Document_Status AS ADocument
        WHERE ADocument.Foreigner_ID = $1 AND ADocument.Is_Valid = 1
        ORDER BY ADocument.Expiration_Date DESC`,
      [foreignerId],
    ),
    pool.query(
      `SELECT APermit.Visa_Permit_ID::text AS "visaPermitId", APermit.Type_Name AS "permitType",
              APermit.Category AS "category", APermit.Valid_From AS "validFrom", APermit.Valid_Until AS "validUntil"
         FROM API_INTERNAL.Visa_Permit_Status AS APermit
        WHERE APermit.Foreigner_ID = $1 AND APermit.Is_Valid = 1
        ORDER BY APermit.Valid_Until DESC`,
      [foreignerId],
    ),
    pool.query(
      `SELECT ARestriction.Restriction_Decision_No::text AS "restrictionDecisionNo",
              ARestriction.Restriction_Code AS "restrictionCode", ARestriction.Reason AS "reason",
              ARestriction.Imposed_Date AS "imposedDate", ARestriction.Expiry_Date AS "expiryDate"
         FROM API_INTERNAL.Active_Restrictions AS ARestriction
        WHERE ARestriction.Foreigner_ID = $1
        ORDER BY ARestriction.Imposed_Date DESC`,
      [foreignerId],
    ),
    pool.query(
      `SELECT APresent.Travel_Record_ID::text AS "travelRecordId", APresent.Entry_Date_Time AS "entryDateTime",
              APresent.Entered_Border_Line AS "enteredBorderLine"
         FROM API_INTERNAL.Currently_Present_Foreigners AS APresent
        WHERE APresent.Foreigner_ID = $1`,
      [foreignerId],
    ),
  ])

  const flags = overview.rows[0]
  const entryBlockers = []
  if (!flags.hasValidDocument) entryBlockers.push('NO_VALID_DOCUMENT')
  if (flags.hasActiveRestriction) entryBlockers.push('ACTIVE_RESTRICTION')
  if (flags.isCurrentlyPresent) entryBlockers.push('ALREADY_PRESENT')

  return {
    ...flags,
    canEnter: entryBlockers.length === 0,
    canExit: flags.isCurrentlyPresent,
    entryBlockers,
    openTravelRecord: openTravel.rows[0] || null,
    validDocuments: documents.rows,
    validPermits: permits.rows,
    activeRestrictions: restrictions.rows,
  }
}

module.exports = { getTravelHistory, getCheckpoint }
