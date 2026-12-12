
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

async function getStockOutPrerequisites(productTerm, storeCode) {
  let connection;

  try {
    connection = await getConnection();
    const products = productTerm
      ? await connection.execute(
          `SELECT PRODUCT_ID, PRODUCT_NO, PRODUCT_DESCRIPTION
           FROM (
             SELECT PRODUCT_ID, PRODUCT_NO, PRODUCT_DESCRIPTION
             FROM PRODUCTS
             WHERE UPPER(PRODUCT_NO) = UPPER(:productTerm)
                OR INSTR(LOWER(PRODUCT_DESCRIPTION), LOWER(:productTerm)) > 0
             ORDER BY CASE
               WHEN UPPER(PRODUCT_NO) = UPPER(:productTerm) THEN 0
               ELSE 1
             END, PRODUCT_NO
           )
           WHERE ROWNUM <= 10`,
          { productTerm },
          { outFormat: OUT_FORMAT }
        )
      : { rows: [] };
    const stores = storeCode
      ? await connection.execute(
          `SELECT STORE_ID, STORE_CODE
           FROM STORES
           WHERE UPPER(STORE_CODE) = UPPER(:storeCode)
           ORDER BY STORE_CODE
           FETCH FIRST 10 ROWS ONLY`,
          { storeCode },
          { outFormat: OUT_FORMAT }
        )
      : { rows: [] };
    let balance = null;

    if (products.rows.length === 1 && stores.rows.length === 1) {
      const result = await connection.execute(
        `SELECT QUANTITY_ON_HAND
         FROM STOCK_BALANCES
         WHERE PRODUCT_ID = :productId
           AND STORE_ID = :storeId`,
        {
          productId: products.rows[0].PRODUCT_ID,
          storeId: stores.rows[0].STORE_ID,
        },
        { outFormat: OUT_FORMAT }
      );
      balance = result.rows[0] || null;
    }

    return {
      products: products.rows,
      stores: stores.rows,
      balance,
    };
  } finally {
    if (connection) await connection.close();
  }
}

