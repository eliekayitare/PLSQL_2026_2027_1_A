
require("dotenv").config();

const oracledb = require("oracledb");
const bcrypt = require("bcryptjs");
const readline = require("node:readline/promises");

async function main() {
    let connection;
    const rl = readline.createInterface({
        input: process.stdin,
        output: process.stdout
    });

    try {
        const username = (
            await rl.question("Administrator username: ")
        ).trim().toLowerCase();

        const password = await rl.question(
            "Enter new password (minimum 12 characters): "
        );

        if (password.length < 12) {
            throw new Error("Password must contain at least 12 characters.");
        }

        const confirmation = await rl.question("Confirm new password: ");

        if (password !== confirmation) {
            throw new Error("Passwords do not match.");
        }

        connection = await oracledb.getConnection({
            user: process.env.ORACLE_USER,
            password: process.env.ORACLE_PASSWORD,
            connectString: process.env.ORACLE_CONNECT_STRING
        });

        const hash = await bcrypt.hash(password, 12);

        const result = await connection.execute(
            `UPDATE APP_USERS U
             SET PASSWORD_HASH = :passwordHash
             WHERE LOWER(U.USERNAME) = :username
             AND EXISTS (
                 SELECT 1
                 FROM APP_ROLES R
                 WHERE R.ROLE_ID = U.ROLE_ID
                 AND R.ROLE_NAME = 'ADMIN'
             )`,
            {
                passwordHash: hash,
                username
            },
            { autoCommit: false }
        );

        if (result.rowsAffected !== 1) {
            await connection.rollback();
            throw new Error("Administrator not found. Password was not changed.");
        }

        await connection.commit();

        console.log("\nAdministrator password reset successfully.");

    } catch (error) {
        if (connection) {
            await connection.rollback();
        }

        console.error("\nPassword reset failed:", error.message);

    } finally {
        if (connection) await connection.close();
        rl.close();
    }
}

main();
