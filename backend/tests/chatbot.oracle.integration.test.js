const oracledb = require("oracledb");
const {
    connectDatabase,
    getConnection,
    closeDatabase
} = require("../src/config/database");
const { askQuestion } = require("../src/services/chatbot.service");

const USER_ID = 1;
const STORE_CODE = "STR-1350";

async function querySingleValue(connection, sql, binds = {}) {
    const result = await connection.execute(sql, binds, {
        outFormat: oracledb.OUT_FORMAT_OBJECT
    });
    return Number(Object.values(result.rows[0])[0]);
}

async function queryKpiSummary(connection) {
    const result = await connection.execute(
        `BEGIN STOCK.PKG_DASHBOARD_ANALYTICS.GET_KPI_SUMMARY(
            :userId,
            :records
        ); END;`,
        {
            userId: {
                dir: oracledb.BIND_IN,
                type: oracledb.NUMBER,
                val: USER_ID
            },
            records: {
                dir: oracledb.BIND_OUT,
                type: oracledb.CURSOR
            }
        }
    );

    try {
        const rows = await result.outBinds.records.getRows(1);
        return rows[0];
    } finally {
        await result.outBinds.records.close();
    }
}

describe("chatbot Oracle integration", () => {
    beforeAll(async () => {
        await connectDatabase();
    });

    afterAll(async () => {
        await closeDatabase();
    });

    test("counts distinct available products across stores", async () => {
        const response = await askQuestion(
            "How many products do I have in stock?",
            USER_ID
        );
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT COUNT(DISTINCT B.PRODUCT_ID) AS PRODUCT_COUNT
                   FROM STOCK.STOCK_BALANCES B
                   JOIN STOCK.PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                   JOIN STOCK.STORES ST ON ST.STORE_ID = B.STORE_ID
                  WHERE B.QUANTITY_ON_HAND > 0`
            );

            expect(response.status).toBe("OK");
            expect(response.records).toEqual([
                { AVAILABLE_PRODUCT_COUNT: expected }
            ]);
        } finally {
            await connection.close();
        }
    });

    test("counts globally out-of-stock products once", async () => {
        const response = await askQuestion(
            "How many products are out of stock?",
            USER_ID
        );
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT COUNT(DISTINCT B.PRODUCT_ID) AS PRODUCT_COUNT
                   FROM STOCK.STOCK_BALANCES B
                   JOIN STOCK.PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                   JOIN STOCK.STORES ST ON ST.STORE_ID = B.STORE_ID
                  WHERE B.QUANTITY_ON_HAND = 0
                    AND NOT EXISTS (
                        SELECT 1
                          FROM STOCK.STOCK_BALANCES B_POSITIVE
                         WHERE B_POSITIVE.PRODUCT_ID = B.PRODUCT_ID
                           AND B_POSITIVE.QUANTITY_ON_HAND > 0
                    )`
            );

            expect(response.status).toBe("OK");
            expect(response.records).toEqual([
                { OUT_OF_STOCK_PRODUCT_COUNT: expected }
            ]);
        } finally {
            await connection.close();
        }
    });

    test("counts low-stock products once across stores", async () => {
        const response = await askQuestion(
            "How many products have low stock?",
            USER_ID
        );
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT COUNT(DISTINCT B.PRODUCT_ID) AS PRODUCT_COUNT
                   FROM STOCK.STOCK_BALANCES B
                   JOIN STOCK.STOCK_THRESHOLDS T
                     ON T.PRODUCT_ID = B.PRODUCT_ID
                    AND T.STORE_ID = B.STORE_ID
                   JOIN STOCK.PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                   JOIN STOCK.STORES ST ON ST.STORE_ID = B.STORE_ID
                  WHERE T.IS_ACTIVE = 'Y'
                    AND B.QUANTITY_ON_HAND <= T.MINIMUM_QUANTITY`
            );

            expect(response.status).toBe("OK");
            expect(response.message).toContain(
                `Found ${expected} distinct low-stock product(s).`
            );
            expect(
                response.records.every((record) =>
                    Object.prototype.hasOwnProperty.call(record, "PRODUCT_ID")
                )
            ).toBe(true);
        } finally {
            await connection.close();
        }
    });

    test("counts available products once at the requested store", async () => {
        const response = await askQuestion(
            `How many products are available in ${STORE_CODE}?`,
            USER_ID
        );
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT COUNT(DISTINCT B.PRODUCT_ID) AS PRODUCT_COUNT
                   FROM STOCK.STOCK_BALANCES B
                   JOIN STOCK.PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                   JOIN STOCK.STORES ST ON ST.STORE_ID = B.STORE_ID
                  WHERE B.QUANTITY_ON_HAND > 0
                    AND UPPER(ST.STORE_CODE) = UPPER(:storeCode)`,
                { storeCode: STORE_CODE }
            );

            expect(response.status).toBe("OK");
            expect(response.records).toEqual([
                { AVAILABLE_PRODUCT_COUNT: expected }
            ]);
        } finally {
            await connection.close();
        }
    });

    test("returns available stock units from Oracle's sum", async () => {
        const response = await askQuestion(
            "How many units do I have in stock?",
            USER_ID
        );
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT NVL(SUM(B.QUANTITY_ON_HAND), 0) AS AVAILABLE_UNITS
                   FROM STOCK.STOCK_BALANCES B
                   JOIN STOCK.PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                   JOIN STOCK.STORES ST ON ST.STORE_ID = B.STORE_ID
                  WHERE B.QUANTITY_ON_HAND > 0`
            );

            expect(response.status).toBe("OK");
            expect(response.records).toEqual([
                { AVAILABLE_UNITS: expected }
            ]);
        } finally {
            await connection.close();
        }
    });

    test.each([
        ["net sale amount?", "net_sales_amount", "NET_SALES_AMOUNT", 3],
        ["What are my gross sales?", "gross_sales_amount", "GROSS_SALES_AMOUNT", 1],
        ["How much did customers return?", "return_amount", "RETURN_AMOUNT", 2],
        [
            "How many sales transactions?",
            "sales_transaction_count",
            "SALES_TRANSACTION_COUNT",
            7
        ],
        ["What is my net quantity sold?", "net_quantity_sold", "NET_QUANTITY_SOLD", 6]
    ])(
        "matches %s to the existing Oracle KPI definition",
        async (question, intent, metric, summaryIndex) => {
            const response = await askQuestion(question, USER_ID);
            const connection = await getConnection();

            try {
                const summary = await queryKpiSummary(connection);

                expect(response.status).toBe("OK");
                expect(response.records).toEqual([
                    {
                        SALES_METRIC: metric,
                        SALES_VALUE: Number(summary[summaryIndex])
                    }
                ]);
            } finally {
                await connection.close();
            }
        }
    );

    test("applies explicit store and date filters to sales metrics", async () => {
        const connection = await getConnection();

        try {
            const dateResult = await connection.execute(
                `SELECT TO_CHAR(MIN(TRANSACTION_DATE), 'YYYY-MM-DD') AS SALES_DATE
                   FROM STOCK.SALES
                  WHERE STORE_ID = (
                      SELECT STORE_ID
                        FROM STOCK.STORES
                       WHERE UPPER(STORE_CODE) = UPPER(:storeCode)
                  )`,
                { storeCode: STORE_CODE },
                { outFormat: oracledb.OUT_FORMAT_OBJECT }
            );
            const salesDate = dateResult.rows[0].SALES_DATE;
            expect(salesDate).toBeTruthy();

            const response = await askQuestion(
                `Net sale amount in ${STORE_CODE} from ${salesDate} to ${salesDate}?`,
                USER_ID
            );
            const expected = await querySingleValue(
                connection,
                `SELECT NVL(SUM(S.SALES_AMOUNT), 0) AS NET_SALES
                   FROM STOCK.SALES S
                   JOIN STOCK.STORES ST ON ST.STORE_ID = S.STORE_ID
                  WHERE UPPER(ST.STORE_CODE) = UPPER(:storeCode)
                    AND S.TRANSACTION_DATE >= TO_DATE(:salesDate, 'YYYY-MM-DD')
                    AND S.TRANSACTION_DATE < TO_DATE(:salesDate, 'YYYY-MM-DD') + 1`,
                { storeCode: STORE_CODE, salesDate }
            );

            expect(response.records).toEqual([
                { SALES_METRIC: "NET_SALES_AMOUNT", SALES_VALUE: expected }
            ]);
        } finally {
            await connection.close();
        }
    });

    test("returns sales history using the Oracle monthly aggregation", async () => {
        const response = await askQuestion("Show sales history.", USER_ID);
        const connection = await getConnection();

        try {
            const result = await connection.execute(
                `SELECT *
                   FROM (
                       SELECT TRUNC(S.TRANSACTION_DATE, 'MM') AS SALES_MONTH,
                              COUNT(*) AS SALES_RECORDS,
                              SUM(CASE WHEN S.IS_RETURN = 0
                                  THEN S.SALES_AMOUNT ELSE 0 END) AS GROSS_SALES,
                              SUM(CASE WHEN S.IS_RETURN = 1
                                  THEN -S.SALES_AMOUNT ELSE 0 END) AS RETURN_VALUE,
                              SUM(S.SALES_AMOUNT) AS NET_SALES,
                              SUM(S.QTY_SOLD) AS NET_QUANTITY
                         FROM STOCK.SALES S
                        GROUP BY TRUNC(S.TRANSACTION_DATE, 'MM')
                        ORDER BY SALES_MONTH DESC
                   )
                  WHERE ROWNUM <= 10
                  ORDER BY SALES_MONTH`,
                [],
                { outFormat: oracledb.OUT_FORMAT_OBJECT }
            );

            expect(response.status).toBe("OK");
            expect(response.records).toEqual(result.rows);
        } finally {
            await connection.close();
        }
    });

    test("returns top-selling products from the existing analytics package", async () => {
        const response = await askQuestion(
            "Which products are the top sellers?",
            USER_ID
        );
        const connection = await getConnection();

        try {
            const result = await connection.execute(
                `BEGIN STOCK.PKG_DASHBOARD_ANALYTICS.GET_TOP_PRODUCTS(
                    :userId,
                    :limit,
                    :records
                ); END;`,
                {
                    userId: {
                        dir: oracledb.BIND_IN,
                        type: oracledb.NUMBER,
                        val: USER_ID
                    },
                    limit: {
                        dir: oracledb.BIND_IN,
                        type: oracledb.NUMBER,
                        val: 10
                    },
                    records: {
                        dir: oracledb.BIND_OUT,
                        type: oracledb.CURSOR
                    }
                },
                { outFormat: oracledb.OUT_FORMAT_OBJECT }
            );
            try {
                const expected = await result.outBinds.records.getRows(10);
                expect(response.records).toEqual(expected);
            } finally {
                await result.outBinds.records.close();
            }
        } finally {
            await connection.close();
        }
    });

    test("returns active alerts without applying inventory conditions", async () => {
        const response = await askQuestion("Active alerts?", USER_ID);
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT COUNT(*) AS ALERT_COUNT
                   FROM STOCK.STOCK_ALERTS
                  WHERE ALERT_STATUS IN ('OPEN', 'ACKNOWLEDGED')`
            );

            expect(response.records.length).toBe(Math.min(expected, 10));
            expect(
                response.records.every((record) =>
                    ["OPEN", "ACKNOWLEDGED"].includes(record.ALERT_STATUS)
                )
            ).toBe(true);
            expect(response.message).toContain(
                expected
                    ? `Found ${expected} matching active alert`
                    : "No matching active alert"
            );
        } finally {
            await connection.close();
        }
    });

    test("returns zero-stock balance rows without global out-of-stock filtering", async () => {
        const response = await askQuestion("Zero-stock balances?", USER_ID);
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT COUNT(*) AS BALANCE_COUNT
                   FROM STOCK.STOCK_BALANCES
                  WHERE QUANTITY_ON_HAND = 0`
            );

            expect(response.records.length).toBe(Math.min(expected, 10));
            expect(
                response.records.every(
                    (record) => Number(record.QUANTITY_ON_HAND) === 0
                )
            ).toBe(true);
        } finally {
            await connection.close();
        }
    });

    test("returns out-of-stock products with only zero balances", async () => {
        const response = await askQuestion(
            "Which products are out of stock?",
            USER_ID
        );
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT COUNT(*)
                   FROM STOCK.STOCK_BALANCES B
                   JOIN STOCK.PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                   JOIN STOCK.STORES ST ON ST.STORE_ID = B.STORE_ID
                  WHERE B.QUANTITY_ON_HAND = 0
                    AND NOT EXISTS (
                        SELECT 1
                          FROM STOCK.STOCK_BALANCES B_POSITIVE
                         WHERE B_POSITIVE.PRODUCT_ID = B.PRODUCT_ID
                           AND B_POSITIVE.QUANTITY_ON_HAND > 0
                    )`
            );

            expect(response.records.length).toBe(Math.min(expected, 10));
            expect(
                response.records.every(
                    (record) => Number(record.QUANTITY_ON_HAND) === 0
                )
            ).toBe(true);
        } finally {
            await connection.close();
        }
    });

    test("filters previous stock-out transaction history in Oracle", async () => {
        const response = await askQuestion(
            "Show previous stock-out transactions.",
            USER_ID
        );
        const connection = await getConnection();

        try {
            const expected = await querySingleValue(
                connection,
                `SELECT COUNT(*) AS MOVEMENT_COUNT
                   FROM STOCK.STOCK_MOVEMENTS
                  WHERE MOVEMENT_TYPE = 'STOCK_OUT'`
            );

            expect(response.records.length).toBe(Math.min(expected, 10));
            expect(
                response.records.every(
                    (record) => record.MOVEMENT_TYPE === "STOCK_OUT"
                )
            ).toBe(true);
        } finally {
            await connection.close();
        }
    });
});