async function getStockMovements(filters = {}) {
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
          m.NOTES,
          movement_users.USER_ID AS RECORDED_BY_USER_ID,
          movement_users.FULL_NAME AS RECORDED_BY
       FROM STOCK_MOVEMENTS m
       JOIN PRODUCTS p
         ON p.PRODUCT_ID = m.PRODUCT_ID
       JOIN STORES st
         ON st.STORE_ID = m.STORE_ID
       LEFT JOIN (
          SELECT
              a.RECORD_ID,
              MAX(a.USER_ID) KEEP (DENSE_RANK LAST ORDER BY a.ACTION_DATE) AS USER_ID,
              MAX(u.FULL_NAME) KEEP (DENSE_RANK LAST ORDER BY a.ACTION_DATE) AS FULL_NAME
          FROM AUDIT_LOGS a
          LEFT JOIN APP_USERS u
            ON u.USER_ID = a.USER_ID
          WHERE a.TABLE_NAME = 'STOCK_MOVEMENTS'
          GROUP BY a.RECORD_ID
       ) movement_users
         ON movement_users.RECORD_ID = m.MOVEMENT_ID
       WHERE (:storeId IS NULL OR m.STORE_ID = :storeId)
         AND (:productId IS NULL OR m.PRODUCT_ID = :productId)
         AND (
            :productTerm IS NULL
            OR LOWER(p.PRODUCT_NO) LIKE '%' || LOWER(:productTerm) || '%'
            OR LOWER(p.PRODUCT_DESCRIPTION) LIKE '%' || LOWER(:productTerm) || '%'
         )
         AND (
            :movementType IS NULL
            OR (:movementType = 'TRANSFER' AND m.REFERENCE_TYPE = 'TRANSFER')
            OR m.MOVEMENT_TYPE = :movementType
         )
         AND (:startDate IS NULL OR m.MOVEMENT_DATE >= TO_DATE(:startDate, 'YYYY-MM-DD'))
         AND (:endDate IS NULL OR m.MOVEMENT_DATE < TO_DATE(:endDate, 'YYYY-MM-DD') + 1)
         AND (:userId IS NULL OR movement_users.USER_ID = :userId)
         AND (
            :referenceTerm IS NULL
            OR LOWER(NVL(m.REFERENCE_TYPE, ' ')) LIKE '%' || LOWER(:referenceTerm) || '%'
            OR TO_CHAR(m.REFERENCE_ID) LIKE '%' || :referenceTerm || '%'
            OR LOWER(NVL(m.NOTES, ' ')) LIKE '%' || LOWER(:referenceTerm) || '%'
         )
       ORDER BY m.MOVEMENT_DATE DESC, m.MOVEMENT_ID DESC
       FETCH FIRST :limit ROWS ONLY`,
      {
        storeId: filters.storeId,
        productId: filters.productId,
        productTerm: filters.productTerm,
        movementType: filters.movementType,
        startDate: filters.startDate,
        endDate: filters.endDate,
        userId: filters.userId,
        referenceTerm: filters.referenceTerm,
        limit: filters.limit,
      },
      { outFormat: OUT_FORMAT }
    );

    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function recordStockMovement(movement) {
  return executeMovement(
    `BEGIN
       PKG_STOCK_MOVEMENT.RECORD_MOVEMENT(
         P_USER_ID => :userId,
         P_PRODUCT_ID => :productId,
         P_STORE_ID => :storeId,
         P_MOVEMENT_TYPE => :movementType,
         P_QUANTITY => :quantity,
         P_ADJUSTMENT_DIRECTION => NULL,
         P_NOTES => :notes,
         P_REFERENCE_TYPE => :referenceType,
         P_REFERENCE_ID => :referenceId,
         P_MOVEMENT_DATE => TO_TIMESTAMP(:movementDate, 'YYYY-MM-DD'),
         P_REQUEST_KEY => :requestKey
       );
     END;`,
    {
      userId: movement.userId,
      productId: movement.productId,
      storeId: movement.storeId,
      movementType: movement.movementType,
      quantity: movement.quantity,
      notes: movement.notes,
      referenceType: movement.referenceType,
      referenceId: movement.referenceId,
      movementDate: movement.movementDate,
      requestKey: movement.requestKey,
    },
    false,
    `SELECT
        M.MOVEMENT_ID,
        M.MOVEMENT_TYPE,
        M.QUANTITY,
        M.MOVEMENT_DATE,
        M.NOTES,
        P.PRODUCT_NO,
        P.PRODUCT_DESCRIPTION,
        ST.STORE_CODE
     FROM STOCK_MOVEMENTS M
     JOIN PRODUCTS P ON P.PRODUCT_ID = M.PRODUCT_ID
     JOIN STORES ST ON ST.STORE_ID = M.STORE_ID
     WHERE M.REQUEST_KEY = :requestKey`,
    { requestKey: movement.requestKey }
  );
}

async function transferStock(movement) {
  const result = await executeMovement(
    `BEGIN
       PKG_STOCK_MOVEMENT.TRANSFER_STOCK(
         P_USER_ID => :userId,
         P_PRODUCT_ID => :productId,
         P_SOURCE_STORE_ID => :sourceStoreId,
         P_DESTINATION_STORE_ID => :destinationStoreId,
         P_QUANTITY => :quantity,
         P_MOVEMENT_DATE => TO_TIMESTAMP(:movementDate, 'YYYY-MM-DD'),
         P_NOTES => :notes,
         P_REQUEST_KEY => :requestKey,
         P_TRANSFER_ID => :transferId
       );
     END;`,
    {
      userId: movement.userId,
      productId: movement.productId,
      sourceStoreId: movement.sourceStoreId,
      destinationStoreId: movement.destinationStoreId,
      quantity: movement.quantity,
      movementDate: movement.movementDate,
      notes: movement.notes,
      requestKey: movement.requestKey,
    },
    true
  );

  return result.transferId;
}

async function executeMovement(
  statement,
  binds,
  returnsTransferId = false,
  readbackStatement = null,
  readbackBinds = null
) {
  let connection;

  try {
    connection = await getConnection();
    const executionBinds = returnsTransferId
      ? {
          ...binds,
          transferId: {
            dir: oracledb.BIND_OUT,
            type: oracledb.NUMBER,
          },
        }
      : binds;
    const result = await connection.execute(statement, executionBinds);
    let recordedMovement;
    if (readbackStatement) {
      const readback = await connection.execute(
        readbackStatement,
        readbackBinds,
        { outFormat: OUT_FORMAT }
      );
      recordedMovement = readback.rows[0];
      if (!recordedMovement) {
        throw new Error("The stock movement was not available after the PL/SQL call.");
      }
    }
    await connection.commit();
    if (returnsTransferId) return result.outBinds;
    return recordedMovement;
  } catch (error) {
    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error("Stock movement rollback failed.", {
          errorCode: rollbackError.errorNum || rollbackError.code || "UNKNOWN",
        });
      }
    }
    throw error;
  } finally {
    if (connection) await connection.close();
  }
}

async function recordMovementFailure({ userId, actionType, details }) {
  let connection;

  try {
    connection = await getConnection();
    await connection.execute(
      `BEGIN
         PKG_AUDIT_LOG.LOG_ACTION(
           P_USER_ID => :userId,
           P_ACTION_TYPE => :actionType,
           P_TABLE_NAME => 'STOCK_MOVEMENTS',
           P_RECORD_ID => NULL,
           P_ACTION_DETAILS => :details
         );
       END;`,
      {
        userId,
        actionType,
        details: String(details).slice(0, 1000),
      }
    );
    await connection.commit();
  } catch (error) {
    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error("Movement rejection audit rollback failed.", {
          errorCode: rollbackError.errorNum || rollbackError.code || "UNKNOWN",
        });
      }
    }
    throw error;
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
          a.RESOLVED_AT,
          a.ACTUAL_PRICE,
          a.PREDICTED_PRICE,
          a.PRICE_DIFFERENCE,
          a.REFERENCE_DATE,
          a.FORECAST_ID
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
  getStockOutPrerequisites,
  getStockMovements,
  recordStockMovement,
  transferStock,
  getStockAlerts,
  recordMovementFailure
};
