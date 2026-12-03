const {
    getContiguousTail,
    getEvaluation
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
            monthRow("2026-04", 30),
            monthRow("2026-05", 40),
            monthRow("2026-06", 50),
            monthRow("2026-07", 60)
        ];

        expect(getContiguousTail(history)).toEqual(history.slice(2));
    });

    test("rejects history with fewer than four consecutive months", () => {
        expect(() =>
            getContiguousTail([
                monthRow("2026-01", 10),
                monthRow("2026-02", 20),
                monthRow("2026-04", 30)
            ])
        ).toThrow("At least four consecutive completed months");
    });

    test("evaluates predictions against held-out actual demand only", () => {
        const result = getEvaluation([10, 20, 30, 40], 0.3);

        expect(result.periods).toBe(1);
        expect(result.movingAverage.mae).toBe(20);
        expect(result.movingAverage.rmse).toBe(20);
        expect(result.exponentialSmoothing.mae).toBeCloseTo(21.9);
    });
});
