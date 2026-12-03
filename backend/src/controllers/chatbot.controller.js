const chatbotService = require("../services/chatbot.service");

async function askQuestion(req, res, next) {
    try {
        const data = await chatbotService.answerQuestion(
            req.body?.question,
            req.user.userId
        );

        return res.status(200).json({
            success: true,
            message: "EVOLUA assistant response generated from database records.",
            data
        });
    } catch (error) {
        return next(error);
    }
}

module.exports = { askQuestion };
