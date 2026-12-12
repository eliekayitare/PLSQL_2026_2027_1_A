const oracledb = require("oracledb");
const { getConnection } = require("../config/database");

const MOVING_AVERAGE_MODEL = "THREE_MONTH_MOVING_AVERAGE";
const LINEAR_REGRESSION_MODEL = "LINEAR_REGRESSION";
const TARGETS = {
    SALES_QUANTITY: "SALES_QUANTITY",
    SALES_AMOUNT: "SALES_AMOUNT"
};
const HORIZONS = [1, 3, 6, 9, 12];
const REQUIRED_TEST_MONTHS = 12;
const MINIMUM_TRAINING_MONTHS = 3;
const REQUIRED_FORECAST_COLUMNS = [
    "TARGET_NAME",
    "FORECAST_HORIZON",
    "TRAINING_START_MONTH",
    "EVALUATION_START_MONTH",
    "EVALUATION_END_MONTH",
    "IS_SELECTED",
    "PRODUCT_ID",
    "STORE_ID"
];
const REQUIRED_FORECAST_KEY = [
    "FORECAST_MONTH",
    "MODEL_NAME",
    "TARGET_NAME_KEY",
    "FORECAST_HORIZON_KEY",
    "PRODUCT_ID_KEY",
    "STORE_ID_KEY"
];

function createDataError(message) {
    const error = new Error(message);
    error.statusCode = 422;
    return error;
}

function dateKey(value) {
    const date = value instanceof Date ? value : new Date(value);
    if (Number.isNaN(date.getTime())) throw createDataError("Sales history contains an invalid month.");
    return date.getFullYear() * 12 + date.getMonth();
}

