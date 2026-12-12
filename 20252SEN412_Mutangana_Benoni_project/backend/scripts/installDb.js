// Installs the Oracle schema and PL/SQL packages from ./database (every NN_*.sql file, in order).
//
//   npm run db:setup     create everything (fails if the tables already exist)
//   npm run db:reset     drop every table and package owned by the user first, then create everything
//   npm run db:add -- 26 27   run only the files that start with these numbers (keeps your users and data)
//
// 00_create_user.sql is NOT run here: run it once as SYSTEM in the XEPDB1 pluggable database.

import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import dotenv from 'dotenv';
import oracledb from 'oracledb';

dotenv.config();
oracledb.outFormat = oracledb.OUT_FORMAT_OBJECT;

const dir = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'database');
const reset = process.argv.includes('--reset');
const onlyIdx = process.argv.indexOf('--only');
const only = onlyIdx >= 0 ? process.argv.slice(onlyIdx + 1) : null; // e.g. ['26']

// Every statement in database/*.sql ends with a line holding only "/".
const PLSQL = /^(CREATE\s+(OR\s+REPLACE\s+)?(EDITIONABLE\s+)?(PACKAGE|PROCEDURE|FUNCTION|TRIGGER|TYPE)|BEGIN|DECLARE)\b/i;

const splitStatements = (text) =>
  text
    .split(/^\s*\/\s*$/m)
    .map((chunk) => (chunk.trim() + '\n').replace(/^(\s*--.*\n)+/, '').trim()) // leading comment lines
    .filter((chunk) => chunk.length > 0)
    // plain SQL must not end with ";" (PL/SQL blocks must)
    .map((chunk) => (PLSQL.test(chunk) ? chunk : chunk.replace(/;\s*$/, '')));

const connection = await oracledb.getConnection({
  user: process.env.ORACLE_USER || 'revision',
  password: process.env.ORACLE_PASSWORD,
  connectString: process.env.ORACLE_CONNECT_STRING || 'localhost:1521/XEPDB1',
  ...(process.env.ORACLE_WALLET_DIR
    ? {
        configDir: process.env.ORACLE_WALLET_DIR,
        walletLocation: process.env.ORACLE_WALLET_DIR,
        walletPassword: process.env.ORACLE_WALLET_PASSWORD || undefined
      }
    : {})
});

try {
  if (reset) {
    console.log('Dropping existing objects...');
    await connection.execute(`
      BEGIN
        FOR o IN (SELECT object_name, object_type FROM user_objects
                   WHERE object_type IN ('PACKAGE', 'FUNCTION', 'PROCEDURE')) LOOP
          EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
        END LOOP;
        FOR t IN (SELECT table_name FROM user_tables) LOOP
          EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
        END LOOP;
      END;`);
  }

  const files = fs
    .readdirSync(dir)
    .filter((f) => /^\d\d_.*\.sql$/.test(f) && !f.startsWith('00_'))
    .filter((f) => !only || only.some((n) => f.startsWith(n.padStart(2, '0') + '_')))
    .sort();

  for (const file of files) {
    console.log(`Running ${file}`);
    const text = fs.readFileSync(path.join(dir, file), 'utf8');
    for (const sql of splitStatements(text)) {
      try {
        await connection.execute(sql);
      } catch (err) {
        console.error(`\nFailed in ${file}:\n${sql.slice(0, 300)}...\n${err.message}`);
        process.exitCode = 1;
        throw err;
      }
    }
  }

  // CREATE PACKAGE succeeds even with compile errors, so check explicitly
  const errors = await connection.execute(
    `SELECT name, type, line, position, text FROM user_errors WHERE attribute = 'ERROR' ORDER BY name, type, sequence`
  );
  if (errors.rows.length) {
    console.error('\nPL/SQL compile errors:');
    for (const e of errors.rows) {
      console.error(`  ${e.NAME} (${e.TYPE}) line ${e.LINE}:${e.POSITION}  ${e.TEXT}`);
    }
    process.exitCode = 1;
  } else {
    console.log('\nDatabase installed. All packages compiled without errors.');
  }
} catch (err) {
  if (!process.exitCode) console.error(err.message);
  process.exitCode = 1;
} finally {
  await connection.close();
}
