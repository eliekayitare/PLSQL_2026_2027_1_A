const oracledb = require("oracledb");
const { getConnection } = require("../config/database");

const MOVING_AVERAGE_MODEL = "THREE_MONTH_MOVING_AVERAGE_UNITS";
const EXPONENTIAL_SMOOTHING_MODEL = "SIMPLE_EXPONENTIAL_SMOOTHING_UNITS";

function createDataError(message) {
    const error = new Error(message);
    error.statusCode = 422;
    return error;
}

function dateKey(value) {
    const date = value instanceof Date ? value : new Date(value);

    if (Number.isNaN(date.getTime())) {
        throw createDataError("Sales history contains an invalid month.");
    }

    return date.getFullYear() * 12 + date.getMonth();
}

function monthString(value) {
    const date = value instanceof Date ? value : new Date(value);

    if (Number.isNaN(date.getTime())) {
        throw createDataError("Sales history contains an invalid month.");
    }

    return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-01`;
}

function monthAfter(value) {
    const date = value instanceof Date ? value : new Date(value);
    return `${date.getFullYear() + (date.getMonth() === 11 ? 1 : 0)}-${String(
        (date.getMonth() + 1) % 12 + 1
    ).padStart(2, "0")}-01`;
}

function getContiguousTail(monthlyDemand) {
    const tail = [];

    for (let index = monthlyDemand.length - 1; index >= 0; index -= 1) {
        const row = monthlyDemand[index];

        if (
            tail.length > 0 &&
            dateKey(tail[0].SALES_MONTH) - dateKey(row.SALES_MONTH) !== 1
        ) {
            break;
        }

        tail.unshift(row);
    }

    if (tail.length < 4) {
        throw createDataError(
            "At least four consecutive completed months of recorded sales are required to evaluate and generate a forecast."
        );
    }

    return tail;
}

function movingAverage(values) {
    const observations = values.slice(-3);
    return observations.reduce((total, value) => total + value, 0) / observations.length;
}

function exponentialSmoothing(values, alpha) {
    let level = values[0];

    for (let index = 1; index < values.length; index += 1) {
        level = alpha * values[index] + (1 - alpha) * level;
    }

    return level;
}

function getEvaluation(actuals, alpha) {
    const movingErrors = [];
    const smoothingErrors = [];
    const evaluationStart = Math.max(3, actuals.length - 3);

    for (let index = evaluationStart; index < actuals.length; index += 1) {
        const movingPrediction = movingAverage(actuals.slice(0, index));
        const smoothingPrediction = exponentialSmoothing(
            actuals.slice(0, index),
            alpha
        );

        movingErrors.push(actuals[index] - movingPrediction);
        smoothingErrors.push(actuals[index] - smoothingPrediction);
    }

    function metrics(errors) {
        return {
            mae: errors.reduce((total, error) => total + Math.abs(error), 0) /
                errors.length,
            rmse: Math.sqrt(
                errors.reduce((total, error) => total + error ** 2, 0) /
                    errors.length
            )
        };
    }

    return {
        periods: movingErrors.length,
        movingAverage: metrics(movingErrors),
        exponentialSmoothing: metrics(smoothingErrors)
    };
}

async function getMonthlyDemand(connection) {
    const result = await connection.execute(
        `SELECT
            TRUNC(TRANSACTION_DATE, 'MM') AS SALES_MONTH,
            SUM(QTY_SOLD) AS ACTUAL_DEMAND
         FROM SALES
         WHERE TRANSACTION_DATE < TRUNC(SYSDATE, 'MM')
           AND NVL(IS_RETURN, 0) = 0
           AND NVL(QTY_SOLD, 0) > 0
         GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
         ORDER BY SALES_MONTH`,
        {},
        { outFormat: oracledb.OUT_FORMAT_OBJECT }
    );

    return result.rows;
}

async function getForecasts() {
    let connection;

    try {
        connection = await getConnection();
        const forecastResult = await connection.execute(
            `SELECT
                    F.FORECAST_ID,
                    F.FORECAST_MONTH,
                    F.MODEL_NAME,
                    F.FORECAST_VALUE,
                    F.MAE,
                    F.RMSE,
                    F.TRAINING_END_MONTH,
                    F.EVALUATION_PERIODS,
                    F.SMOOTHING_ALPHA,
                    F.CREATED_AT,
                    A.ACTUAL_DEMAND
                 FROM EVOLUA_SALES_FORECAST F
                 LEFT JOIN (
                    SELECT
                        TRUNC(TRANSACTION_DATE, 'MM') AS SALES_MONTH,
                        SUM(QTY_SOLD) AS ACTUAL_DEMAND
                    FROM SALES
                    WHERE TRANSACTION_DATE < TRUNC(SYSDATE, 'MM')
                      AND NVL(IS_RETURN, 0) = 0
                      AND NVL(QTY_SOLD, 0) > 0
                    GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
                 ) A
                   ON A.SALES_MONTH = TRUNC(F.FORECAST_MONTH, 'MM')
                 WHERE F.MODEL_NAME IN (
                    :movingAverageModel,
                    :exponentialSmoothingModel
                 )
                 ORDER BY F.FORECAST_MONTH DESC, F.MODEL_NAME`,
            {
                movingAverageModel: MOVING_AVERAGE_MODEL,
                exponentialSmoothingModel: EXPONENTIAL_SMOOTHING_MODEL
            },
            { outFormat: oracledb.OUT_FORMAT_OBJECT }
        );
        const historyResult = await getMonthlyDemand(connection);

        return {
            forecasts: forecastResult.rows,
            historicalDemand: historyResult
        };
    } finally {
        if (connection) await connection.close();
    }
}

async function generateForecast(userId, alpha = 0.3) {
    if (!Number.isFinite(alpha) || alpha <= 0 || alpha > 1) {
        const error = new Error(
            "Alpha must be a number greater than 0 and less than or equal to 1."
        );
        error.statusCode = 400;
        throw error;
    }

    let connection;

    try {
        connection = await getConnection();
        const history = await getMonthlyDemand(connection);
        const months = getContiguousTail(history);
        const actuals = months.map((row) => Number(row.ACTUAL_DEMAND));
        const evaluation = getEvaluation(actuals, alpha);
        const forecastMonth = monthAfter(months[months.length - 1].SALES_MONTH);
        const trainingEndMonth = monthString(months[months.length - 1].SALES_MONTH);
        const forecasts = [
            {
                forecastMonth,
                modelName: MOVING_AVERAGE_MODEL,
                forecastValue: movingAverage(actuals),
                mae: evaluation.movingAverage.mae,
                rmse: evaluation.movingAverage.rmse,
                alpha: null
            },
            {
                forecastMonth,
                modelName: EXPONENTIAL_SMOOTHING_MODEL,
                forecastValue: exponentialSmoothing(actuals, alpha),
                mae: evaluation.exponentialSmoothing.mae,
                rmse: evaluation.exponentialSmoothing.rmse,
                alpha
            }
        ];

        for (const forecast of forecasts) {
            await connection.execute(
                `MERGE INTO EVOLUA_SALES_FORECAST T
                 USING (
                    SELECT
                        TO_DATE(:forecastMonth, 'YYYY-MM-DD') AS FORECAST_MONTH,
                        :modelName AS MODEL_NAME
                    FROM DUAL
                 ) S
                 ON (
                    T.FORECAST_MONTH = S.FORECAST_MONTH
                    AND T.MODEL_NAME = S.MODEL_NAME
                 )
                 WHEN MATCHED THEN UPDATE SET
                    T.FORECAST_VALUE = :forecastValue,
                    T.MAE = :mae,
                    T.RMSE = :rmse,
                    T.TRAINING_END_MONTH =
                        TO_DATE(:trainingEndMonth, 'YYYY-MM-DD'),
                    T.EVALUATION_PERIODS = :evaluationPeriods,
                    T.SMOOTHING_ALPHA = :alpha,
                    T.CREATED_BY = :userId,
                    T.CREATED_AT = SYSTIMESTAMP
                 WHEN NOT MATCHED THEN INSERT (
                    FORECAST_MONTH,
                    MODEL_NAME,
                    FORECAST_VALUE,
                    MAE,
                    RMSE,
                    TRAINING_END_MONTH,
                    EVALUATION_PERIODS,
                    SMOOTHING_ALPHA,
                    CREATED_BY
                 ) VALUES (
                    S.FORECAST_MONTH,
                    S.MODEL_NAME,
                    :forecastValue,
                    :mae,
                    :rmse,
                    TO_DATE(:trainingEndMonth, 'YYYY-MM-DD'),
                    :evaluationPeriods,
                    :alpha,
                    :userId
                 )`,
                {
                    forecastMonth: forecast.forecastMonth,
                    modelName: forecast.modelName,
                    forecastValue: forecast.forecastValue,
                    mae: forecast.mae,
                    rmse: forecast.rmse,
                    trainingEndMonth,
                    evaluationPeriods: evaluation.periods,
                    alpha: {
                        val: forecast.alpha,
                        type: oracledb.NUMBER
                    },
                    userId
                },
                { bindByName: true }
            );
        }

        await connection.commit();

        return forecasts.map((forecast) => ({
            ...forecast,
            trainingEndMonth,
            evaluationPeriods: evaluation.periods
        }));
    } catch (error) {
        if (connection) await connection.rollback();
        throw error;
    } finally {
        if (connection) await connection.close();
    }
}

async function getForecastAccuracy() {
    let connection;

    try {
        connection = await getConnection();
        const result = await connection.execute(
            `WITH ACTUALS AS (
                SELECT
                    TRUNC(TRANSACTION_DATE, 'MM') AS SALES_MONTH,
                    SUM(QTY_SOLD) AS ACTUAL_DEMAND
                FROM SALES
                WHERE TRANSACTION_DATE < TRUNC(SYSDATE, 'MM')
                  AND NVL(IS_RETURN, 0) = 0
                  AND NVL(QTY_SOLD, 0) > 0
                GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
             )
             SELECT
                F.MODEL_NAME,
                COUNT(*) AS EVALUATION_PERIODS,
                AVG(ABS(F.FORECAST_VALUE - A.ACTUAL_DEMAND)) AS MAE,
                SQRT(AVG(POWER(F.FORECAST_VALUE - A.ACTUAL_DEMAND, 2))) AS RMSE
             FROM EVOLUA_SALES_FORECAST F
             JOIN ACTUALS A
               ON A.SALES_MONTH = TRUNC(F.FORECAST_MONTH, 'MM')
             WHERE F.MODEL_NAME IN (
                :movingAverageModel,
                :exponentialSmoothingModel
             )
             GROUP BY F.MODEL_NAME
             ORDER BY RMSE, F.MODEL_NAME`,
            {
                movingAverageModel: MOVING_AVERAGE_MODEL,
                exponentialSmoothingModel: EXPONENTIAL_SMOOTHING_MODEL
            },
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
    getForecastAccuracy,
    getContiguousTail,
    getEvaluation
};
