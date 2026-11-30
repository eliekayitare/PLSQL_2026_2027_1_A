
const oracledb = require("oracledb");
const { getConnection } = require("../config/database");


async function executeCursorProcedure(procedureName, userId, extraBinds = {}) {
    let connection;
    let resultSet;

    try {
        connection = await getConnection();

        const parameters = Object.entries(extraBinds).map(
            ([key, config]) => `${config.procedureName} => :${key}`
        );

        parameters.unshift("P_USER_ID => :userId");
        parameters.push("P_RESULT => :result");

        const binds = { userId };

        for (const [key, config] of Object.entries(extraBinds)) {
            binds[key] = {
                dir: config.dir,
                type: config.type,
                val: config.val
            };
        }

        binds.result = {
            dir: oracledb.BIND_OUT,
            type: oracledb.CURSOR
        };

        const result = await connection.execute(
    `BEGIN PKG_DASHBOARD_ANALYTICS.${procedureName}(
        ${parameters.join(", ")}
    ); END;`,
    binds,
    {
        outFormat: oracledb.OUT_FORMAT_OBJECT
    }
);
        resultSet = result.outBinds.result;

        return await resultSet.getRows(1000);
    } finally {
        if (resultSet) await resultSet.close();
        if (connection) await connection.close();
    }
}


async function getKpis(userId) {
    return executeCursorProcedure("GET_KPI_SUMMARY", userId);
}

async function getMonthlySales(userId) {
    return executeCursorProcedure("GET_MONTHLY_SALES", userId);
}

async function getTopProducts(userId, limit = 10) {
    return executeCursorProcedure("GET_TOP_PRODUCTS", userId, {
        limit: {
            procedureName: "P_LIMIT",
            val: Number(limit),
            dir: oracledb.BIND_IN,
            type: oracledb.NUMBER
        }
    });
}

async function getStorePerformance(userId) {
    return executeCursorProcedure("GET_STORE_PERFORMANCE", userId);
}

async function getInventorySummary(userId, asOfDate) {
    return executeCursorProcedure("GET_INVENTORY_SUMMARY", userId, {
        asOfDate: {
            procedureName: "P_AS_OF_DATE",
            val: asOfDate ? new Date(asOfDate) : null,
            dir: oracledb.BIND_IN,
            type: oracledb.DATE
        }
    });
}

async function getLowestStock(userId, limit = 20, asOfDate) {
    return executeCursorProcedure("GET_LOWEST_STOCK", userId, {
        limit: {
            procedureName: "P_LIMIT",
            val: Number(limit),
            dir: oracledb.BIND_IN,
            type: oracledb.NUMBER
        },
        asOfDate: {
            procedureName: "P_AS_OF_DATE",
            val: asOfDate ? new Date(asOfDate) : null,
            dir: oracledb.BIND_IN,
            type: oracledb.DATE
        }
    });
}

module.exports = {
    getKpis,
    getMonthlySales,
    getTopProducts,
    getStorePerformance,
    getInventorySummary,
    getLowestStock
};
