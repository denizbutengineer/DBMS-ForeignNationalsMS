module.exports = (err, req, res, next) => {
  console.error(err.message);
  const map = {
    '23502': [400, 'A required field is missing'],
    '23503': [409, 'Record is referenced by other data, or references a missing record'],
    '23505': [409, 'Duplicate value'],
    '23514': [400, 'A value violates a rule (check constraint)'],
    '22P02': [400, 'Invalid value format'],
    '22007': [400, 'Invalid date format'],
  };
  const [status, message] = map[err.code] || [500, 'Internal server error'];
  res.status(status).json({ error: message });
};