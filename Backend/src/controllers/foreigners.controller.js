const foreignersService = require('../services/foreigners.service')
const {
  parseForeignerId,
  validateForeignerPayload,
  parseListOptions,
} = require('../utils/foreignersValidation')

async function list(req, res, next) {
  try {
    const options = parseListOptions(req.query)
    const result = await foreignersService.listForeigners(options)
    return res.json(result)
  } catch (error) {
    return next(error)
  }
}

async function getById(req, res, next) {
  try {
    const id = parseForeignerId(req.params.foreignerId)
    const foreigner = await foreignersService.getForeignerById(id)
    if (!foreigner) {
      return res.status(404).json({ error: 'NOT_FOUND', message: 'Foreign national not found.' })
    }
    return res.json({ foreigner })
  } catch (error) {
    return next(error)
  }
}

async function create(req, res, next) {
  try {
    const payload = validateForeignerPayload(req.body)
    const foreigner = await foreignersService.insertForeigner(payload)
    return res.status(201).json({ foreigner })
  } catch (error) {
    if (error.code === '23505') {
      error.status = 409
      error.message = 'A record with the same unique identifier already exists.'
    }
    return next(error)
  }
}

async function update(req, res, next) {
  try {
    const id = parseForeignerId(req.params.foreignerId)
    const payload = validateForeignerPayload(req.body, { partial: true })
    const foreigner = await foreignersService.updateForeigner(id, payload)
    if (!foreigner) {
      return res.status(404).json({ error: 'NOT_FOUND', message: 'Foreign national not found.' })
    }
    return res.json({ foreigner })
  } catch (error) {
    if (error.code === '23505') {
      error.status = 409
      error.message = 'A record with the same unique identifier already exists.'
    }
    return next(error)
  }
}

module.exports = { list, getById, create, update }
