const { Pool, types } = require('pg')

// DATE (OID 1082) stays as 'YYYY-MM-DD'; parsing it into a JS Date shifts the day in UTC+3.
types.setTypeParser(types.builtins.DATE, (value) => value)

const useConnectionString = Boolean(process.env.DATABASE_URL)
const sslEnabled = process.env.DB_SSL === 'true'

const poolConfig = useConnectionString
  ? { connectionString: process.env.DATABASE_URL }
  : {
      host: process.env.DB_HOST || '127.0.0.1',
      port: Number(process.env.DB_PORT || 5432),
      database: process.env.DB_NAME,
      user: process.env.DB_USER,
      password: process.env.DB_PASSWORD,
    }

if (sslEnabled) {
  poolConfig.ssl = {
    rejectUnauthorized: process.env.DB_SSL_REJECT_UNAUTHORIZED !== 'false',
  }
}

poolConfig.max = Number(process.env.DB_POOL_MAX || 10)
poolConfig.idleTimeoutMillis = 30000
poolConfig.connectionTimeoutMillis = 5000

const pool = new Pool(poolConfig)

pool.on('error', (error) => {
  console.error('Unexpected PostgreSQL pool error:', error)
})

module.exports = { pool }
