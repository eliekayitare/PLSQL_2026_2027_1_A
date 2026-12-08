jest.mock("../src/config/database", () => ({
    getConnection: jest.fn()
}));
jest.mock("../src/services/inventory.service", () => ({
    prepareChatbotStockOut: jest.fn(),
    recordStockMovement: jest.fn()
}));

process.env.GEMINI_MODEL = "gemini-3.5-flash-lite";

const oracledb = require("oracledb");
const { getConnection } = require("../src/config/database");
const inventoryService = require("../src/services/inventory.service");
const {
    askQuestion,
    cleanQuestion,
    classifyQuestion,
    clearConversation
} = require("../src/services/chatbot.service");

const originalFetch = global.fetch;

function intentResult(overrides = {}) {
    return {
        intent: "stock",
        productSearchTerm: "SKU-42",
        storeCode: "",
        compareStoreCode: "",
        alertStatus: "",
        severity: "",
        startDate: "",
        endDate: "",
        limit: 10,
        usesContext: false,
        ...overrides
    };
}

function queryPlan(subject, operation, filters = {}) {
    return {
        intent: "query_plan",
        subject,
        operation,
        filters,
        productSearchTerm: "",
        storeCode: "",
        compareStoreCode: "",
        supplierSearchTerm: "",
        categorySearchTerm: "",
        purchaseStatus: "",
        alertStatus: "",
        severity: "",
        stockCondition: "",
        movementType: "",
        startDate: "",
        endDate: "",
        limit: 10,
        usesContext: false
    };
}

function mockGeminiResult(value, textOverride) {
    global.fetch = jest.fn().mockResolvedValue({
        ok: true,
        json: jest.fn().mockResolvedValue({
            candidates: [
                {
                    content: {
                        parts: [
                            {
                                text:
                                    textOverride === undefined
                                        ? JSON.stringify(value)
                                        : textOverride
                            }
                        ]
                    }
                }
            ]
        })
    });
}

function mockOracleResult({ status = "OK", message, records = [] }) {
    const recordSet = {
        getRows: jest.fn().mockResolvedValue(records),
        close: jest.fn().mockResolvedValue(undefined)
    };
    const connection = {
        execute: jest.fn().mockResolvedValue({
            outBinds: { status, message, records: recordSet }
        }),
        close: jest.fn().mockResolvedValue(undefined)
    };

    getConnection.mockResolvedValue(connection);
    return { connection, recordSet };
}

