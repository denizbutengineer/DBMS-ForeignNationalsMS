// Role groups; T.8 triggers and B.7/B.10-B.13 enforce the same groups in the database.
const ROLES = Object.freeze({
  ADMIN: 'Admin',
  BORDER_POLICE: 'Border Police',
  MIGRATION_OFFICER: 'Migration Officer',
  OFFICIAL: 'Official',
})

const ROLE_GROUPS = Object.freeze({
  // Foreigners, extra information and travel documents
  REGISTRATION: Object.freeze([ROLES.OFFICIAL, ROLES.BORDER_POLICE, ROLES.MIGRATION_OFFICER, ROLES.ADMIN]),
  // Border entry and exit
  BORDER: Object.freeze([ROLES.BORDER_POLICE, ROLES.MIGRATION_OFFICER, ROLES.ADMIN]),
  // Visas/permits, residency, restrictions and citizenship transition
  MIGRATION: Object.freeze([ROLES.MIGRATION_OFFICER, ROLES.ADMIN]),
  // Deletes, system users and query logs
  ADMIN: Object.freeze([ROLES.ADMIN]),
})

module.exports = { ROLES, ROLE_GROUPS }
