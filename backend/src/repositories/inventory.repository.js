
const oracledb = require("oracledb");
const { getConnection } = require("../config/database");

const OUT_FORMAT = oracledb.OUT_FORMAT_OBJECT;

async function getProducts() {
  let connection;

  try {
    connection = await getConnection();

    const result = await connection.execute(
      `SELECT
          p.PRODUCT_ID,
          p.PRODUCT_NO,
          p.PRODUCT_DESCRIPTION,
          p.SEGMENT_ID,
          ps.SEGMENT_CODE,
          ps.SEGMENT_DESCRIPTION,
          sc.SUBCATEGORY_NAME,
          pc.CATEGORY_NAME,
          pd.DIVISION_NAME,
          p.SUPPLIER_ID,
          s.SUPPLIER_CODE
       FROM PRODUCTS p
       JOIN PRODUCT_SEGMENTS ps
         ON ps.SEGMENT_ID = p.SEGMENT_ID
       JOIN PRODUCT_SUBCATEGORIES sc
         ON sc.SUBCATEGORY_ID = ps.SUBCATEGORY_ID
       JOIN PRODUCT_CATEGORIES pc
         ON pc.CATEGORY_ID = sc.CATEGORY_ID
       JOIN PRODUCT_DIVISIONS pd
         ON pd.DIVISION_ID = pc.DIVISION_ID
       JOIN SUPPLIERS s
         ON s.SUPPLIER_ID = p.SUPPLIER_ID
       ORDER BY p.PRODUCT_NO`,
      [],
      { outFormat: OUT_FORMAT }
    );

    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function getStores() {
  let connection;

  try {
    connection = await getConnection();

    const result = await connection.execute(
      `SELECT STORE_ID, STORE_CODE, STORE_TYPE
       FROM STORES
       ORDER BY STORE_CODE`,
      [],
      { outFormat: OUT_FORMAT }
    );

    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function getStockBalances(storeId = null) {
  let connection;

  try {
    connection = await getConnection();

    const result = await connection.execute(
      `SELECT
          b.BALANCE_ID,
          b.PRODUCT_ID,
          p.PRODUCT_NO,
          p.PRODUCT_DESCRIPTION,
          b.STORE_ID,
          st.STORE_CODE,
          b.QUANTITY_ON_HAND,
          b.BASELINE_DATE,
          b.LAST_UPDATED
       FROM STOCK_BALANCES b
       JOIN PRODUCTS p
         ON p.PRODUCT_ID = b.PRODUCT_ID
       JOIN STORES st
         ON st.STORE_ID = b.STORE_ID
       WHERE (:storeId IS NULL OR b.STORE_ID = :storeId)
       ORDER BY p.PRODUCT_NO, st.STORE_CODE`,
      { storeId },
      { outFormat: OUT_FORMAT }
    );

    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function getStockMovements(storeId = null, limit = 100) {
  let connection;

  try {
    connection = await getConnection();

    const result = await connection.execute(
      `SELECT
          m.MOVEMENT_ID,
          m.PRODUCT_ID,
          p.PRODUCT_NO,
          p.PRODUCT_DESCRIPTION,
          m.STORE_ID,
          st.STORE_CODE,
          m.MOVEMENT_TYPE,
          m.QUANTITY,
          m.ADJUSTMENT_DIRECTION,
          m.MOVEMENT_DATE,
          m.REFERENCE_TYPE,
          m.REFERENCE_ID,
          m.NOTES
       FROM STOCK_MOVEMENTS m
       JOIN PRODUCTS p
         ON p.PRODUCT_ID = m.PRODUCT_ID
       JOIN STORES st
         ON st.STORE_ID = m.STORE_ID
       WHERE (:storeId IS NULL OR m.STORE_ID = :storeId)
       ORDER BY m.MOVEMENT_DATE DESC, m.MOVEMENT_ID DESC
       FETCH FIRST :limit ROWS ONLY`,
      { storeId, limit },
      { outFormat: OUT_FORMAT }
    );

    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function getStockAlerts(storeId = null) {
  let connection;

  try {
    connection = await getConnection();

    const result = await connection.execute(
      `SELECT
          a.ALERT_ID,
          a.PRODUCT_ID,
          p.PRODUCT_NO,
          p.PRODUCT_DESCRIPTION,
          a.STORE_ID,
          st.STORE_CODE,
          a.ALERT_TYPE,
          a.ALERT_MESSAGE,
          a.SEVERITY,
          a.ALERT_STATUS,
          a.CREATED_AT,
          a.RESOLVED_AT
       FROM STOCK_ALERTS a
       JOIN PRODUCTS p
         ON p.PRODUCT_ID = a.PRODUCT_ID
       JOIN STORES st
         ON st.STORE_ID = a.STORE_ID
       WHERE (:storeId IS NULL OR a.STORE_ID = :storeId)
       ORDER BY
          CASE a.SEVERITY
            WHEN 'CRITICAL' THEN 1
            WHEN 'HIGH' THEN 2
            WHEN 'MEDIUM' THEN 3
            ELSE 4
          END,
          a.CREATED_AT DESC`,
      { storeId },
      { outFormat: OUT_FORMAT }
    );

    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

module.exports = {
  getProducts,
  getStores,
  getStockBalances,
  getStockMovements,
  getStockAlerts
};