describe("Gemini-classified Oracle chatbot", () => {
    beforeEach(() => {
        process.env.GEMINI_API_KEY = "test-gemini-key";
        getConnection.mockReset();
        inventoryService.prepareChatbotStockOut.mockReset();
        inventoryService.recordStockMovement.mockReset();
        global.fetch = jest.fn();
    });

    afterAll(() => {
        global.fetch = originalFetch;
        delete process.env.GEMINI_API_KEY;
        delete process.env.GEMINI_MODEL;
    });

    test("requests JSON-constrained intent output and validates the returned structure", async () => {
        mockGeminiResult(intentResult());

        const result = await classifyQuestion("How much stock is SKU-42?");
        const [url, options] = global.fetch.mock.calls[0];
        const requestBody = JSON.parse(options.body);

        expect(result).toEqual({
            ...intentResult(),
            subject: "stock",
            operation: "lookup",
            movementType: ""
        });
        expect(url).toBe(
            "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent"
        );
        expect(options.headers["x-goog-api-key"]).toBe("test-gemini-key");
        expect(options.body).not.toContain("test-gemini-key");
        expect(requestBody.generationConfig.responseMimeType).toBe(
            "application/json"
        );
        expect(requestBody.generationConfig.responseSchema.required).toContain(
            "intent"
        );
        const schema = requestBody.generationConfig.responseSchema;
        expect(schema.required.every((key) => key in schema.properties)).toBe(true);
        expect(
            schema.propertyOrdering.every((key) => key in schema.properties)
        ).toBe(true);
        expect(schema.properties.alertStatus.enum).toBeUndefined();
        expect(schema.properties.severity.enum).toBeUndefined();
        expect(
            schema.properties.filters.properties.severity.enum
        ).toBeUndefined();
    });

    test("rejects malformed Gemini JSON before connecting to Oracle", async () => {
        mockGeminiResult(null, "not json");

        await expect(classifyQuestion("Show stock")).rejects.toMatchObject({
            statusCode: 502,
            message: "Gemini returned invalid JSON."
        });
        expect(getConnection).not.toHaveBeenCalled();
    });

    test("rejects unknown and unapproved intents without an Oracle call", async () => {
        mockGeminiResult(intentResult({ intent: "run_sql" }));

        await expect(askQuestion("Show stock", 17)).rejects.toMatchObject({
            statusCode: 502
        });
        expect(getConnection).not.toHaveBeenCalled();
    });

    test("routes an explicit unknown intent to a safe unsupported error", async () => {
        mockGeminiResult(
            intentResult({
                intent: "unknown",
                productSearchTerm: "",
                limit: 10
            })
        );

        const result = await askQuestion("Tell me a joke", 17);
        expect(result.status).toBe("CLARIFICATION");
        expect(getConnection).not.toHaveBeenCalled();
    });

    test("maps an open-ended supplier query plan to an approved Oracle intent", async () => {
        mockGeminiResult(intentResult({
            intent: "query_plan",
            subject: "supplier",
            operation: "list",
            filters: {
                supplierSearchTerm: "Acme",
                limit: 10
            },
            productSearchTerm: "",
            storeCode: "",
            compareStoreCode: "",
            alertStatus: "",
            severity: "",
            startDate: "",
            endDate: "",
            limit: 10,
            usesContext: false
        }));
        const { connection } = mockOracleResult({
            message: "Found registered suppliers.",
            records: [{ SUPPLIER_CODE: "ACME" }]
        });

        const result = await askQuestion(
            "Which suppliers provide products in the electronics category?",
            17
        );

        expect(result.status).toBe("OK");
        expect(connection.execute.mock.calls[0][1].intent.val).toBe(
            "supplier_list"
        );
        expect(connection.execute.mock.calls[0][1].supplierTerm.val).toBe(
            "Acme"
        );
    });

    test("rejects an unsupported query plan without Oracle access", async () => {
        mockGeminiResult(intentResult({
            intent: "query_plan",
            subject: "unknown",
            operation: "unknown",
            filters: {},
            productSearchTerm: "",
            storeCode: "",
            compareStoreCode: "",
            alertStatus: "",
            severity: "",
            startDate: "",
            endDate: "",
            limit: 10,
            usesContext: false
        }));

        const result = await askQuestion(
            "What is the weather in my city?",
            17
        );

        expect(result.status).toBe("CLARIFICATION");
        expect(getConnection).not.toHaveBeenCalled();
    });

    test.each([
        ["out-of-range limit", { limit: 51 }],
        ["invalid calendar date", { startDate: "2026-02-30", endDate: "2026-03-01" }],
        ["unsupported parameter", { intent: "forecasts", productSearchTerm: "SKU-42" }],
        ["extra SQL property", { sql: "SELECT * FROM SALES" }]
    ])("rejects %s without sending parameters to Oracle", async (_label, overrides) => {
        mockGeminiResult(intentResult(overrides));

        await expect(
            askQuestion("Show stock for SKU-42", 17)
        ).rejects.toMatchObject({ statusCode: 502 });
        expect(getConnection).not.toHaveBeenCalled();
    });

    test("rejects a product term Gemini invented that is absent from the question", async () => {
        mockGeminiResult(intentResult());

        await expect(askQuestion("Show the recorded stock.", 17)).rejects.toMatchObject({
            statusCode: 502
        });
        expect(getConnection).not.toHaveBeenCalled();
    });

    test("sends only the fixed chatbot package call with validated bind values", async () => {
        mockGeminiResult(intentResult());
        const expectedRecords = [{ PRODUCT_NO: "SKU-42", QUANTITY_ON_HAND: 12 }];
        const { connection, recordSet } = mockOracleResult({
            message: "PL/SQL says: 1 exact database record.",
            records: expectedRecords
        });

        const result = await askQuestion("How much stock is SKU-42?", 17);
        const [statement, binds] = connection.execute.mock.calls[0];

        expect(statement).toContain("STOCK.PKG_EVOLUA_CHATBOT.ASK_QUESTION");
        expect(statement).not.toContain("SKU-42");
        expect(binds.intent.val).toBe("stock");
        expect(binds.productTerm.val).toBe("SKU-42");
        expect(binds.userId.val).toBe(17);
        expect(binds.records.type).toBe(oracledb.CURSOR);
        expect(recordSet.getRows).toHaveBeenCalledWith(10);
        expect(result).toMatchObject({
            status: "OK",
            message: "PL/SQL says: 1 exact database record.",
            records: expectedRecords
        });
        expect(result.conversationId).toEqual(expect.any(String));
        expect(recordSet.close).toHaveBeenCalled();
        expect(connection.close).toHaveBeenCalled();
    });

    test("preserves an Oracle no-data status and message without inventing records", async () => {
        mockGeminiResult(intentResult());
        const { connection } = mockOracleResult({
            status: "NO_DATA",
            message: "No matching stock balance records were found."
        });

        const result = await askQuestion("How much stock is SKU-42?", 17);

        expect(result).toMatchObject({
            status: "NO_DATA",
            message: "No matching stock balance records were found.",
            records: []
        });
        expect(result.conversationId).toEqual(expect.any(String));
        expect(connection.execute).toHaveBeenCalledTimes(1);
    });

    test.each([
        ["How many products do we have?", "product_count"],
        ["What is the total number of products?", "product_count"],
        ["Count our products.", "product_count"],
        ["How many different products are registered?", "product_count"],
        ["How many products are in stock?", "available_product_count"],
        ["How many products are in STR-1350?", "available_product_count"],
        ["How many products are available?", "available_product_count"],
        ["What products are currently in stock?", "available_products"],
        ["Show me available products.", "available_products"],
        ["Which products have stock?", "available_products"],
        ["How many units are in stock?", "stock_units"],
        ["How many units do we have?", "stock_units"],
        ["How much stock is available?", "stock_units"],
        ["How much stock do we have?", "stock_units"],
        ["How many units are available in total?", "stock_units"],
        ["stock total", "stock_units"],
        ["What is our total inventory quantity?", "stock_units"],
        ["Give me the total stock quantity.", "stock_units"],
        ["How many products have zero stock?", "out_of_stock_count"],
        ["Show me products that are out of stock.", "out_of_stock"],
        ["Which products have no stock?", "out_of_stock"],
        ["What products are unavailable?", "out_of_stock"],
        ["Which products have low stock?", "low_stock"],
        ["Show me products that need restocking.", "low_stock"],
        ["What products are below their minimum stock level?", "low_stock"],
        ["Can you show me what we have?", "stock"],
        ["Show me stock in STR-1350.", "store_inventory"]
    ])("maps ordinary wording to %s", async (question, expectedIntent) => {
        const { connection } = mockOracleResult({
            message: "Oracle response."
        });

        await askQuestion(question, 17);

        expect(global.fetch).not.toHaveBeenCalled();
        expect(connection.execute.mock.calls[0][1].intent.val).toBe(
            expectedIntent
        );
    });

    test.each([
        ["net sale amount?", "net_sales_amount"],
        ["What are my gross sales?", "gross_sales_amount"],
        ["How much did customers return?", "return_amount"],
        ["How many sales transactions?", "sales_transaction_count"],
        ["How many products do I have in stock?", "available_product_count"],
        ["Which products are out of stock?", "out_of_stock"],
        ["Show previous stock-out transactions.", "movements"],
        ["Active alerts?", "alerts"],
        ["Zero-stock balances?", "zero_stock_balances"]
    ])(
        "routes %s to the matching domain intent",
        async (question, expectedIntent) => {
            const { connection } = mockOracleResult({
                message: "Oracle response."
            });

            await askQuestion(question, 17);

            const binds = connection.execute.mock.calls[0][1];
            expect(binds.intent.val).toBe(expectedIntent);
            expect(global.fetch).not.toHaveBeenCalled();
            if (expectedIntent === "movements") {
                expect(binds.movementType.val).toBe("STOCK_OUT");
            }
            if (expectedIntent === "alerts") {
                expect(binds.alertStatus.val).toBe("ACTIVE");
            }
        }
    );

    test("ignores an irrelevant stock condition on a validated sales plan", async () => {
        mockGeminiResult(
            queryPlan("sales", "sum", { stockCondition: "UNRELATED" })
        );

        const intent = await classifyQuestion("net sale amount?");

        expect(intent.intent).toBe("net_sales_amount");
        expect(intent.subject).toBe("sales");
        expect(intent.operation).toBe("sum");
    });

    test("reports an unsupported stock condition with a safe field diagnostic", async () => {
        const errorLog = jest.spyOn(console, "error").mockImplementation(() => {});
        mockGeminiResult(
            queryPlan("inventory", "list", { stockCondition: "LOW" })
        );

        try {
            await expect(classifyQuestion("Show stock.")).rejects.toMatchObject({
                statusCode: 502,
                validationField: "stockCondition",
                message: "Gemini returned an unsupported inventory condition."
            });
            expect(errorLog).toHaveBeenCalledWith(
                "Gemini response failed intent parsing or validation.",
                expect.objectContaining({
                    traceId: expect.any(String),
                    validationField: "stockCondition",
                    parsedCandidate: expect.objectContaining({
                        subject: "inventory",
                        stockCondition: "unsupported"
                    })
                })
            );
            expect(getConnection).not.toHaveBeenCalled();
        } finally {
            errorLog.mockRestore();
        }
    });

    test.each([
        ["How many stock alerts are there?", "alert_count", "ACTIVE", ""],
        [
            "How many stock alerts do we have in total?",
            "alert_count",
            "ALL",
            ""
        ],
        ["Show me all stock alerts.", "alerts", "ALL", ""],
        ["How many alerts are open?", "alert_count", "OPEN", ""],
        [
            "How many critical alerts do we have?",
            "alert_count",
            "ACTIVE",
            "CRITICAL"
        ],
        ["Are there any unresolved alerts?", "alert_count", "ACTIVE", ""],
        ["Which products have stock alerts?", "alerts", "ACTIVE", ""],
        ["How many acknowledged alerts?", "alert_count", "ACKNOWLEDGED", ""],
        ["How many resolved alerts?", "alert_count", "RESOLVED", ""],
        ["How many high severity alerts?", "alert_count", "ACTIVE", "HIGH"]
    ])(
        "maps alert question %s to the correct database filters",
        async (question, expectedIntent, expectedStatus, expectedSeverity) => {
            const { connection } = mockOracleResult({
                message: "Oracle alert response.",
                records: [{ ALERT_ID: 21, ALERT_STATUS: expectedStatus }]
            });

            await askQuestion(question, 17);

            const binds = connection.execute.mock.calls[0][1];
            expect(binds.intent.val).toBe(expectedIntent);
            expect(binds.alertStatus.val).toBe(expectedStatus);
            expect(binds.severity.val || "").toBe(expectedSeverity);
            expect(global.fetch).not.toHaveBeenCalled();
        }
    );

    test.each([
        [
            "What is the total number of products?",
            "product_count",
            [{ PRODUCT_COUNT: 3 }],
            "Found 3 registered product(s)."
        ],
        [
            "How many products are in stock?",
            "available_product_count",
            [{ AVAILABLE_PRODUCT_COUNT: 2 }],
            "Found 2 distinct product(s) with available stock."
        ],
        [
            "How many units are in stock?",
            "stock_units",
            [{ AVAILABLE_UNITS: 14 }],
            "Found 14 available stock unit(s)."
        ],
        [
            "How many products are out of stock?",
            "out_of_stock_count",
            [{ OUT_OF_STOCK_PRODUCT_COUNT: 1 }],
            "Found 1 distinct out-of-stock product(s)."
        ],
        [
            "What is completely out of stock?",
            "out_of_stock",
            [{ PRODUCT_NO: "PROD-100044", QUANTITY_ON_HAND: 0 }],
            "Found 1 matching out-of-stock product/store record(s); returned 1."
        ],
        [
            "Show me stock in STR-1350.",
            "store_inventory",
            [{ PRODUCT_NO: "PROD-100044", STORE_CODE: "STR-1350" }],
            "Found 1 matching store inventory record(s); returned 1."
        ],
        [
            "Show me available products.",
            "available_products",
            [{ PRODUCT_NO: "PROD-100044", AVAILABLE_QUANTITY: 3 }],
            "Found 1 matching available product record(s); returned 1."
        ]
    ])(
        "preserves the Oracle response contract for %s",
        async (question, intent, records, message) => {
            const { connection } = mockOracleResult({
                status: "OK",
                message,
                records
            });

            const result = await askQuestion(question, 17);

            expect(connection.execute.mock.calls[0][1].intent.val).toBe(intent);
            expect(result).toMatchObject({
                status: "OK",
                message,
                records
            });
        }
    );

    test("accepts an empty OUT cursor when Oracle returns NO_DATA", async () => {
        const message = "No matching out-of-stock product/store records were found.";
        const { connection } = mockOracleResult({
            status: "NO_DATA",
            message,
            records: []
        });
        const result = await askQuestion("What is completely out of stock?", 17);

        expect(connection.execute.mock.calls[0][1].intent.val).toBe("out_of_stock");
        expect(result).toMatchObject({
            status: "NO_DATA",
            message,
            records: []
        });
    });

    test("preserves an explicit zero-quantity condition in the approved Oracle intent", async () => {
        mockGeminiResult(
            queryPlan("inventory", "list", { stockCondition: "ZERO" })
        );
        const expectedRecords = [
            { PRODUCT_NO: "PROD-100044", STORE_CODE: "STR-1350", QUANTITY_ON_HAND: 0 }
        ];
        const { connection } = mockOracleResult({
            message: "PL/SQL reports zero-quantity stock.",
            records: expectedRecords
        });

        const result = await askQuestion(
            "Products that are out of stock (zero quantity)?",
            17
        );

        expect(global.fetch).toHaveBeenCalledTimes(1);
        expect(connection.execute.mock.calls[0][1].intent.val).toBe("out_of_stock");
        expect(result.message).toBe("PL/SQL reports zero-quantity stock.");
        expect(result.records).toEqual(expectedRecords);
    });

    test("rejects non-zero Oracle rows for a zero-stock intent", async () => {
        mockOracleResult({
            message: "PL/SQL says zero stock.",
            records: [{ PRODUCT_NO: "PROD-100044", QUANTITY_ON_HAND: 1 }]
        });

        await expect(
            askQuestion("Show products that are out of stock.", 23)
        ).rejects.toMatchObject({
            statusCode: 502,
            message: "Oracle returned a non-zero quantity for a zero-stock query."
        });
    });

    test("routes stock-out transaction history to STOCK_MOVEMENTS with a type filter", async () => {
        const { connection } = mockOracleResult({
            message: "PL/SQL stock-out movements.",
            records: [{ MOVEMENT_TYPE: "STOCK_OUT", MOVEMENT_ID: 9 }]
        });

        await askQuestion("View previous stock-out transactions?", 31);

        expect(global.fetch).not.toHaveBeenCalled();
        expect(connection.execute.mock.calls[0][1].intent.val).toBe("movements");
        expect(connection.execute.mock.calls[0][1].movementType.val).toBe("STOCK_OUT");
    });

    test("requires explicit confirmation before recording a validated stock-out", async () => {
        mockGeminiResult(
            queryPlan("movement", "record", {
                productSearchTerm: "PROD-100044",
                storeCode: "STR-1350",
                movementType: "STOCK_OUT",
                quantity: 2,
                reason: "damaged"
            })
        );
        inventoryService.prepareChatbotStockOut.mockResolvedValue({
            status: "READY",
            movement: {
                productId: 44,
                productNo: "PROD-100044",
                productDescription: "Test product",
                storeId: 1350,
                storeCode: "STR-1350",
                quantity: 2,
                availableQuantity: 5,
                reason: "damaged"
            }
        });
        inventoryService.recordStockMovement.mockResolvedValue({
            movementType: "STOCK_OUT",
            movement: {
                MOVEMENT_ID: 91,
                MOVEMENT_TYPE: "STOCK_OUT",
                QUANTITY: 2,
                PRODUCT_NO: "PROD-100044",
                STORE_CODE: "STR-1350"
            }
        });

        const pending = await askQuestion(
            "Record stock-out for PROD-100044 at STR-1350, quantity 2, reason damaged.",
            45,
            undefined,
            "STOCK_CLERK"
        );

        expect(pending.status).toBe("AWAITING_CONFIRMATION");
        expect(inventoryService.recordStockMovement).not.toHaveBeenCalled();
        expect(getConnection).not.toHaveBeenCalled();

        const confirmed = await askQuestion(
            "confirm",
            45,
            pending.conversationId,
            "STOCK_CLERK"
        );

        expect(inventoryService.recordStockMovement).toHaveBeenCalledWith(
            45,
            expect.objectContaining({
                movementType: "STOCK_OUT",
                productId: 44,
                storeId: 1350,
                quantity: 2,
                reason: "damaged"
            })
        );
        expect(confirmed.status).toBe("OK");
        expect(confirmed.records[0].MOVEMENT_ID).toBe(91);
        expect(global.fetch).toHaveBeenCalledTimes(1);
    });

    test("binds explicit product and store identifiers from a natural question", async () => {
        const { connection } = mockOracleResult({
            message: "Oracle response."
        });

        await askQuestion(
            "Which products are running out for PROD-100044 at STR-1350?",
            17
        );

        const binds = connection.execute.mock.calls[0][1];
        expect(binds.intent.val).toBe("low_stock");
        expect(binds.productTerm.val).toBe("PROD-100044");
        expect(binds.storeCode.val).toBe("STR-1350");
        expect(global.fetch).not.toHaveBeenCalled();
    });

    test("clarifies ambiguous item counts and missing store identifiers", async () => {
        const missingStore = await askQuestion(
            "How many items are available in this store?",
            17
        );

        expect(missingStore.status).toBe("CLARIFICATION");
        expect(missingStore.message).toMatch(/don't have a store established/i);
        expect(global.fetch).not.toHaveBeenCalled();
        expect(getConnection).not.toHaveBeenCalled();

        const ambiguousItems = await askQuestion(
            "How many items are available?",
            17
        );
        expect(ambiguousItems.status).toBe("CLARIFICATION");

        const { connection } = mockOracleResult({
            message: "Oracle count."
        });
        await askQuestion("products", 17, ambiguousItems.conversationId);
        expect(connection.execute.mock.calls[0][1].intent.val).toBe(
            "available_product_count"
        );
    });

    test("clarifies unsupported store and stock-quantity rankings without querying Oracle", async () => {
        const storeRanking = await askQuestion(
            "Which store has the most?",
            17
        );
        const stockRanking = await askQuestion(
            "Which products have the most stock?",
            17
        );

        expect(storeRanking.status).toBe("CLARIFICATION");
        expect(stockRanking.status).toBe("CLARIFICATION");
        expect(getConnection).not.toHaveBeenCalled();
        expect(global.fetch).not.toHaveBeenCalled();
    });

    test("reuses interpretation for a follow-up but executes a fresh Oracle query", async () => {
        const first = mockOracleResult({
            message: "PL/SQL low-stock response.",
            records: [
                {
                    PRODUCT_NO: "PROD-100044",
                    STORE_CODE: "STR-1350",
                    QUANTITY_ON_HAND: 7
                }
            ]
        });
        const second = mockOracleResult({
            message: "PL/SQL refreshed quantities.",
            records: [
                {
                    PRODUCT_NO: "PROD-100044",
                    STORE_CODE: "STR-1350",
                    QUANTITY_ON_HAND: 5
                }
            ]
        });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(first.connection)
            .mockResolvedValueOnce(second.connection);

        const initial = await askQuestion(
            "Show me low-stock products.",
            17
        );
        const followUp = await askQuestion(
            "Show me their quantities.",
            17,
            initial.conversationId
        );

        expect(followUp.conversationId).toBe(initial.conversationId);
        expect(followUp.message).toBe("PL/SQL refreshed quantities.");
        expect(second.connection.execute.mock.calls[0][1].intent.val).toBe(
            "low_stock"
        );
        expect(getConnection).toHaveBeenCalledTimes(2);
        expect(global.fetch).not.toHaveBeenCalled();
    });

    test("resolves a single store from prior results in a contextual follow-up", async () => {
        const first = mockOracleResult({
            message: "PL/SQL low-stock response.",
            records: [
                {
                    PRODUCT_NO: "PROD-100044",
                    STORE_CODE: "STR-1350",
                    QUANTITY_ON_HAND: 7
                }
            ]
        });
        const second = mockOracleResult({
            message: "Refreshed store quantities."
        });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(first.connection)
            .mockResolvedValueOnce(second.connection);

        const initial = await askQuestion("Show low-stock products.", 17);
        const followUp = await askQuestion(
            "Show me their quantities in this store.",
            17,
            initial.conversationId
        );

        expect(followUp.status).toBe("OK");
        expect(second.connection.execute.mock.calls[0][1].storeCode.val).toBe(
            "STR-1350"
        );
        expect(global.fetch).not.toHaveBeenCalled();
    });

    test("uses the established store for inventory, availability and stock follow-ups", async () => {
        const first = mockOracleResult({
            message: "Initial store inventory.",
            records: [{ STORE_CODE: "STR-1350", PRODUCT_NO: "PROD-100044" }]
        });
        const inventory = mockOracleResult({ message: "Current inventory." });
        const available = mockOracleResult({ message: "Available products." });
        const count = mockOracleResult({ message: "Available product count." });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(first.connection)
            .mockResolvedValueOnce(inventory.connection)
            .mockResolvedValueOnce(available.connection)
            .mockResolvedValueOnce(count.connection);

        const initial = await askQuestion(
            "Show me inventory for STR-1350.",
            37
        );
        await askQuestion(
            "What inventory does this store have?",
            37,
            initial.conversationId
        );
        await askQuestion(
            "Which products have stock here?",
            37,
            initial.conversationId
        );
        await askQuestion(
            "How many products are in this store?",
            37,
            initial.conversationId
        );

        expect(inventory.connection.execute.mock.calls[0][1].intent.val).toBe(
            "store_inventory"
        );
        expect(available.connection.execute.mock.calls[0][1].intent.val).toBe(
            "available_products"
        );
        expect(count.connection.execute.mock.calls[0][1].intent.val).toBe(
            "available_product_count"
        );
        for (const connection of [inventory.connection, available.connection, count.connection]) {
            expect(connection.execute.mock.calls[0][1].storeCode.val).toBe(
                "STR-1350"
            );
        }
        expect(global.fetch).not.toHaveBeenCalled();
    });

    test("queries Oracle stores and uses the sole alternative for an other-store follow-up", async () => {
        const initial = mockOracleResult({
            message: "Initial store inventory.",
            records: [{ STORE_CODE: "STR-1350", PRODUCT_NO: "PROD-100044" }]
        });
        const stores = mockOracleResult({
            message: "Oracle store list.",
            records: [
                { STORE_CODE: "STR-1350", STORE_TYPE: "RETAIL" },
                { STORE_CODE: "STR-1360", STORE_TYPE: "RETAIL" }
            ]
        });
        const otherInventory = mockOracleResult({
            message: "Fresh inventory from the other store.",
            records: [{ STORE_CODE: "STR-1360", PRODUCT_NO: "PROD-100044" }]
        });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(initial.connection)
            .mockResolvedValueOnce(stores.connection)
            .mockResolvedValueOnce(otherInventory.connection);

        const first = await askQuestion("Show inventory in STR-1350.", 38);
        const other = await askQuestion(
            "What about the other store?",
            38,
            first.conversationId
        );

        expect(stores.connection.execute.mock.calls[0][1].intent.val).toBe(
            "store_list"
        );
        expect(otherInventory.connection.execute.mock.calls[0][1].intent.val).toBe(
            "store_inventory"
        );
        expect(otherInventory.connection.execute.mock.calls[0][1].storeCode.val).toBe(
            "STR-1360"
        );
        expect(other.message).toBe("Fresh inventory from the other store.");
        expect(getConnection).toHaveBeenCalledTimes(3);
    });

    test("asks for a real store choice when there are multiple alternatives and accepts the selected code", async () => {
        const initial = mockOracleResult({
            message: "Initial store inventory.",
            records: [{ STORE_CODE: "STR-1350" }]
        });
        const stores = mockOracleResult({
            message: "Oracle store list.",
            records: [
                { STORE_CODE: "STR-1350", STORE_TYPE: "RETAIL" },
                { STORE_CODE: "STR-1360", STORE_TYPE: "RETAIL" },
                { STORE_CODE: "STR-1370", STORE_TYPE: "WAREHOUSE" }
            ]
        });
        const selectedInventory = mockOracleResult({
            message: "Inventory for selected store.",
            records: [{ STORE_CODE: "STR-1370" }]
        });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(initial.connection)
            .mockResolvedValueOnce(stores.connection)
            .mockResolvedValueOnce(selectedInventory.connection);

        const first = await askQuestion("Show inventory in STR-1350.", 39);
        const prompt = await askQuestion(
            "What about the other store?",
            39,
            first.conversationId
        );

        expect(prompt.status).toBe("CLARIFICATION");
        expect(prompt.records).toEqual([
            { STORE_CODE: "STR-1360", STORE_TYPE: "RETAIL" },
            { STORE_CODE: "STR-1370", STORE_TYPE: "WAREHOUSE" }
        ]);
        const selected = await askQuestion(
            "STR-1370",
            39,
            first.conversationId
        );
        expect(selected.message).toBe("Inventory for selected store.");
        expect(selectedInventory.connection.execute.mock.calls[0][1].storeCode.val).toBe(
            "STR-1370"
        );
    });

    test("compares the established store with the sole real alternative", async () => {
        const initial = mockOracleResult({
            message: "Initial store inventory.",
            records: [{ STORE_CODE: "STR-1350" }]
        });
        const stores = mockOracleResult({
            message: "Oracle store list.",
            records: [
                { STORE_CODE: "STR-1350", STORE_TYPE: "RETAIL" },
                { STORE_CODE: "STR-1360", STORE_TYPE: "RETAIL" }
            ]
        });
        const comparison = mockOracleResult({
            message: "Oracle comparison records.",
            records: [
                { STORE_CODE: "STR-1350", QUANTITY_ON_HAND: 12 },
                { STORE_CODE: "STR-1360", QUANTITY_ON_HAND: 8 }
            ]
        });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(initial.connection)
            .mockResolvedValueOnce(stores.connection)
            .mockResolvedValueOnce(comparison.connection);

        const first = await askQuestion("Show inventory in STR-1350.", 40);
        const compared = await askQuestion(
            "Compare it with the other store.",
            40,
            first.conversationId
        );
        const binds = comparison.connection.execute.mock.calls[0][1];

        expect(binds.intent.val).toBe("store_comparison");
        expect(binds.storeCode.val).toBe("STR-1350");
        expect(binds.compareStoreCode.val).toBe("STR-1360");
        expect(compared.message).toBe("Oracle comparison records.");
    });

    test("does not choose a store when there is no prior store context", async () => {
        const storeRecords = [
            { STORE_CODE: "STR-1350", STORE_TYPE: "RETAIL" },
            { STORE_CODE: "STR-1360", STORE_TYPE: "RETAIL" }
        ];
        const stores = mockOracleResult({
            message: "Oracle store list.",
            records: storeRecords
        });

        const response = await askQuestion("What about the other store?", 41);

        expect(response.status).toBe("CLARIFICATION");
        expect(response.records).toEqual(storeRecords);
        expect(stores.connection.execute.mock.calls[0][1].intent.val).toBe(
            "store_list"
        );
        expect(getConnection).toHaveBeenCalledTimes(1);
    });

    test("does not carry filters into a new conversation", async () => {
        const first = mockOracleResult({ message: "First result." });
        const second = mockOracleResult({ message: "Second result." });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(first.connection)
            .mockResolvedValueOnce(second.connection);

        const initial = await askQuestion("Show stock in STR-1350.", 17);
        const next = await askQuestion("Can you show me what we have?", 17);

        expect(next.conversationId).not.toBe(initial.conversationId);
        expect(first.connection.execute.mock.calls[0][1].storeCode.val).toBe(
            "STR-1350"
        );
        expect(second.connection.execute.mock.calls[0][1].storeCode.val).toBeNull();
    });

    test("does not carry filters into an unrelated question in the same conversation", async () => {
        const first = mockOracleResult({ message: "First result." });
        const second = mockOracleResult({ message: "Second result." });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(first.connection)
            .mockResolvedValueOnce(second.connection);

        const initial = await askQuestion("Show stock in STR-1350.", 19);
        const unrelated = await askQuestion(
            "Can you show me what we have?",
            19,
            initial.conversationId
        );

        expect(unrelated.conversationId).toBe(initial.conversationId);
        expect(second.connection.execute.mock.calls[0][1].storeCode.val).toBeNull();
    });

    test("clears context only for its owner", async () => {
        const first = mockOracleResult({
            message: "First result.",
            records: [
                { PRODUCT_NO: "PROD-100044", STORE_CODE: "STR-1350" }
            ]
        });
        const second = mockOracleResult({ message: "Second result." });
        getConnection
            .mockReset()
            .mockResolvedValueOnce(first.connection)
            .mockResolvedValueOnce(second.connection);
        const initial = await askQuestion("Show me low-stock products.", 20);

        clearConversation(21, initial.conversationId);
        getConnection
            .mockReset()
            .mockResolvedValueOnce(second.connection);
        const followUp = await askQuestion(
            "Show me their quantities.",
            20,
            initial.conversationId
        );
        expect(followUp.conversationId).toBe(initial.conversationId);
        expect(second.connection.execute).toHaveBeenCalledTimes(1);

        clearConversation(20, initial.conversationId);
        getConnection.mockReset();
        const afterClear = await askQuestion(
            "Show me their quantities.",
            20,
            initial.conversationId
        );
        expect(afterClear.status).toBe("CLARIFICATION");
        expect(afterClear.conversationId).not.toBe(initial.conversationId);
        expect(getConnection).not.toHaveBeenCalled();
        expect(first.connection.execute).toHaveBeenCalledTimes(1);
    });

    test("isolates conversation history by authenticated user", async () => {
        const first = mockOracleResult({ message: "First user's result." });
        const initial = await askQuestion("Show low-stock products.", 17);
        expect(first.connection.execute).toHaveBeenCalledTimes(1);

        getConnection.mockReset();
        const otherUser = await askQuestion(
            "Show me their quantities.",
            18,
            initial.conversationId
        );

        expect(otherUser.status).toBe("CLARIFICATION");
        expect(otherUser.conversationId).not.toBe(initial.conversationId);
        expect(getConnection).not.toHaveBeenCalled();
    });

    test("sends bounded interpretation context but not stale quantity values to Gemini", async () => {
        const oracle = mockOracleResult({
            message: "PL/SQL low-stock response.",
            records: [
                {
                    PRODUCT_NO: "PROD-100044",
                    STORE_CODE: "STR-1350",
                    QUANTITY_ON_HAND: 987654321
                }
            ]
        });
        const initial = await askQuestion("Show me low-stock products.", 17);
        global.fetch.mockResolvedValue({
            ok: true,
            json: jest.fn().mockResolvedValue({
                candidates: [
                    {
                        content: {
                            parts: [{ text: JSON.stringify(intentResult({
                                intent: "unknown",
                                productSearchTerm: "",
                                usesContext: true
                            })) }]
                        }
                    }
                ]
            })
        });

        const result = await askQuestion(
            "Tell me more about that.",
            17,
            initial.conversationId
        );
        const body = JSON.parse(global.fetch.mock.calls[0][1].body);
        const historyText = JSON.stringify(body.contents);

        expect(result.status).toBe("CLARIFICATION");
        expect(historyText).toContain("Show me low-stock products.");
        expect(historyText).toContain("PROD-100044");
        expect(historyText).not.toContain("987654321");
        expect(oracle.connection.execute).toHaveBeenCalledTimes(1);
        expect(getConnection).toHaveBeenCalledTimes(1);
    });

    test("does not call Oracle when Gemini fails", async () => {
        const errorLog = jest.spyOn(console, "error").mockImplementation(() => {});
        global.fetch.mockRejectedValue(
            Object.assign(
                new Error("transport failed with test-gemini-key"),
                { code: "ECONNRESET" }
            )
        );

        try {
            await expect(askQuestion("Show stock", 17)).rejects.toMatchObject({
                statusCode: 502,
                message: "Gemini is unavailable; no database query was run."
            });
            expect(errorLog).toHaveBeenCalledWith(
                "Gemini request failed before receiving a usable response.",
                expect.objectContaining({
                    reason: "transport",
                    code: "ECONNRESET"
                })
            );
            expect(errorLog.mock.calls[0][1].message).not.toContain(
                "test-gemini-key"
            );
            expect(getConnection).not.toHaveBeenCalled();
        } finally {
            errorLog.mockRestore();
        }
    });

    test("times out at 60 seconds and does not call Oracle", async () => {
        jest.useFakeTimers();
        const errorLog = jest.spyOn(console, "error").mockImplementation(() => {});
        global.fetch.mockImplementation(
            (_url, { signal }) =>
                new Promise((_resolve, reject) => {
                    signal.addEventListener(
                        "abort",
                        () => {
                            const error = new Error("This operation was aborted");
                            error.name = "AbortError";
                            error.code = 20;
                            reject(error);
                        },
                        { once: true }
                    );
                })
        );

        try {
            const request = askQuestion("Show stock", 17);
            const rejection = expect(request).rejects.toMatchObject({
                statusCode: 502,
                message: "Gemini request timed out; no database query was run."
            });
            await jest.advanceTimersByTimeAsync(59_999);
            expect(errorLog).not.toHaveBeenCalled();

            await jest.advanceTimersByTimeAsync(1);
            await rejection;
            expect(errorLog).toHaveBeenCalledWith(
                "Gemini request timed out.",
                expect.objectContaining({ reason: "timeout" })
            );
            expect(global.fetch).toHaveBeenCalledTimes(1);
            expect(getConnection).not.toHaveBeenCalled();
            expect(jest.getTimerCount()).toBe(0);
        } finally {
            errorLog.mockRestore();
            jest.useRealTimers();
        }
    });

    test("logs Gemini HTTP errors and response shape without calling Oracle", async () => {
        const errorLog = jest.spyOn(console, "error").mockImplementation(() => {});
        global.fetch.mockResolvedValue({
            ok: false,
            status: 429,
            headers: { get: () => "application/json" },
            json: jest.fn().mockResolvedValue({
                error: {
                    code: 429,
                    status: "RESOURCE_EXHAUSTED",
                    message: "Quota exceeded."
                }
            })
        });

        try {
            await expect(askQuestion("Show stock", 17)).rejects.toMatchObject({
                statusCode: 502,
                message: "Gemini could not classify the question."
            });
            expect(errorLog).toHaveBeenCalledWith(
                "Gemini API returned a non-success status.",
                expect.objectContaining({
                    status: 429,
                    googleErrorMessage: "Quota exceeded.",
                    responseStructure: expect.objectContaining({
                        topLevelKeys: ["error"],
                        error: expect.objectContaining({
                            code: 429,
                            status: "RESOURCE_EXHAUSTED",
                            hasMessage: true
                        })
                    })
                })
            );
            expect(getConnection).not.toHaveBeenCalled();
        } finally {
            errorLog.mockRestore();
        }
    });

    test("rejects blank and oversized questions before contacting Gemini", async () => {
        await expect(askQuestion("   ", 17)).rejects.toMatchObject({
            statusCode: 400
        });
        await expect(askQuestion("x".repeat(501), 17)).rejects.toMatchObject({
            statusCode: 400
        });
        expect(global.fetch).not.toHaveBeenCalled();
    });

    test("cleans up an Oracle result cursor when reading records fails", async () => {
        mockGeminiResult(intentResult());
        const { connection, recordSet } = mockOracleResult({
            message: "Records returned."
        });
        recordSet.getRows.mockRejectedValue(new Error("cursor failure"));

        await expect(
            askQuestion("How much stock is SKU-42?", 17)
        ).rejects.toThrow("cursor failure");
        expect(recordSet.close).toHaveBeenCalled();
        expect(connection.close).toHaveBeenCalled();
    });

    test("rejects Oracle statuses outside the response contract", async () => {
        const errorLog = jest.spyOn(console, "error").mockImplementation(() => {});
        mockGeminiResult(intentResult());
        const { connection } = mockOracleResult({
            status: "UNSUPPORTED",
            message: "Unsupported.",
            records: []
        });

        await expect(
            askQuestion("How much stock is SKU-42?", 17)
        ).rejects.toMatchObject({ statusCode: 502 });
        expect(connection.close).toHaveBeenCalled();
        expect(errorLog).toHaveBeenCalledWith(
            "Oracle chatbot package returned an invalid response.",
            expect.objectContaining({
                intent: "stock",
                status: "UNSUPPORTED",
                statusType: "string",
                messageType: "string",
                recordsHasGetRows: true
            })
        );
        errorLog.mockRestore();
    });

    test("cleans question text before Gemini classification", () => {
        expect(cleanQuestion("  What is in stock?  ")).toBe("What is in stock?");
    });
});
