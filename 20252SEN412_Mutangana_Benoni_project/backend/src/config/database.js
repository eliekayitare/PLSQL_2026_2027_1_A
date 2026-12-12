import oracledb from 'oracledb';

// Oracle connection pool + helpers for calling PL/SQL packages.
//
// Every package procedure used by the API has the shape
//     PROCEDURE name(p_param => ..., p_result OUT CLOB)
// where p_result is a JSON document. callJson() binds the parameters by name (the keys of the
// params object are the PL/SQL parameter names), runs the procedure, and parses p_result.

oracledb.outFormat = oracledb.OUT_FORMAT_OBJECT;

let pool = null;

// Application errors raised in PL/SQL with RAISE_APPLICATION_ERROR (see database/02_pkg_util.sql)
const STATUS_BY_APP_CODE = {
  20001: 400, // validation
  20002: 404, // not found
  20003: 403, // forbidden
  20004: 400, // conflict
  20005: 423, // locked
  20006: 401  // unauthorized
};

export class DbError extends Error {
  constructor(message, status = 500, code = null) {
    super(message);
    this.name = 'DbError';
    this.status = status;
    this.code = code;
    this.isDbError = true;
  }
}

// Turn Oracle errors caused by the caller's input into DbError; anything else is returned unchanged.
const toDbError = (err) => {
  if (err?.isDbError) return err;
  const text = String(err?.message || '');

  const app = text.match(/ORA-(200\d\d): ([^\n]*)/);
  if (app) {
    const code = Number(app[1]);
    return new DbError(app[2].trim(), STATUS_BY_APP_CODE[code] || 400, code);
  }

  const constraint = (text.match(/\(([\w$#.]+)\)/) || [])[1];
  switch (err?.errorNum) {
    case 1:     return new DbError('A record with these values already exists', 400, 1);
    case 1400:
    case 1407:  return new DbError('A required value is missing', 400, err.errorNum);
    case 2290:  return new DbError(`Invalid value${constraint ? ` (${constraint})` : ''}`, 400, 2290);
    case 2291:  return new DbError('A referenced record does not exist', 400, 2291);
    case 12899: return new DbError('A value is too long', 400, 12899);
    case 40441:
    case 40478: return new DbError('Invalid JSON value', 400, err.errorNum);
    default:    return err;
  }
};

export const isDbConnected = () => pool !== null;

export const closeDB = async () => {
  if (!pool) return;
  const closing = pool;
  pool = null;
  try {
    await closing.close(10);
    console.log('🔌 Oracle pool closed');
  } catch (err) {
    console.error('❌ Error closing Oracle pool:', err.message);
  }
};

// Optional: Oracle Autonomous Database (cloud) needs the wallet folder. Leave these empty for a local database.
export const connectionOptions = () => {
  const extra = {};
  if (process.env.ORACLE_WALLET_DIR) {
    extra.configDir = process.env.ORACLE_WALLET_DIR;
    extra.walletLocation = process.env.ORACLE_WALLET_DIR;
    if (process.env.ORACLE_WALLET_PASSWORD) extra.walletPassword = process.env.ORACLE_WALLET_PASSWORD;
  }
  return extra;
};

const connectDB = async () => {
  const user = process.env.ORACLE_USER || 'revision';
  const password = process.env.ORACLE_PASSWORD;
  const connectString = process.env.ORACLE_CONNECT_STRING || 'localhost:1521/XEPDB1';

  if (!password) {
    throw new Error('ORACLE_PASSWORD is not set (see .env.example)');
  }

  const created = await oracledb.createPool({
    user,
    password,
    connectString,
    poolMin: parseInt(process.env.ORACLE_POOL_MIN, 10) || 1,
    poolMax: parseInt(process.env.ORACLE_POOL_MAX, 10) || 10,
    poolIncrement: 1,
    poolTimeout: 60,
    ...connectionOptions()
  });

  // Fail fast if the credentials or service name are wrong
  const conn = await created.getConnection();
  try {
    await conn.execute('SELECT 1 FROM dual');
  } catch (err) {
    await created.close(0).catch(() => {});
    throw err;
  } finally {
    await conn.close().catch(() => {});
  }

  pool = created;
  console.log(`✅ Oracle connected: ${user}@${connectString}`);
};

// ---- bind helpers -------------------------------------------------------------------------

// Explicit CLOB bind (use for JSON text that may exceed 32 KB)
export const clob = (text) =>
  text === undefined || text === null ? null : { type: oracledb.DB_TYPE_CLOB, val: String(text) };
// JS value -> JSON text bound as CLOB
export const jsonClob = (value) =>
  value === undefined || value === null ? null : clob(JSON.stringify(value));

const toBind = (value) => {
  if (value === undefined || value === null) return null;
  if (value instanceof Date) return { type: oracledb.DB_TYPE_TIMESTAMP_TZ, val: value };
  if (typeof value === 'boolean') return value ? 1 : 0;
  return value; // string, number, or an explicit { type, val } definition
};

const readLob = async (lob) => {
  if (lob === null || lob === undefined) return null;
  const text = await lob.getData();
  lob.destroy();
  return text;
};

// Run `BEGIN <procedure>(p_x => :p_x, ..., p_result => :p_result); END;` on a pooled connection.
// A procedure that raises rolls back everything it did in that call.
export const callProc = async (procedure, params = {}, { withResult = true } = {}) => {
  if (!pool) {
    throw new DbError('Database is not connected', 503);
  }

  const binds = {};
  const args = [];
  for (const [name, value] of Object.entries(params)) {
    binds[name] = toBind(value);
    args.push(`${name} => :${name}`);
  }
  if (withResult) {
    binds.p_result = { dir: oracledb.BIND_OUT, type: oracledb.DB_TYPE_CLOB };
    args.push('p_result => :p_result');
  }

  let connection;
  try {
    connection = await pool.getConnection();
    const result = await connection.execute(
      `BEGIN ${procedure}(${args.join(', ')}); END;`,
      binds,
      { autoCommit: true }
    );
    return withResult ? await readLob(result.outBinds.p_result) : null;
  } catch (err) {
    throw toDbError(err);
  } finally {
    if (connection) {
      try {
        await connection.close();
      } catch (closeErr) {
        console.error('Oracle connection close error:', closeErr.message);
      }
    }
  }
};

// Procedure with a JSON p_result -> parsed value (null when the procedure returned NULL)
export const callJson = async (procedure, params = {}) => {
  const text = await callProc(procedure, params);
  return text ? JSON.parse(text) : null;
};

// Procedure without a result
export const callVoid = (procedure, params = {}) => callProc(procedure, params, { withResult: false });

export default connectDB;
