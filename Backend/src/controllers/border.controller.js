const borderService = require('../services/border.service')
const { validateEntryPayload, validateExitPayload } = require('../utils/borderValidation')

// The officer is always the signed-in user; the request body cannot choose another staff member.
async function entry(req, res, next) {
  try {
    const payload = validateEntryPayload(req.body)
    const item = await borderService.registerEntry(payload, req.user.staffId)
    return res.status(201).json({ item })
  } catch (error) {
    return next(error)
  }
}

async function exit(req, res, next) {
  try {
    const payload = validateExitPayload(req.body)
    const item = await borderService.registerExit(payload, req.user.staffId)
    return res.json({ item })
  } catch (error) {
    return next(error)
  }
}

module.exports = { entry, exit }
