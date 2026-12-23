const foreignersService = require('../services/foreigners.service')
const foreignerViews = require('../services/foreignerViews.service')
const {
  parseForeignerId,
  validateForeignerPayload,
  validateCitizenshipPayload,
  parseListOptions,
  splitPresence,
  presenceConflict,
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
    const { body, isPresent } = splitPresence(req.body)
    // A newly registered person has no open border entry, so only false is accepted.
    if (isPresent === true) throw presenceConflict()
    const payload = validateForeignerPayload(body)
    const foreigner = await foreignersService.insertForeigner(payload)
    return res.status(201).json({ foreigner })
  } catch (error) {
    return next(error)
  }
}

async function update(req, res, next) {
  try {
    const id = parseForeignerId(req.params.foreignerId)
    const { body, isPresent } = splitPresence(req.body)
    if (isPresent !== undefined) {
      // Accepted only when it matches the value derived from travel records.
      const current = await foreignersService.getForeignerById(id)
      if (!current) {
        return res.status(404).json({ error: 'NOT_FOUND', message: 'Foreign national not found.' })
      }
      if (current.isPresent !== null && current.isPresent !== isPresent) throw presenceConflict()
      if (Object.keys(body).length === 0) return res.json({ foreigner: current })
    }
    const payload = validateForeignerPayload(body, { partial: true })
    const foreigner = await foreignersService.updateForeigner(id, payload)
    if (!foreigner) {
      return res.status(404).json({ error: 'NOT_FOUND', message: 'Foreign national not found.' })
    }
    return res.json({ foreigner })
  } catch (error) {
    return next(error)
  }
}

// Irreversible: B.7 deletes the foreigner and every travel, permit, restriction and residency record.
async function citizenship(req, res, next) {
  try {
    const id = parseForeignerId(req.params.foreignerId)
    validateCitizenshipPayload(req.body)
    await foreignersService.processCitizenship(id)
    return res.json({ foreignerId: id, message: 'Citizenship transition completed. All foreign national records were removed.' })
  } catch (error) {
    return next(error)
  }
}

async function travelHistory(req, res, next) {
  try {
    const id = parseForeignerId(req.params.foreignerId)
    const page = Math.min(100000, Math.max(1, Number.parseInt(req.query.page, 10) || 1))
    const limit = Math.min(100, Math.max(1, Number.parseInt(req.query.limit, 10) || 20))
    return res.json(await foreignerViews.getTravelHistory(id, { page, limit }))
  } catch (error) {
    return next(error)
  }
}

async function checkpoint(req, res, next) {
  try {
    const id = parseForeignerId(req.params.foreignerId)
    return res.json({ checkpoint: await foreignerViews.getCheckpoint(id) })
  } catch (error) {
    return next(error)
  }
}

module.exports = { list, getById, create, update, citizenship, travelHistory, checkpoint }
