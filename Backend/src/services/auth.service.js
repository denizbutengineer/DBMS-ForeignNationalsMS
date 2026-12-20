const { findUserForAuthentication } = require('./systemUsers.service')
const { verifyPassword } = require('../utils/password')

async function authenticateStaff(staffId, password) {
  const user = await findUserForAuthentication(staffId)
  if (!user) return null

  const validPassword = await verifyPassword(password, user.password_hash)
  if (!validPassword) return null

  return {
    staffId: String(user.staff_id),
    firstName: user.first_name,
    lastName: user.last_name,
    department: user.department,
    role: user.role,
  }
}

module.exports = { authenticateStaff }
