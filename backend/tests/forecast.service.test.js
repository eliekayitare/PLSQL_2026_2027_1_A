const {
    getContiguousTail,
    getHistoryCoverage,
    getForecastStorageStatus,
    getEvaluation,
    normalizeScopeId,
    normalizeHorizon,
    recursiveMovingAverageForecast,
    linearRegressionForecast
} = require("../src/services/forecast.service");

function monthRow(month, demand) {
    return {
        SALES_MONTH: new Date(`${month}-01T00:00:00.000Z`),
        ACTUAL_DEMAND: demand
    };
}

describe("forecast calculations", () => {
    test("uses only the most recent contiguous monthly series", () => {
        const history = [
            monthRow("2026-01", 10),
            monthRow("2026-02", 20),
            monthRow("2026-03", 30),
            monthRow("2026-04", 40),
            monthRow("2026-05", 50),
            monthRow("2026-06", 60),
            monthRow("2026-07", 70),
            monthRow("2026-08", 80),
            monthRow("2026-09", 90),
            monthRow("2026-10", 100),
            monthRow("2026-11", 110),
            monthRow("2026-12", 120),
            monthRow("2027-01", 130),
            monthRow("2027-02", 140),
            monthRow("2027-03", 150)
        ];

        expect(getContiguousTail(history)).toEqual(history);
    });

    test("rejects history that cannot provide training and at least one test month", () => {
        expect(() =>
            getContiguousTail([
                monthRow("2026-01", 10),
                monthRow("2026-02", 20),
                monthRow("2026-04", 30)
            ])
        ).toThrow("At least 4 are required to train the models");
    });

    test("reports forecast readiness separately from the required twelve-month evaluation", () => {
        const coverage = getHistoryCoverage([
            monthRow("2026-01", 10),
            monthRow("2026-02", 20),
            monthRow("2026-03", 30),
            monthRow("2026-04", 40)
        ]);

        expect(coverage).toEqual({
            totalMonths: 4,
            consecutiveMonths: 4,
            minimumRequiredForForecast: 4,
            minimumRequiredForTwelveMonthEvaluation: 15,
            canGenerate: true,
            requiredTwelveMonthEvaluationAvailable: false,
            fallbackEvaluationMonths: 1,
            firstConsecutiveMonth: "2026-01-01",
            latestMonth: "2026-04-01"
        });
    });

    test("reports the eight-month fallback available from eleven consecutive observations", () => {
        const history = Array.from({ length: 11 }, (_, index) =>
            monthRow(
                new Date(Date.UTC(2025, 5 + index, 1)).toISOString().slice(0, 7),
                index + 1
            )
        );
        const coverage = getHistoryCoverage(history);

        expect(coverage.consecutiveMonths).toBe(11);
        expect(coverage.fallbackEvaluationMonths).toBe(8);
        expect(coverage.canGenerate).toBe(true);
        expect(coverage.requiredTwelveMonthEvaluationAvailable).toBe(false);
    });

    test("reports missing Oracle forecast columns with the migration needed to save forecasts", async () => {
        const connection = {
            execute: jest.fn()
                .mockResolvedValueOnce({ rows: [{ COLUMN_NAME: "TARGET_NAME" }] })
                .mockResolvedValueOnce({ rows: [] })
        };

        const status = await getForecastStorageStatus(connection);

        expect(status.ready).toBe(false);
        expect(status.missingColumns).toContain("FORECAST_HORIZON");
        expect(status.missingConstraints).toContain("UQ_EVOLUA_FORECAST_MODEL");
        expect(status.migration).toBe(
            "backend/database/migrations/20261211_forecasting_alert_extensions.sql"
        );
    });

    test("recognizes the complete null-safe forecast uniqueness key", async () => {
        const keyColumns = [
            "FORECAST_MONTH",
            "MODEL_NAME",
            "TARGET_NAME_KEY",
            "FORECAST_HORIZON_KEY",
            "PRODUCT_ID_KEY",
            "STORE_ID_KEY"
        ];
        const connection = {
            execute: jest.fn()
                .mockResolvedValueOnce({
                    rows: [
                        { COLUMN_NAME: "TARGET_NAME" },
                        { COLUMN_NAME: "FORECAST_HORIZON" },
                        { COLUMN_NAME: "TRAINING_START_MONTH" },
                        { COLUMN_NAME: "EVALUATION_START_MONTH" },
                        { COLUMN_NAME: "EVALUATION_END_MONTH" },
                        { COLUMN_NAME: "IS_SELECTED" },
                        { COLUMN_NAME: "PRODUCT_ID" },
                        { COLUMN_NAME: "STORE_ID" }
                    ]
                })
                .mockResolvedValueOnce({ rows: keyColumns.map(COLUMN_NAME => ({ COLUMN_NAME })) })
        };

        expect(await getForecastStorageStatus(connection)).toMatchObject({
            ready: true,
            missingColumns: [],
            missingConstraints: []
        });
    });

    test.each([1, 3, 6, 9, 12])(
        "builds both forecast methods for the %i-month horizon",
        horizon => {
            const actuals = [10, 11, 12, 13, 14, 15];
            expect(recursiveMovingAverageForecast(actuals, horizon)).toHaveLength(horizon);
            expect(linearRegressionForecast(actuals, horizon)).toHaveLength(horizon);
        }
    );

    test("validates optional product and store scope identifiers", () => {
        expect(normalizeScopeId(undefined, "Product ID")).toBeNull();
        expect(normalizeScopeId("12", "Product ID")).toBe(12);
        expect(() => normalizeScopeId("0", "Product ID")).toThrow(
            "Product ID must be a positive integer."
        );
        expect(() => normalizeScopeId("1.5", "Store ID")).toThrow(
            "Store ID must be a positive integer."
        );
        expect(normalizeHorizon("9")).toBe(9);
        expect(normalizeHorizon(null)).toBeNull();
        expect(() => normalizeHorizon(2)).toThrow(
            "Forecast horizon must be 1, 3, 6, 9, or 12 months."
        );
    });

    test("uses a clearly identified shorter fallback on the same chronological test months", () => {
        const result = getEvaluation(Array.from({ length: 11 }, (_, index) => 10 + index));

        expect(result).toMatchObject({
            periods: 8,
            evaluationType: "SHORTER_CHRONOLOGICAL_FALLBACK",
            requiredTwelveMonthEvaluationAvailable: false,
            evaluationStartIndex: 3
        });
        expect(result.testObservations).toHaveLength(8);
        expect(result.testObservations[0]).toMatchObject({
            index: 3,
            actual: 13,
            movingAverage: { predicted: 11, error: 2 },
            linearRegression: { predicted: 13, error: 0 }
        });
        expect(result.testObservations[7].index).toBe(10);
    });

    test("evaluates both methods against the same twelve test months", () => {
        const result = getEvaluation(Array.from({ length: 27 }, (_, index) => 10 + index));

        expect(result.periods).toBe(12);
        expect(result.evaluationType).toBe("REQUIRED_12_MONTH_CHRONOLOGICAL");
        expect(result.requiredTwelveMonthEvaluationAvailable).toBe(true);
        expect(result.movingAverage.mae).toBeGreaterThanOrEqual(0);
        expect(result.linearRegression.rmse).toBeGreaterThanOrEqual(0);
    });
});
