const bcrypt = require("bcryptjs");
const adminRepository = require("../repositories/admin.repository");

const USER_ROLES = new Set([
  "ADMIN",
  "STOCK_MANAGER",
  "STOCK_CLERK",
  "ANALYST",
]);

function createError(message, statusCode) {
  const error = new Error(message);
  error.statusCode = statusCode;
  return error;
}

function requiredText(value, field, maximumLength) {
  if (
    typeof value !== "string" ||
    !value.trim() ||
    value.trim().length > maximumLength ||
    /[\u0000-\u001f\u007f]/.test(value)
  ) {
    throw createError(`${field} is required and must be at most ${maximumLength} characters.`, 400);
  }
  return value.trim();
}

function validateEmail(value) {
  const email = requiredText(value, "Email", 150);
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw createError("Enter a valid email address.", 400);
  }
  return email.toLowerCase();
}

async function roleByName(actorId, roleName) {
  if (!USER_ROLES.has(roleName)) {
    throw createError("The requested user role is not supported.", 400);
  }
  const roles = await adminRepository.listRoles(actorId);
  const role = roles.find(
    (item) => item.ROLE_NAME.toUpperCase() === roleName
  );
  if (!role) {
    throw createError("The requested user role is not configured in Oracle.", 400);
  }
  return role;
}

function requireAdmin(actor) {
  if (actor?.role !== "ADMIN") {
    throw createError("Administrator access is required.", 403);
  }
}

function parseUserId(value) {
  const userId = Number(value);
  if (!Number.isSafeInteger(userId) || userId <= 0) {
    throw createError("User ID must be a positive integer.", 400);
  }
  return userId;
}

async function listUsers(actor) {
  requireAdmin(actor);
  return adminRepository.listUsers(actor.userId);
}

async function listRoles(actor) {
  requireAdmin(actor);
  return adminRepository.listRoles(actor.userId);
}

async function createUser(actor, body = {}) {
  requireAdmin(actor);
  const username = requiredText(body.username, "Username", 50);
  const fullName = requiredText(body.fullName, "Full name", 150);
  const email = validateEmail(body.email);
  const password = requiredText(body.password, "Password", 128);
  const roleName = requiredText(body.roleName, "Role", 30).toUpperCase();

  if (!/^[A-Za-z0-9._-]{3,50}$/.test(username)) {
    throw createError("Username must use 3-50 letters, numbers, dots, underscores or hyphens.", 400);
  }
  if (password.length < 12) {
    throw createError("Password must contain at least 12 characters.", 400);
  }

  const role = await roleByName(actor.userId, roleName);
  if (await adminRepository.isUserIdentityTaken(username, email)) {
    throw createError("Username or email is already in use.", 409);
  }
  const passwordHash = await bcrypt.hash(password, 12);
  try {
    const userId = await adminRepository.createUser(actor.userId, {
      username,
      fullName,
      email,
      roleId: role.ROLE_ID,
      roleName,
      passwordHash,
    });
    return adminRepository.getUserById(actor.userId, userId);
  } catch (error) {
    if (Number(error.errorNum) === 1) {
      throw createError("Username or email is already in use.", 409);
    }
    throw error;
  }
}

async function updateUser(actor, userIdValue, body = {}) {
  requireAdmin(actor);
  const userId = parseUserId(userIdValue);
  const allowedFields = new Set([
    "fullName",
    "email",
    "roleName",
    "isActive",
    "password",
  ]);
  if (Object.keys(body).some((key) => !allowedFields.has(key))) {
    throw createError("The user update contains unsupported fields.", 400);
  }
  if (
    Number(actor.userId) === userId &&
    (Object.prototype.hasOwnProperty.call(body, "roleName") ||
      body.isActive === false)
  ) {
    throw createError("You cannot change your own role or deactivate your account.", 403);
  }

  const changes = {};
  if (Object.prototype.hasOwnProperty.call(body, "fullName")) {
    changes.fullName = requiredText(body.fullName, "Full name", 150);
  }
  if (Object.prototype.hasOwnProperty.call(body, "email")) {
    changes.email = validateEmail(body.email);
  }
  if (Object.prototype.hasOwnProperty.call(body, "roleName")) {
    changes.roleName = requiredText(body.roleName, "Role", 30).toUpperCase();
    const role = await roleByName(actor.userId, changes.roleName);
    changes.roleId = role.ROLE_ID;
  }
  if (Object.prototype.hasOwnProperty.call(body, "isActive")) {
    if (typeof body.isActive !== "boolean") {
      throw createError("isActive must be a boolean.", 400);
    }
    changes.isActive = body.isActive;
  }
  if (Object.prototype.hasOwnProperty.call(body, "password")) {
    const password = requiredText(body.password, "Password", 128);
    if (password.length < 12) {
      throw createError("Password must contain at least 12 characters.", 400);
    }
    changes.passwordHash = await bcrypt.hash(password, 12);
  }
  if (!Object.keys(changes).length) {
    throw createError("Provide at least one supported user change.", 400);
  }
  try {
    return await adminRepository.updateUser(actor.userId, userId, changes);
  } catch (error) {
    if (Number(error.errorNum) === 1) {
      throw createError("Email is already in use.", 409);
    }
    throw error;
  }
}

module.exports = {
  listUsers,
  listRoles,
  createUser,
  updateUser,
};
