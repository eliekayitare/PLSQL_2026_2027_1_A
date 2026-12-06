const oracledb = require("oracledb");
const { getConnection } = require("../config/database");

const SALES_FROM = `
  FROM SALES S
  JOIN PRODUCTS P ON P.PRODUCT_ID = S.PRODUCT_ID
  JOIN STORES ST ON ST.STORE_ID = S.STORE_ID
  JOIN SUPPLIERS SUP ON SUP.SUPPLIER_ID = S.SUPPLIER_ID
  JOIN SALES_CHANNELS CH ON CH.CHANNEL_ID = S.CHANNEL_ID
`;

const SALES_FILTERS = `
  WHERE (:productTerm IS NULL
         OR INSTR(LOWER(P.PRODUCT_NO), LOWER(:productTerm)) > 0
         OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(:productTerm)) > 0)
    AND (:storeCode IS NULL OR UPPER(ST.STORE_CODE) = UPPER(:storeCode))
    AND (:startDate IS NULL
         OR S.TRANSACTION_DATE >= TO_DATE(:startDate, 'YYYY-MM-DD'))
    AND (:endDate IS NULL
         OR S.TRANSACTION_DATE < TO_DATE(:endDate, 'YYYY-MM-DD') + 1)
`;

async function listSales({ productTerm, storeCode, startDate, endDate, limit }) {
  let connection;

  try {
    connection = await getConnection();
    const binds = { productTerm, storeCode, startDate, endDate };
    const records = await connection.execute(
      `SELECT *
       FROM (
         SELECT
           S.SALE_ID,
           P.PRODUCT_ID,
           P.PRODUCT_NO,
           P.PRODUCT_DESCRIPTION,
           ST.STORE_ID,
           ST.STORE_CODE,
           SUP.SUPPLIER_CODE,
           CH.CHANNEL_NAME,
           S.TRANSACTION_DATE,
           S.SALES_TYPE,
           S.IS_RETURN,
           S.REASON_OF_RETURN,
           S.QTY_SOLD,
           S.SALES_AMOUNT,
           S.COGS,
           S.NUMBER_OF_TRANSACTIONS
         ${SALES_FROM}
         ${SALES_FILTERS}
         ORDER BY S.TRANSACTION_DATE DESC, S.SALE_ID DESC
       )
       WHERE ROWNUM <= :limit`,
      { ...binds, limit },
      { outFormat: oracledb.OUT_FORMAT_OBJECT },
    );
    const summary = await connection.execute(
      `SELECT
         COUNT(*) AS RECORD_COUNT,
         NVL(SUM(S.SALES_AMOUNT), 0) AS NET_SALES,
         NVL(SUM(S.QTY_SOLD), 0) AS NET_QUANTITY,
         NVL(SUM(S.NUMBER_OF_TRANSACTIONS), 0) AS TRANSACTION_COUNT
       ${SALES_FROM}
       ${SALES_FILTERS}`,
      binds,
      { outFormat: oracledb.OUT_FORMAT_OBJECT },
    );

    return {
      records: records.rows,
      summary: summary.rows[0],
      limit,
    };
  } finally {
    if (connection) await connection.close();
  }
}

module.exports = { listSales };