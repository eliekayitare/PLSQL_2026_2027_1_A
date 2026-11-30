
const oracledb = require("oracledb");
require("dotenv").config();

let pool;

async function connectDatabase() {
    try {
        pool = await oracledb.createPool({
            user: process.env.ORACLE_USER,
            password: process.env.ORACLE_PASSWORD,
            connectString: process.env.ORACLE_CONNECT_STRING,
            poolMin: 1,
            poolMax: 5,
            poolIncrement: 1
        });

        console.log("Connected to Oracle Database successfully.");
    } catch (error) {
        console.error("Oracle connection failed:", error.message);
        throw error;
    }
}

async function getConnection() {
    if (!pool) {
        throw new Error("Database connection pool is not initialized.");
    }

    return await pool.getConnection();
}

async function closeDatabase() {
    if (pool) {
        await pool.close(10);
        pool = null;
        console.log("Oracle connection pool closed.");
    }
}

module.exports = {
    connectDatabase,
    getConnection,
    closeDatabase
};