function monthString(value) {
    const date = value instanceof Date ? value : new Date(value);
    if (Number.isNaN(date.getTime())) throw createDataError("Sales history contains an invalid month.");
    return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-01`;
}

function monthAfter(value, offset = 1) {
    const date = value instanceof Date ? value : new Date(value);
    const result = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() + offset, 1));
    return monthString(result);
}

function getContiguousTailRows(monthlyData) {
    const tail = [];
    for (let index = monthlyData.length - 1; index >= 0; index -= 1) {
        const row = monthlyData[index];
        if (tail.length > 0 && dateKey(tail[0].SALES_MONTH) - dateKey(row.SALES_MONTH) !== 1) break;
        tail.unshift(row);
    }
    return tail;
}

function getHistoryCoverage(monthlyData) {
    const tail = getContiguousTailRows(monthlyData);
    const evaluationMonths = Math.min(
        REQUIRED_TEST_MONTHS,
        Math.max(0, tail.length - MINIMUM_TRAINING_MONTHS)
    );
    return {
        totalMonths: monthlyData.length,
        consecutiveMonths: tail.length,
        minimumRequiredForForecast: MINIMUM_TRAINING_MONTHS + 1,
        minimumRequiredForTwelveMonthEvaluation:
            MINIMUM_TRAINING_MONTHS + REQUIRED_TEST_MONTHS,
        canGenerate: tail.length >= MINIMUM_TRAINING_MONTHS + 1,
        requiredTwelveMonthEvaluationAvailable:
            tail.length >= MINIMUM_TRAINING_MONTHS + REQUIRED_TEST_MONTHS,
        fallbackEvaluationMonths: evaluationMonths,
        firstConsecutiveMonth: tail.length ? monthString(tail[0].SALES_MONTH) : null,
        latestMonth: tail.length ? monthString(tail[tail.length - 1].SALES_MONTH) : null
    };
}

async function getForecastStorageStatus(connection) {
    const result = await connection.execute(
        `SELECT COLUMN_NAME
           FROM USER_TAB_COLUMNS
          WHERE TABLE_NAME = 'EVOLUA_SALES_FORECAST'
            AND COLUMN_NAME IN (${REQUIRED_FORECAST_COLUMNS.map((_, index) => `:column${index}`).join(", ")})`,
        Object.fromEntries(
            REQUIRED_FORECAST_COLUMNS.map((column, index) => [`column${index}`, column])
        ),
        { outFormat: oracledb.OUT_FORMAT_OBJECT, bindByName: true }
    );
    const availableColumns = new Set(result.rows.map(row => row.COLUMN_NAME));
    const missingColumns = REQUIRED_FORECAST_COLUMNS.filter(
        column => !availableColumns.has(column)
    );
    const keyResult = await connection.execute(
        `SELECT CC.COLUMN_NAME
           FROM USER_CONSTRAINTS C
           JOIN USER_CONS_COLUMNS CC
             ON CC.CONSTRAINT_NAME = C.CONSTRAINT_NAME
            AND CC.TABLE_NAME = C.TABLE_NAME
          WHERE C.TABLE_NAME = 'EVOLUA_SALES_FORECAST'
            AND C.CONSTRAINT_NAME = 'UQ_EVOLUA_FORECAST_MODEL'
            AND C.CONSTRAINT_TYPE = 'U'
          ORDER BY CC.POSITION`,
        {},
        { outFormat: oracledb.OUT_FORMAT_OBJECT, bindByName: true }
    );
    const forecastKey = keyResult.rows.map(row => row.COLUMN_NAME);
    const forecastKeyReady =
        forecastKey.length === REQUIRED_FORECAST_KEY.length &&
        REQUIRED_FORECAST_KEY.every((column, index) => forecastKey[index] === column);
    return {
        ready: missingColumns.length === 0 && forecastKeyReady,
        missingColumns,
        missingConstraints: forecastKeyReady ? [] : ["UQ_EVOLUA_FORECAST_MODEL"],
        migration: "backend/database/migrations/20261211_forecasting_alert_extensions.sql"
    };
}

function normalizeScopeId(value, label) {
    if (value === undefined || value === null || value === "") return null;
    const id = Number(value);
    if (!Number.isSafeInteger(id) || id <= 0) {
        throw Object.assign(new Error(`${label} must be a positive integer.`), { statusCode: 400 });
    }
    return id;
}

function normalizeHorizon(value) {
    if (value === undefined || value === null || value === "") return null;
    const horizon = Number(value);
    if (!HORIZONS.includes(horizon)) {
        throw Object.assign(new Error("Forecast horizon must be 1, 3, 6, 9, or 12 months."), { statusCode: 400 });
    }
    return horizon;
}

function getContiguousTail(monthlyData) {
    const tail = getContiguousTailRows(monthlyData);
    if (tail.length < MINIMUM_TRAINING_MONTHS + 1) {
        const monthNoun = tail.length === 1 ? "month is" : "months are";
        throw createDataError(
            `Only ${tail.length} consecutive completed sales ${monthNoun} available. At least 4 are required to train the models and evaluate them on one shared test month.`
        );
    }
    return tail;
}

function movingAverage(values) {
    const observations = values.slice(-3);
    return observations.reduce((total, value) => total + value, 0) / observations.length;
}

function linearRegression(values) {
    const n = values.length;
    const sumX = n * (n - 1) / 2;
    const sumY = values.reduce((total, value) => total + value, 0);
    const sumXX = values.reduce((total, value, index) => total + index * index, 0);
    const sumXY = values.reduce((total, value, index) => total + index * value, 0);
    const denominator = n * sumXX - sumX * sumX;
    if (denominator === 0) return values[n - 1] || 0;
    const slope = (n * sumXY - sumX * sumY) / denominator;
    const intercept = (sumY - slope * sumX) / n;
    return intercept + slope * n;
}

function metrics(errors) {
    if (!errors.length) return { mae: 0, rmse: 0 };
    return {
        mae: errors.reduce((total, error) => total + Math.abs(error), 0) / errors.length,
        rmse: Math.sqrt(errors.reduce((total, error) => total + error * error, 0) / errors.length)
    };
}

function getEvaluation(actuals) {
    if (!Array.isArray(actuals) || actuals.length < MINIMUM_TRAINING_MONTHS + 1) {
        const available = Array.isArray(actuals) ? actuals.length : 0;
        const monthNoun = available === 1 ? "month is" : "months are";
        throw createDataError(
            `Only ${available} consecutive completed sales ${monthNoun} available. At least 4 are required to train the models and evaluate them on one shared test month.`
        );
    }
    const periods = Math.min(
        REQUIRED_TEST_MONTHS,
        actuals.length - MINIMUM_TRAINING_MONTHS
    );
    const testStart = actuals.length - periods;
    const movingErrors = [];
    const regressionErrors = [];
    const testObservations = [];
    for (let index = testStart; index < actuals.length; index += 1) {
        const training = actuals.slice(0, index);
        const movingPrediction = movingAverage(training);
        const regressionPrediction = linearRegression(training);
        const movingError = actuals[index] - movingPrediction;
        const regressionError = actuals[index] - regressionPrediction;
        movingErrors.push(movingError);
        regressionErrors.push(regressionError);
        testObservations.push({
            index,
            actual: actuals[index],
            movingAverage: {
                predicted: movingPrediction,
                error: movingError
            },
            linearRegression: {
                predicted: regressionPrediction,
                error: regressionError
            }
        });
    }
    const movingAverageMetrics = metrics(movingErrors);
    const linearRegressionMetrics = metrics(regressionErrors);
    const selectedModel =
        movingAverageMetrics.mae < linearRegressionMetrics.mae ||
        (movingAverageMetrics.mae === linearRegressionMetrics.mae &&
            movingAverageMetrics.rmse <= linearRegressionMetrics.rmse)
            ? MOVING_AVERAGE_MODEL
            : LINEAR_REGRESSION_MODEL;
    return {
        periods,
        evaluationType: periods === REQUIRED_TEST_MONTHS
            ? "REQUIRED_12_MONTH_CHRONOLOGICAL"
            : "SHORTER_CHRONOLOGICAL_FALLBACK",
        requiredTwelveMonthEvaluationAvailable: periods === REQUIRED_TEST_MONTHS,
        evaluationStartIndex: testStart,
        testObservations,
        movingAverage: movingAverageMetrics,
        linearRegression: linearRegressionMetrics,
        selectedModel
    };
}

function recursiveMovingAverageForecast(values, horizon) {
    const future = [];
    const working = [...values];
    for (let index = 0; index < horizon; index += 1) {
        const prediction = Math.max(0, movingAverage(working));
        future.push(prediction);
        working.push(prediction);
    }
    return future;
}

function linearRegressionForecast(values, horizon) {
    const n = values.length;
    const sumX = n * (n - 1) / 2;
    const sumY = values.reduce((total, value) => total + value, 0);
    const sumXX = values.reduce((total, value, index) => total + index * index, 0);
    const sumXY = values.reduce((total, value, index) => total + index * value, 0);
    const denominator = n * sumXX - sumX * sumX;
    const slope = denominator === 0 ? 0 : (n * sumXY - sumX * sumY) / denominator;
    const intercept = (sumY - slope * sumX) / n;
    return Array.from({ length: horizon }, (_, index) => Math.max(0, intercept + slope * (n + index)));
}

async function getMonthlyHistory(connection, target, productId = null, storeId = null) {
    const targetExpression =
        target === TARGETS.SALES_AMOUNT
            ? "SUM(NVL(SALES_AMOUNT, 0))"
            : "SUM(NVL(QTY_SOLD, 0))";
    const result = await connection.execute(
        `SELECT
            TRUNC(TRANSACTION_DATE, 'MM') AS SALES_MONTH,
            ${targetExpression} AS TARGET_VALUE
         FROM SALES
         WHERE TRANSACTION_DATE < TRUNC(SYSDATE, 'MM')
           AND NVL(IS_RETURN, 0) = 0
           AND (:productId IS NULL OR PRODUCT_ID = :productId)
           AND (:storeId IS NULL OR STORE_ID = :storeId)
         GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
         ORDER BY SALES_MONTH`,
        {
            productId: { val: productId, type: oracledb.NUMBER },
            storeId: { val: storeId, type: oracledb.NUMBER }
        },
        { outFormat: oracledb.OUT_FORMAT_OBJECT, bindByName: true }
    );
    return result.rows;
}

async function getForecasts(options = {}) {
    const target = options.target || TARGETS.SALES_QUANTITY;
    if (!Object.values(TARGETS).includes(target)) {
        throw Object.assign(new Error("Forecast target must be SALES_QUANTITY or SALES_AMOUNT."), { statusCode: 400 });
    }
    const productId = normalizeScopeId(options.productId, "Product ID");
    const storeId = normalizeScopeId(options.storeId, "Store ID");
    const horizon = normalizeHorizon(options.horizon);
    const connection = await getConnection();
    try {
        const targetExpression =
            target === TARGETS.SALES_AMOUNT
                ? "SUM(NVL(SALES_AMOUNT, 0))"
                : "SUM(NVL(QTY_SOLD, 0))";
        const forecastResult = await connection.execute(
            `SELECT F.*, A.TARGET_VALUE AS ACTUAL_DEMAND
               FROM EVOLUA_SALES_FORECAST F
               LEFT JOIN (
                    SELECT TRUNC(TRANSACTION_DATE, 'MM') SALES_MONTH,
                           ${targetExpression} TARGET_VALUE
                      FROM SALES
                     WHERE NVL(IS_RETURN, 0) = 0
                       AND (:productId IS NULL OR PRODUCT_ID = :productId)
                       AND (:storeId IS NULL OR STORE_ID = :storeId)
                     GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
               ) A ON A.SALES_MONTH = TRUNC(F.FORECAST_MONTH, 'MM')
              WHERE F.MODEL_NAME IN (:movingAverage, :linearRegression)
                AND F.TARGET_NAME = :target
                AND (:horizon IS NULL OR F.FORECAST_HORIZON = :horizon)
                AND (:productId IS NULL OR F.PRODUCT_ID = :productId)
                AND (:storeId IS NULL OR F.STORE_ID = :storeId)
              ORDER BY F.FORECAST_MONTH DESC, F.MODEL_NAME`,
            {
                movingAverage: MOVING_AVERAGE_MODEL,
                linearRegression: LINEAR_REGRESSION_MODEL,
                target,
                horizon: { val: horizon, type: oracledb.NUMBER },
                productId: { val: productId, type: oracledb.NUMBER },
                storeId: { val: storeId, type: oracledb.NUMBER }
            },
            { outFormat: oracledb.OUT_FORMAT_OBJECT, bindByName: true }
        );
        const quantityHistory = await getMonthlyHistory(connection, target, productId, storeId);
        return {
            forecasts: forecastResult.rows,
            historicalDemand: quantityHistory.map(row => ({
                ...row,
                ACTUAL_DEMAND: row.TARGET_VALUE
            })),
            historyCoverage: getHistoryCoverage(quantityHistory),
            forecastStorage: await getForecastStorageStatus(connection)
        };
    } finally {
        await connection.close();
    }
}

async function generateForecast(
    userId,
    horizon = 1,
    target = TARGETS.SALES_QUANTITY,
    scope = {}
) {
    const normalizedHorizon = Number(horizon);
    if (!HORIZONS.includes(normalizedHorizon)) {
        throw Object.assign(new Error("Forecast horizon must be 1, 3, 6, 9, or 12 months."), { statusCode: 400 });
    }
    if (!Object.values(TARGETS).includes(target)) {
        throw Object.assign(new Error("Forecast target must be SALES_QUANTITY or SALES_AMOUNT."), { statusCode: 400 });
    }
    const productId = normalizeScopeId(scope.productId, "Product ID");
    const storeId = normalizeScopeId(scope.storeId, "Store ID");
    const connection = await getConnection();
    try {
        const storageStatus = await getForecastStorageStatus(connection);
        if (!storageStatus.ready) {
            const error = new Error(
                `Forecast storage is not ready. Apply ${storageStatus.migration}; missing columns: ${storageStatus.missingColumns.join(", ") || "none"}; incompatible or missing constraints: ${storageStatus.missingConstraints.join(", ") || "none"}. No forecast was saved.`
            );
            error.statusCode = 503;
            throw error;
        }
        const history = getContiguousTail(
            await getMonthlyHistory(connection, target, productId, storeId)
        );
        const actuals = history.map(row => Number(row.TARGET_VALUE));
        const evaluation = getEvaluation(actuals);
        const trainingEnd = history[history.length - 1].SALES_MONTH;
        const evaluationStart = monthString(history[evaluation.evaluationStartIndex].SALES_MONTH);
        const evaluationEnd = monthString(trainingEnd);

        const movingValues = recursiveMovingAverageForecast(actuals, normalizedHorizon);
        const regressionValues = linearRegressionForecast(actuals, normalizedHorizon);
        const selectedModel = evaluation.selectedModel;
        const evaluationMonths = evaluation.testObservations.map(observation => ({
            month: monthString(history[observation.index].SALES_MONTH),
            actual: observation.actual,
            movingAverage: observation.movingAverage,
            linearRegression: observation.linearRegression
        }));

        const predictions = [];
        for (let step = 0; step < horizon; step += 1) {
            const forecastMonth = monthAfter(trainingEnd, step + 1);
            for (const model of [
                { name: MOVING_AVERAGE_MODEL, value: movingValues[step], metrics: evaluation.movingAverage },
                { name: LINEAR_REGRESSION_MODEL, value: regressionValues[step], metrics: evaluation.linearRegression }
            ]) {
                predictions.push({
                    forecastMonth,
                    modelName: model.name,
                    forecastValue: Math.max(0, Number(model.value.toFixed(2))),
                    mae: model.metrics.mae,
                    rmse: model.metrics.rmse,
                    target,
                    horizon: normalizedHorizon,
                    productId,
                    storeId,
                    trainingStart: monthString(history[0].SALES_MONTH),
                    trainingEnd: monthString(trainingEnd),
                    evaluationStart,
                    evaluationEnd,
                    selected: model.name === selectedModel ? "Y" : "N"
                });
            }
        }

        for (const forecast of predictions) {
            await connection.execute(
                `MERGE INTO EVOLUA_SALES_FORECAST T
                 USING (SELECT TO_DATE(:forecastMonth, 'YYYY-MM-DD') FORECAST_MONTH,
                               :modelName MODEL_NAME,
                               :targetName TARGET_NAME,
                               :horizon FORECAST_HORIZON,
                               :productId PRODUCT_ID,
                               :storeId STORE_ID
                          FROM DUAL) S
                 ON (T.FORECAST_MONTH=S.FORECAST_MONTH AND T.MODEL_NAME=S.MODEL_NAME
                     AND (T.TARGET_NAME=S.TARGET_NAME OR
                          (T.TARGET_NAME IS NULL AND S.TARGET_NAME IS NULL))
                     AND (T.FORECAST_HORIZON=S.FORECAST_HORIZON OR
                          (T.FORECAST_HORIZON IS NULL AND S.FORECAST_HORIZON IS NULL))
                     AND (T.PRODUCT_ID=S.PRODUCT_ID OR
                          (T.PRODUCT_ID IS NULL AND S.PRODUCT_ID IS NULL))
                     AND (T.STORE_ID=S.STORE_ID OR
                          (T.STORE_ID IS NULL AND S.STORE_ID IS NULL)))
                 WHEN MATCHED THEN UPDATE SET
                    T.FORECAST_VALUE=:forecastValue, T.MAE=:mae, T.RMSE=:rmse,
                    T.TRAINING_START_MONTH=TO_DATE(:trainingStart,'YYYY-MM-DD'),
                    T.TRAINING_END_MONTH=TO_DATE(:trainingEnd,'YYYY-MM-DD'),
                    T.EVALUATION_START_MONTH=TO_DATE(:evaluationStart,'YYYY-MM-DD'),
                    T.EVALUATION_END_MONTH=TO_DATE(:evaluationEnd,'YYYY-MM-DD'),
                    T.EVALUATION_PERIODS=:evaluationPeriods, T.IS_SELECTED=:selected,
                    T.CREATED_BY=:userId, T.CREATED_AT=SYSTIMESTAMP
                 WHEN NOT MATCHED THEN INSERT (
                    FORECAST_MONTH, MODEL_NAME, FORECAST_VALUE, MAE, RMSE,
                    TRAINING_START_MONTH, TRAINING_END_MONTH, EVALUATION_START_MONTH,
                    EVALUATION_END_MONTH, EVALUATION_PERIODS, TARGET_NAME,
                    FORECAST_HORIZON, IS_SELECTED, PRODUCT_ID, STORE_ID, CREATED_BY
                 ) VALUES (
                    S.FORECAST_MONTH,S.MODEL_NAME,:forecastValue,:mae,:rmse,
                    TO_DATE(:trainingStart,'YYYY-MM-DD'),TO_DATE(:trainingEnd,'YYYY-MM-DD'),
                    TO_DATE(:evaluationStart,'YYYY-MM-DD'),TO_DATE(:evaluationEnd,'YYYY-MM-DD'),
                    :evaluationPeriods,S.TARGET_NAME,S.FORECAST_HORIZON,:selected,
                    S.PRODUCT_ID,S.STORE_ID,:userId
                 )`,
                {
                    forecastMonth: forecast.forecastMonth,
                    modelName: forecast.modelName,
                    targetName: forecast.target,
                    horizon: forecast.horizon,
                    productId: { val: forecast.productId, type: oracledb.NUMBER },
                    storeId: { val: forecast.storeId, type: oracledb.NUMBER },
                    forecastValue: forecast.forecastValue,
                    mae: forecast.mae,
                    rmse: forecast.rmse,
                    trainingStart: forecast.trainingStart,
                    trainingEnd: forecast.trainingEnd,
                    evaluationStart: forecast.evaluationStart,
                    evaluationEnd: forecast.evaluationEnd,
                    evaluationPeriods: evaluation.periods,
                    selected: forecast.selected,
                    userId
                },
                { outFormat: oracledb.OUT_FORMAT_OBJECT }
            );
        }
        await connection.commit();
        return {
            target,
            horizon: normalizedHorizon,
            productId,
            storeId,
            trainingPeriod: { start: monthString(history[0].SALES_MONTH), end: monthString(trainingEnd) },
            evaluationPeriod: {
                type: evaluation.evaluationType,
                requiredTwelveMonthEvaluationAvailable:
                    evaluation.requiredTwelveMonthEvaluationAvailable,
                start: evaluationStart,
                end: evaluationEnd,
                months: evaluation.periods
            },
            comparison: {
                movingAverage: evaluation.movingAverage,
                linearRegression: evaluation.linearRegression
            },
            evaluationMonths,
            selectedModel,
            forecasts: predictions
        };
    } catch (error) {
        await connection.rollback();
        throw error;
    } finally {
        await connection.close();
    }
}

async function getForecastAccuracy(options = {}) {
    const target = options.target || TARGETS.SALES_QUANTITY;
    if (!Object.values(TARGETS).includes(target)) {
        throw Object.assign(new Error("Forecast target must be SALES_QUANTITY or SALES_AMOUNT."), { statusCode: 400 });
    }
    const productId = normalizeScopeId(options.productId, "Product ID");
    const storeId = normalizeScopeId(options.storeId, "Store ID");
    const horizon = normalizeHorizon(options.horizon);
    const connection = await getConnection();
    try {
        const storageStatus = await getForecastStorageStatus(connection);
        if (!storageStatus.ready) return [];
        const result = await connection.execute(
            `WITH LATEST_EVALUATION AS (
                SELECT TARGET_NAME, FORECAST_HORIZON, PRODUCT_ID, STORE_ID,
                       MAX(TRAINING_END_MONTH) TRAINING_END_MONTH
                  FROM EVOLUA_SALES_FORECAST
                 WHERE MODEL_NAME IN (:movingAverage,:linearRegression)
                   AND TARGET_NAME = :target
                   AND (:horizon IS NULL OR FORECAST_HORIZON = :horizon)
                   AND (:productId IS NULL OR PRODUCT_ID = :productId)
                   AND (:storeId IS NULL OR STORE_ID = :storeId)
                 GROUP BY TARGET_NAME, FORECAST_HORIZON, PRODUCT_ID, STORE_ID
             )
             SELECT F.MODEL_NAME, F.TARGET_NAME, F.FORECAST_HORIZON,
                    F.PRODUCT_ID, F.STORE_ID, F.TRAINING_END_MONTH,
                    F.EVALUATION_PERIODS, MAX(F.MAE) MAE, MAX(F.RMSE) RMSE,
                    MAX(F.IS_SELECTED) IS_SELECTED
               FROM EVOLUA_SALES_FORECAST F
               JOIN LATEST_EVALUATION L
                 ON (L.TARGET_NAME = F.TARGET_NAME OR
                     (L.TARGET_NAME IS NULL AND F.TARGET_NAME IS NULL))
                AND (L.FORECAST_HORIZON = F.FORECAST_HORIZON OR
                     (L.FORECAST_HORIZON IS NULL AND F.FORECAST_HORIZON IS NULL))
                AND (L.PRODUCT_ID = F.PRODUCT_ID OR
                     (L.PRODUCT_ID IS NULL AND F.PRODUCT_ID IS NULL))
                AND (L.STORE_ID = F.STORE_ID OR
                     (L.STORE_ID IS NULL AND F.STORE_ID IS NULL))
                AND L.TRAINING_END_MONTH = F.TRAINING_END_MONTH
              WHERE F.MODEL_NAME IN (:movingAverage,:linearRegression)
                AND F.TARGET_NAME = :target
                AND (:horizon IS NULL OR F.FORECAST_HORIZON = :horizon)
                AND (:productId IS NULL OR F.PRODUCT_ID = :productId)
                AND (:storeId IS NULL OR F.STORE_ID = :storeId)
              GROUP BY F.MODEL_NAME,F.TARGET_NAME,F.FORECAST_HORIZON,
                       F.PRODUCT_ID,F.STORE_ID,F.TRAINING_END_MONTH,
                       F.EVALUATION_PERIODS
              ORDER BY F.TARGET_NAME,F.FORECAST_HORIZON,F.PRODUCT_ID,
                       F.STORE_ID,F.EVALUATION_PERIODS,F.MODEL_NAME`,
            {
                movingAverage: MOVING_AVERAGE_MODEL,
                linearRegression: LINEAR_REGRESSION_MODEL,
                target,
                horizon: { val: horizon, type: oracledb.NUMBER },
                productId: { val: productId, type: oracledb.NUMBER },
                storeId: { val: storeId, type: oracledb.NUMBER }
            },
            { outFormat: oracledb.OUT_FORMAT_OBJECT, bindByName: true }
        );
        return result.rows;
    } finally {
        await connection.close();
    }
}

module.exports = {
    MOVING_AVERAGE_MODEL,
    LINEAR_REGRESSION_MODEL,
    TARGETS,
    getContiguousTail,
    getHistoryCoverage,
    getForecastStorageStatus,
    normalizeScopeId,
    normalizeHorizon,
    getEvaluation,
    movingAverage,
    linearRegression,
    recursiveMovingAverageForecast,
    linearRegressionForecast,
    getForecasts,
    generateForecast,
    getForecastAccuracy
};
