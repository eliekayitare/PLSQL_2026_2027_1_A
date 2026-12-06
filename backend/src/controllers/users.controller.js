const userService = require("../services/user.service");

async function listUsers(req, res, next) {
  try {
    const data = await userService.listUsers(req.user);
    return res.status(200).json({ success: true, data });
  } catch (error) {
    return next(error);
  }
}

async function listRoles(req, res, next) {
  try {
    const data = await userService.listRoles(req.user);
    return res.status(200).json({ success: true, data });
  } catch (error) {
    return next(error);
  }
}

async function createUser(req, res, next) {
  try {
    const data = await userService.createUser(req.user, req.body);
    return res.status(201).json({
      success: true,
      message: "User created successfully.",
      data,
    });
  } catch (error) {
    return next(error);
  }
}

async function updateUser(req, res, next) {
  try {
    const data = await userService.updateUser(
      req.user,
      req.params.userId,
      req.body
    );
    return res.status(200).json({
      success: true,
      message: "User updated successfully.",
      data,
    });
  } catch (error) {
    return next(error);
  }
}

module.exports = { listUsers, listRoles, createUser, updateUser };
