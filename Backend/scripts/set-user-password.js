const path = require('node:path')
require('dotenv').config({ path: path.resolve(__dirname, '../.env') })

const { pool } = require('../src/config/db')
const { getSystemUsersTable, updatePassword } = require('../src/services/systemUsers.service')
const { hashPassword } = require('../src/utils/password')

async function main() {
  const staffId = String(process.env.FNMS_STAFF_ID || '').trim()
  const password = process.env.FNMS_NEW_PASSWORD

  if (!/^\d+$/.test(staffId) || !password) {
    throw new Error('Set FNMS_STAFF_ID and FNMS_NEW_PASSWORD before running this script.')
  }

  await getSystemUsersTable()
  const passwordHash = await hashPassword(password)
  const updated = await updatePassword(staffId, passwordHash)

  if (!updated) throw new Error(`Staff ID ${staffId} was not found.`)
  console.log(`Password hash updated for Staff ID ${staffId}. The password itself was not logged.`)
}

main()
  .catch((error) => {
    console.error(error.message)
    process.exitCode = 1
  })
  .finally(async () => {
    await pool.end().catch(() => {})
    delete process.env.FNMS_NEW_PASSWORD
  })
