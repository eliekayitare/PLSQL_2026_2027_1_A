const oracledb = require("oracledb");
const { getConnection } = require("../config/database");

async function getForecasts(userId) {
    let connection;
    let resultSet;

    try {
        connection = await getConnection();

        const result = await connection.execute(
            `SELECT
                FORECAST_ID,
                FORECAST_MONTH,
                MODEL_NAME,
                FORECAST_VALUE,
                MAE,
                RMSE,
                TRAINING_END_MONTH,
                EVALUATION_PERIODS,
                SMOOTHING_ALPHA,
                CREATED_AT
             FROM EVOLUA_SALES_FORECAST
             ORDER BY FORECAST_MONTH DESC, FORECAST_VALUE DESC`,
            {},
            { outFormat: oracledb.OUT_FORMAT_OBJECT }
        );

        return result.rows;
    } finally {
        if (resultSet) await resultSet.close();
        if (connection) await connection.close();
    }
}

async function generateForecast(userId, alpha = 0.3) {
    let connection;
    let resultSet;

    try {
        connection = await getConnection();

        const result = await connection.execute(
            `BEGIN
                PKG_SALES_FORECASTING.GENERATE_FORECAST(
                    P_USER_ID => :userId,
                    P_ALPHA => :alpha,
                    P_RESULT => :result
                );
            END;`,
            {
                userId,
                alpha,
                result: {
                    dir: oracledb.BIND_OUT,
                    type: oracledb.CURSOR
                }
            },
            { outFormat: oracledb.OUT_FORMAT_OBJECT }
        );

        resultSet = result.outBinds.result;

        return await resultSet.getRows(100);
    } finally {
        if (resultSet) await resultSet.close();
        if (connection) await connection.close();
    }
}

async function getForecastAccuracy(userId) {
    let connection;

    try {
        connection = await getConnection();

        const result = await connection.execute(
            `SELECT
                MODEL_NAME,
                AVG(MAE) AS AVERAGE_MAE,
                AVG(RMSE) AS AVERAGE_RMSE,
                MAX(TRAINING_END_MONTH) AS TRAINING_END_MONTH,
                COUNT(*) AS FORECAST_COUNT
             FROM EVOLUA_SALES_FORECAST
             GROUP BY MODEL_NAME
             ORDER BY AVG(RMSE) ASC`,
            {},
            { outFormat: oracledb.OUT_FORMAT_OBJECT }
        );

        return result.rows;
    } finally {
        if (connection) await connection.close();
    }
}

module.exports = {
    getForecasts,
    generateForecast,
    getForecastAccuracy
};