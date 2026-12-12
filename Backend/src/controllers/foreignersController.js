const service = require('../services/foreignersService');

function parseId(req, res) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    res.status(400).json({ error: 'Invalid id' });
    return null;
  }
  return id;
}

exports.list = async (req, res) => {
  res.json(await service.list());
};

exports.getOne = async (req, res) => {
  const id = parseId(req, res); if (id === null) return;
  const row = await service.getById(id);
  if (!row) return res.status(404).json({ error: 'Foreigner not found' });
  res.json(row);
};

exports.create = async (req, res) => {
  const body = req.body || {};
  if (!body.first_name || !body.last_name) {
    return res.status(400).json({ error: 'first_name and last_name are required' });
  }
  res.status(201).json(await service.create(body));
};

exports.update = async (req, res) => {
  const id = parseId(req, res); if (id === null) return;
  const row = await service.update(id, req.body || {});
  if (!row) return res.status(404).json({ error: 'Foreigner not found' });
  res.json(row);
};

exports.remove = async (req, res) => {
  const id = parseId(req, res); if (id === null) return;
  const row = await service.remove(id);
  if (!row) return res.status(404).json({ error: 'Foreigner not found' });
  res.json({ deleted: row });
};