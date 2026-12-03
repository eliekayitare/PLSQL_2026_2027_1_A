const express = require("express");
const authenticate = require("../middleware/authenticate");
const chatbotController = require("../controllers/chatbot.controller");

const router = express.Router();

router.post("/questions", authenticate, chatbotController.askQuestion);
router.delete(
    "/conversations/:conversationId",
    authenticate,
    chatbotController.clearConversation
);

module.exports = router;
