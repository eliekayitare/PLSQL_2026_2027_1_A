const authService = require("../services/auth.service");

async function login(req, res, next) {
    try {
        const { username, password } = req.body;

        const result = await authService.login(username, password);

        res.status(200).json({
            success: true,
            message: "Login successful.",
            data: result
        });
    } catch (error) {
        next(error);
    }
}

function getCurrentUser(req, res) {
    res.status(200).json({
        success: true,
        data: {
            userId: req.user.userId,
            username: req.user.username,
            role: req.user.role
        }
    });
}

module.exports = {
    login,
    getCurrentUser
};