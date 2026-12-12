const pool = require('../config/db');

// Only these columns can be written from the API
const FIELDS = ['first_name', 'last_name', 'date_of_birth', 'nationality', 'gender'];

async function list() {
  const { rows } = await pool.query('SELECT * FROM foreigners ORDER BY foreigner_id');
  return rows;
}

async function getById(id) {
  const { rows } = await pool.query('SELECT * FROM foreigners WHERE foreigner_id = $1', [id]);
  return rows[0];
}

async function create(data) {
  const cols = FIELDS.filter((f) => data[f] !== undefined);
  const params = cols.map((_, i) => `$${i + 1}`);
  const { rows } = await pool.query(
    `INSERT INTO foreigners (${cols.join(', ')}) VALUES (${params.join(', ')}) RETURNING *`,
    cols.map((c) => data[c])
  );
  return rows[0];
}

async function update(id, data) {
  const cols = FIELDS.filter((f) => data[f] !== undefined);
  if (cols.length === 0) return getById(id);
  const sets = cols.map((c, i) => `${c} = $${i + 1}`);
  const { rows } = await pool.query(
    `UPDATE foreigners SET ${sets.join(', ')} WHERE foreigner_id = $${cols.length + 1} RETURNING *`,
    [...cols.map((c) => data[c]), id]
  );
  return rows[0];
}

async function remove(id) {
  const { rows } = await pool.query(
    'DELETE FROM foreigners WHERE foreigner_id = $1 RETURNING *', [id]
  );
  return rows[0];
}

module.exports = { list, getById, create, update, remove };