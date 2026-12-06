const oracledb = require("oracledb");
const { getConnection } = require("../config/database");

const OUT_FORMAT = oracledb.OUT_FORMAT_OBJECT;

async function checkRole(connection, userId, roleName) {
  await connection.execute(
    `BEGIN
       PKG_ACCESS_CONTROL.CHECK_ROLE(
         P_USER_ID => :userId,
         P_REQUIRED_ROLE => :roleName
       );
     END;`,
    { userId, roleName }
  );
}

async function listUsers(userId) {
  let connection;
  try {
    connection = await getConnection();
    await checkRole(connection, userId, "ADMIN");
    const result = await connection.execute(
      `SELECT
          U.USER_ID,
          U.USERNAME,
          U.FULL_NAME,
          U.EMAIL,
          U.IS_ACTIVE,
          U.CREATED_AT,
          R.ROLE_NAME,
          R.DESCRIPTION AS ROLE_DESCRIPTION
       FROM APP_USERS U
       JOIN APP_ROLES R ON R.ROLE_ID = U.ROLE_ID
       ORDER BY U.USERNAME`,
      [],
      { outFormat: OUT_FORMAT }
    );
    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function listRoles(userId) {
  let connection;
  try {
    connection = await getConnection();
    await checkRole(connection, userId, "ADMIN");
    const result = await connection.execute(
      `SELECT ROLE_ID, ROLE_NAME, DESCRIPTION
       FROM APP_ROLES
       ORDER BY ROLE_NAME`,
      [],
      { outFormat: OUT_FORMAT }
    );
    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function isUserIdentityTaken(username, email) {
  let connection;
  try {
    connection = await getConnection();
    const result = await connection.execute(
      `SELECT COUNT(*) AS MATCH_COUNT
       FROM APP_USERS
       WHERE UPPER(USERNAME) = UPPER(:username)
          OR LOWER(EMAIL) = LOWER(:email)`,
      { username, email },
      { outFormat: OUT_FORMAT }
    );
    return Number(result.rows[0].MATCH_COUNT) > 0;
  } finally {
    if (connection) await connection.close();
  }
}

async function getUserById(actorId, userId) {
  let connection;
  try {
    connection = await getConnection();
    await checkRole(connection, actorId, "ADMIN");
    const result = await connection.execute(
      `SELECT
          U.USER_ID,
          U.USERNAME,
          U.FULL_NAME,
          U.EMAIL,
          U.IS_ACTIVE,
          U.CREATED_AT,
          R.ROLE_NAME,
          R.DESCRIPTION AS ROLE_DESCRIPTION
       FROM APP_USERS U
       JOIN APP_ROLES R ON R.ROLE_ID = U.ROLE_ID
       WHERE U.USER_ID = :userId`,
      { userId },
      { outFormat: OUT_FORMAT }
    );
    return result.rows[0] || null;
  } finally {
    if (connection) await connection.close();
  }
}

async function logAction(connection, userId, actionType, tableName, recordId, details) {
  await connection.execute(
    `BEGIN
       PKG_AUDIT_LOG.LOG_ACTION(
         P_USER_ID => :userId,
         P_ACTION_TYPE => :actionType,
         P_TABLE_NAME => :tableName,
         P_RECORD_ID => :recordId,
         P_ACTION_DETAILS => :details
       );
     END;`,
    {
      userId,
      actionType,
      tableName,
      recordId,
      details: String(details || "").slice(0, 1000),
    }
  );
}

async function createUser(actorId, user) {
  let connection;
  try {
    connection = await getConnection();
    await checkRole(connection, actorId, "ADMIN");
    const result = await connection.execute(
      `INSERT INTO APP_USERS (
         ROLE_ID, USERNAME, PASSWORD_HASH, FULL_NAME, EMAIL, IS_ACTIVE
       ) VALUES (
         :roleId, :username, :passwordHash, :fullName, :email, 'Y'
       )
       RETURNING USER_ID INTO :userId`,
      {
        roleId: user.roleId,
        username: user.username,
        passwordHash: user.passwordHash,
        fullName: user.fullName,
        email: user.email,
        userId: { dir: oracledb.BIND_OUT, type: oracledb.NUMBER },
      }
    );
    const userId = result.outBinds.userId[0];
    await logAction(
      connection,
      actorId,
      "USER_CREATED",
      "APP_USERS",
      userId,
      `Created username=${user.username}; role=${user.roleName}; active=Y.`
    );
    await connection.commit();
    return userId;
  } catch (error) {
    if (connection) await connection.rollback();
    throw error;
  } finally {
    if (connection) await connection.close();
  }
}

async function updateUser(actorId, targetId, changes) {
  let connection;
  try {
    connection = await getConnection();
    await checkRole(connection, actorId, "ADMIN");

    const adminRole = await connection.execute(
      `SELECT ROLE_ID
       FROM APP_ROLES
       WHERE ROLE_NAME = 'ADMIN'
       FOR UPDATE`,
      [],
      { outFormat: OUT_FORMAT }
    );
    const currentResult = await connection.execute(
      `SELECT
          U.USER_ID,
          U.USERNAME,
          U.FULL_NAME,
          U.EMAIL,
          U.IS_ACTIVE,
          U.ROLE_ID,
          R.ROLE_NAME
       FROM APP_USERS U
       JOIN APP_ROLES R ON R.ROLE_ID = U.ROLE_ID
       WHERE U.USER_ID = :targetId
       FOR UPDATE OF U.ROLE_ID`,
      { targetId },
      { outFormat: OUT_FORMAT }
    );
    const current = currentResult.rows[0];
    if (!current) {
      const error = new Error("User was not found.");
      error.statusCode = 404;
      throw error;
    }

    const nextRoleName = changes.roleName || current.ROLE_NAME;
    const nextActive =
      changes.isActive ?? (current.IS_ACTIVE === "Y");
    if (
      current.ROLE_NAME === "ADMIN" &&
      current.IS_ACTIVE === "Y" &&
      (nextRoleName !== "ADMIN" || !nextActive)
    ) {
      const countResult = await connection.execute(
        `SELECT COUNT(*) AS ACTIVE_ADMIN_COUNT
         FROM APP_USERS
         WHERE ROLE_ID = :adminRoleId
           AND IS_ACTIVE = 'Y'`,
        { adminRoleId: adminRole.rows[0]?.ROLE_ID },
        { outFormat: OUT_FORMAT }
      );
      if (Number(countResult.rows[0].ACTIVE_ADMIN_COUNT) <= 1) {
        const error = new Error("The last active administrator cannot be demoted or deactivated.");
        error.statusCode = 409;
        throw error;
      }
    }

    await connection.execute(
      `UPDATE APP_USERS
       SET FULL_NAME = NVL(:fullName, FULL_NAME),
           EMAIL = NVL(:email, EMAIL),
           ROLE_ID = NVL(:roleId, ROLE_ID),
           IS_ACTIVE = NVL(:isActive, IS_ACTIVE),
           PASSWORD_HASH = NVL(:passwordHash, PASSWORD_HASH)
       WHERE USER_ID = :targetId`,
      {
        fullName: changes.fullName ?? null,
        email: changes.email ?? null,
        roleId: changes.roleId ?? null,
        isActive:
          changes.isActive === undefined ? null : changes.isActive ? "Y" : "N",
        passwordHash: changes.passwordHash ?? null,
        targetId,
      }
    );

    if (
      (changes.fullName && changes.fullName !== current.FULL_NAME) ||
      (changes.email && changes.email !== current.EMAIL)
    ) {
      await logAction(
        connection,
        actorId,
        "USER_UPDATED",
        "APP_USERS",
        targetId,
        `Profile updated; fullName=${current.FULL_NAME} -> ${changes.fullName || current.FULL_NAME}; email=${current.EMAIL} -> ${changes.email || current.EMAIL}.`
      );
    }
    if (
      changes.roleName &&
      changes.roleName.toUpperCase() !== current.ROLE_NAME.toUpperCase()
    ) {
      await logAction(
        connection,
        actorId,
        "USER_ROLE_CHANGED",
        "APP_USERS",
        targetId,
        `Role changed from ${current.ROLE_NAME} to ${changes.roleName}.`
      );
    }
    if (changes.isActive !== undefined && changes.isActive !== (current.IS_ACTIVE === "Y")) {
      await logAction(
        connection,
        actorId,
        changes.isActive ? "USER_REACTIVATED" : "USER_DEACTIVATED",
        "APP_USERS",
        targetId,
        `Account active changed from ${current.IS_ACTIVE} to ${changes.isActive ? "Y" : "N"}.`
      );
    }
    if (changes.passwordHash) {
      await logAction(
        connection,
        actorId,
        "USER_PASSWORD_CHANGED",
        "APP_USERS",
        targetId,
        "Password hash updated."
      );
    }

    await connection.commit();
    return getUserById(actorId, targetId);
  } catch (error) {
    if (connection) await connection.rollback();
    throw error;
  } finally {
    if (connection) await connection.close();
  }
}

async function listAuditLogs(userId, limit) {
  let connection;
  try {
    connection = await getConnection();
    await checkRole(connection, userId, "ADMIN");
    const result = await connection.execute(
      `SELECT
          A.AUDIT_ID,
          A.USER_ID,
          U.USERNAME,
          U.FULL_NAME,
          A.ACTION_TYPE,
          A.TABLE_NAME,
          A.RECORD_ID,
          A.ACTION_DETAILS,
          A.ACTION_DATE
       FROM AUDIT_LOGS A
       LEFT JOIN APP_USERS U ON U.USER_ID = A.USER_ID
       ORDER BY A.ACTION_DATE DESC, A.AUDIT_ID DESC
       FETCH FIRST :limit ROWS ONLY`,
      { limit },
      { outFormat: OUT_FORMAT }
    );
    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function listThresholds(userId, roleName) {
  let connection;
  try {
    connection = await getConnection();
    await checkRole(connection, userId, roleName);
    const result = await connection.execute(
      `SELECT
          T.THRESHOLD_ID,
          T.PRODUCT_ID,
          P.PRODUCT_NO,
          P.PRODUCT_DESCRIPTION,
          T.STORE_ID,
          S.STORE_CODE,
          T.MINIMUM_QUANTITY,
          T.REORDER_QUANTITY,
          T.IS_ACTIVE,
          T.CREATED_BY,
          T.CREATED_AT,
          T.UPDATED_AT
       FROM STOCK_THRESHOLDS T
       JOIN PRODUCTS P ON P.PRODUCT_ID = T.PRODUCT_ID
       JOIN STORES S ON S.STORE_ID = T.STORE_ID
       WHERE T.IS_ACTIVE = 'Y'
       ORDER BY P.PRODUCT_NO, S.STORE_CODE`,
      [],
      { outFormat: OUT_FORMAT }
    );
    return result.rows;
  } finally {
    if (connection) await connection.close();
  }
}

async function setThreshold(userId, threshold) {
  let connection;
  try {
    connection = await getConnection();
    await connection.execute(
      `BEGIN
         PKG_STOCK_ALERT.SET_THRESHOLD(
           P_USER_ID => :userId,
           P_PRODUCT_ID => :productId,
           P_STORE_ID => :storeId,
           P_MINIMUM_QUANTITY => :minimumQuantity,
           P_REORDER_QUANTITY => :reorderQuantity
         );
       END;`,
      {
        userId,
        productId: threshold.productId,
        storeId: threshold.storeId,
        minimumQuantity: threshold.minimumQuantity,
        reorderQuantity: threshold.reorderQuantity,
      }
    );
    const result = await connection.execute(
      `SELECT
          T.THRESHOLD_ID,
          T.PRODUCT_ID,
          P.PRODUCT_NO,
          P.PRODUCT_DESCRIPTION,
          T.STORE_ID,
          S.STORE_CODE,
          T.MINIMUM_QUANTITY,
          T.REORDER_QUANTITY,
          T.IS_ACTIVE,
          T.UPDATED_AT
       FROM STOCK_THRESHOLDS T
       JOIN PRODUCTS P ON P.PRODUCT_ID = T.PRODUCT_ID
       JOIN STORES S ON S.STORE_ID = T.STORE_ID
       WHERE T.PRODUCT_ID = :productId
         AND T.STORE_ID = :storeId`,
      {
        productId: threshold.productId,
        storeId: threshold.storeId,
      },
      { outFormat: OUT_FORMAT }
    );
    await connection.commit();
    return result.rows[0];
  } catch (error) {
    if (connection) await connection.rollback();
    throw error;
  } finally {
    if (connection) await connection.close();
  }
}

module.exports = {
  listUsers,
  listRoles,
  isUserIdentityTaken,
  getUserById,
  createUser,
  updateUser,
  listAuditLogs,
  listThresholds,
  setThreshold,
};
