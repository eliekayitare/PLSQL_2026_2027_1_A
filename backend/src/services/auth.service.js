const oracledb = require("oracledb");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const { getConnection } = require("../config/database");

function createError(message, statusCode) {
    const error = new Error(message);
    error.statusCode = statusCode;
    return error;
}

async function login(username, password) {
    if (!username || !password) {
        throw createError("Username and password are required.", 400);
    }

    const secret = process.env.JWT_SECRET;

    if (!secret) {
        throw createError("JWT_SECRET is not configured.", 500);
    }

    let connection;

    try {
        connection = await getConnection();

        const result = await connection.execute(
            `SELECT
                U.USER_ID,
                U.USERNAME,
                U.PASSWORD_HASH,
                U.FULL_NAME,
                U.EMAIL,
                U.IS_ACTIVE,
                R.ROLE_NAME
             FROM APP_USERS U
             JOIN APP_ROLES R ON R.ROLE_ID = U.ROLE_ID
             WHERE UPPER(U.USERNAME) = UPPER(:username)`,
            { username: username.trim() },
            { outFormat: oracledb.OUT_FORMAT_OBJECT }
        );

        if (result.rows.length === 0) {
            throw createError("Invalid username or password.", 401);
        }

        const user = result.rows[0];

        if (user.IS_ACTIVE !== "Y") {
            throw createError("This account is inactive. Contact an administrator.", 403);
        }

        const passwordMatches = await bcrypt.compare(
            password,
            user.PASSWORD_HASH || ""
        );

        if (!passwordMatches) {
            throw createError("Invalid username or password.", 401);
        }

        const token = jwt.sign(
            {
                sub: String(user.USER_ID),
                username: user.USERNAME,
                role: user.ROLE_NAME
            },
            secret,
            { expiresIn: process.env.JWT_EXPIRES_IN || "8h" }
        );

        return {
            token,
            user: {
                userId: user.USER_ID,
                username: user.USERNAME,
                fullName: user.FULL_NAME,
                email: user.EMAIL,
                role: user.ROLE_NAME
            }
        };
    } finally {
        if (connection) {
            await connection.close();
        }
    }
}

module.exports = { login };