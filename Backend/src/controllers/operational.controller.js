const service = require('../services/operational.service')

function asyncRoute(fn) {
  return (req, res, next) => Promise.resolve(fn(req, res, next)).catch((error) => {
    if (error.code === '23505') { error.status = 409; error.message = 'A record with the same unique value already exists.' }
    if (error.code === '23503' || error.code === '23514') { error.status = 400; error.message = 'The record conflicts with a database relationship or validation rule.' }
    next(error)
  })
}

function createResourceController(resourceKey, idParam = 'id', secondaryParam = null) {
  return {
    list: asyncRoute(async (req, res) => {
      const result = await service.listResource(resourceKey, req.query)
      res.json(result)
    }),
    get: asyncRoute(async (req, res) => {
      const item = await service.getResource(resourceKey, req.params[idParam], secondaryParam ? req.params[secondaryParam] : undefined)
      if (!item) return res.status(404).json({ error: 'NOT_FOUND', message: 'Record not found.' })
      return res.json({ item })
    }),
    create: asyncRoute(async (req, res) => {
      const payload = service.validatePayload(resourceKey, req.body)
      const item = await service.createResource(resourceKey, payload)
      return res.status(201).json({ item })
    }),
    update: asyncRoute(async (req, res) => {
      const payload = service.validatePayload(resourceKey, req.body, { partial: true })
      const item = await service.updateResource(resourceKey, req.params[idParam], secondaryParam ? req.params[secondaryParam] : undefined, payload)
      if (!item) return res.status(404).json({ error: 'NOT_FOUND', message: 'Record not found.' })
      return res.json({ item })
    }),
  }
}

async function permitTypes(_req, res, next) {
  try { return res.json({ items: await service.listPermitTypes() }) }
  catch (error) { return next(error) }
}

module.exports = { createResourceController, permitTypes }
