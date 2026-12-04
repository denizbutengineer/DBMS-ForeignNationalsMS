require('dotenv').config();
const { Pool, types } = require('pg');
types.setTypeParser(1082, (value) => value); // DATE -> 'YYYY-MM-DD'

module.exports = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: process.env.DATABASE_SSL === 'true' ? { rejectUnauthorized: false } : false,
});
