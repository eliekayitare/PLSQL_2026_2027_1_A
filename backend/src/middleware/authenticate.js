const jwt = require("jsonwebtoken");
const oracledb = require("oracledb");
const { getConnection } = require("../config/database");

async function authenticate(req, res, next) {
    try {
        const authorization = req.headers.authorization;

        if (!authorization || !authorization.startsWith("Bearer ")) {
            return res.status(401).json({
                success: false,
                message: "Authentication token is required."
            });
        }

        const token = authorization.split(" ")[1];

        if (!process.env.JWT_SECRET) {
            throw new Error("JWT_SECRET is not configured.");
        }

        const decoded = jwt.verify(token, process.env.JWT_SECRET);

        let connection;

        try {
            connection = await getConnection();

            const result = await connection.execute(
                `SELECT
                    U.USER_ID,
                    U.USERNAME,
                    U.IS_ACTIVE,
                    R.ROLE_NAME
                 FROM APP_USERS U
                 JOIN APP_ROLES R ON R.ROLE_ID = U.ROLE_ID
                 WHERE U.USER_ID = :userId`,
                { userId: Number(decoded.sub) },
                { outFormat: oracledb.OUT_FORMAT_OBJECT }
            );

            if (result.rows.length === 0 || result.rows[0].IS_ACTIVE !== "Y") {
                return res.status(401).json({
                    success: false,
                    message: "Your account is unavailable or inactive."
                });
            }

            const user = result.rows[0];

            req.user = {
                userId: user.USER_ID,
                username: user.USERNAME,
                role: user.ROLE_NAME
            };
        } finally {
            if (connection) {
                await connection.close();
            }
        }

        next();
    } catch (error) {
        if (
            error.name === "JsonWebTokenError" ||
            error.name === "TokenExpiredError"
        ) {
            return res.status(401).json({
                success: false,
                message: "Invalid or expired authentication token."
            });
        }

        next(error);
    }
}

module.exports = authenticate;