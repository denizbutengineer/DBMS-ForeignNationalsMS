// Prints the scrypt hash for FNMS_NEW_PASSWORD without connecting to the database.
// Use the output with database/queries/set_user_password.sql.
const { hashPassword } = require('../src/utils/password')

async function main() {
  const password = process.env.FNMS_NEW_PASSWORD
  if (!password) throw new Error('Set FNMS_NEW_PASSWORD before running this script.')
  process.stdout.write(`${await hashPassword(password)}\n`)
}

main()
  .catch((error) => {
    console.error(error.message)
    process.exitCode = 1
  })
  .finally(() => {
    delete process.env.FNMS_NEW_PASSWORD
  })
