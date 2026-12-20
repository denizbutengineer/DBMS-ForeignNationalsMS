const systemUsersService = require('../services/systemUsers.service')
const { hashPassword } = require('../utils/password')

const ALLOWED_ROLES = ['Border Police', 'Migration Officer', 'Official', 'Admin']

function validationError(message) {
  const error = new Error(message)
  error.status = 400
  return error
}

function validateUserFields(body = {}, includePassword = false) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw validationError('A JSON object is required.')
  }
  const allowedFields = includePassword
    ? new Set(['firstName', 'lastName', 'department', 'role', 'password'])
    : new Set(['firstName', 'lastName', 'department', 'role'])
  const unknownFields = Object.keys(body).filter((field) => !allowedFields.has(field))
  if (unknownFields.length) throw validationError(`Unsupported fields: ${unknownFields.join(', ')}.`)

  const firstName = String(body.firstName ?? '').trim()
  const lastName = String(body.lastName ?? '').trim()
  const department = String(body.department ?? '').trim()
  const role = String(body.role ?? '').trim()

  if (!firstName || firstName.length > 100) throw validationError('First name is required and must not exceed 100 characters.')
  if (!lastName || lastName.length > 100) throw validationError('Last name is required and must not exceed 100 characters.')
  if (department.length > 100) throw validationError('Department must not exceed 100 characters.')
  if (!ALLOWED_ROLES.includes(role)) throw validationError('Select a valid system role.')

  const fields = { firstName, lastName, department, role }
  if (includePassword) fields.password = body.password
  return fields
}


function mapConflict(error) {
  if (error.code === '23505') {
    error.status = 409
    error.message = 'A staff account with the same unique value already exists.'
  }
  return error
}

function parseStaffId(value) {
  const id = String(value ?? '')
  if (!/^\d+$/.test(id) || id === '0') throw validationError('A valid Staff ID is required.')
  return id
}

async function list(req, res, next) {
  try {
    const page = Math.min(100000, Math.max(1, Number.parseInt(req.query.page, 10) || 1))
    const limit = Math.min(50, Math.max(1, Number.parseInt(req.query.limit, 10) || 10))
    const role = String(req.query.role || '').trim()
    if (role && !ALLOWED_ROLES.includes(role)) throw validationError('Invalid role filter.')

    const result = await systemUsersService.listSystemUsers({
      search: String(req.query.search || '').slice(0, 100),
      role,
      page,
      limit,
    })
    return res.json(result)
  } catch (error) {
    return next(error)
  }
}

async function create(req, res, next) {
  try {
    const fields = validateUserFields(req.body, true)
    if (typeof fields.password !== 'string') throw validationError('A password is required.')
    const passwordHash = await hashPassword(fields.password)
    const user = await systemUsersService.createSystemUser({ ...fields, passwordHash })
    return res.status(201).json({ user })
  } catch (error) {
    return next(mapConflict(error))
  }
}

async function update(req, res, next) {
  try {
    const staffId = parseStaffId(req.params.staffId)
    const fields = validateUserFields(req.body, false)
    if (staffId === String(req.user.staffId) && fields.role !== req.user.role) {
      throw validationError('You cannot change your own system role.')
    }

    if (fields.role !== 'Admin') {
      const targetUser = await systemUsersService.findPublicUserById(staffId)
      if (targetUser?.role === 'Admin') {
        const adminCount = await systemUsersService.countAdministrators()
        if (adminCount <= 1) {
          throw validationError('The last administrator account cannot be demoted.')
        }
      }
    }

    const user = await systemUsersService.updateSystemUser(staffId, fields)
    if (!user) return res.status(404).json({ error: 'NOT_FOUND', message: 'System user not found.' })
    return res.json({ user })
  } catch (error) {
    return next(mapConflict(error))
  }
}

async function changePassword(req, res, next) {
  try {
    const staffId = parseStaffId(req.params.staffId)
    const password = req.body?.password
    if (typeof password !== 'string') throw validationError('A new password is required.')
    const passwordHash = await hashPassword(password)
    const updated = await systemUsersService.updatePassword(staffId, passwordHash)
    if (!updated) return res.status(404).json({ error: 'NOT_FOUND', message: 'System user not found.' })
    return res.status(204).send()
  } catch (error) {
    return next(error)
  }
}

module.exports = { list, create, update, changePassword }
