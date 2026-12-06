const chatbotService = require("../services/chatbot.service");

async function askQuestion(req, res, next) {
    try {
        const data = await chatbotService.askQuestion(
            req.body?.question,
            req.user.userId,
            req.body?.conversationId,
            req.user.role
        );

        return res.status(200).json({
            success: true,
            data
        });
    } catch (error) {
        return next(error);
    }
}

async function clearConversation(req, res, next) {
    try {
        chatbotService.clearConversation(
            req.user.userId,
            req.params.conversationId
        );

        return res.status(200).json({
            success: true,
            data: { cleared: true }
        });
    } catch (error) {
        return next(error);
    }
}

module.exports = { askQuestion, clearConversation };
