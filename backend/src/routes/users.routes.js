const express = require("express");
const authenticate = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const usersController = require("../controllers/users.controller");

const router = express.Router();
router.use(authenticate, authorize("ADMIN"));

router.get("/roles", usersController.listRoles);
router.get("/", usersController.listUsers);
router.post("/", usersController.createUser);
router.patch("/:userId", usersController.updateUser);

module.exports = router;
