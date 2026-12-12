// Loads the simulated raw marks into Oracle, runs the PL/SQL cleaning, and exports CSV files for the notebook.
//
//   npm run dataset:load
//
// Reads  ../data/raw_marks_simulated.csv        (created by data/generate_dataset.py)
// Writes ../analysis/exports/clean_marks.csv     (ds_clean_marks)
//        ../analysis/exports/student_term.csv    (view v_student_term)
//        ../analysis/exports/cleaning_log.csv    (ds_cleaning_log)

import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import dotenv from 'dotenv';
import oracledb from 'oracledb';

dotenv.config();
oracledb.outFormat = oracledb.OUT_FORMAT_OBJECT;
oracledb.fetchAsString = [oracledb.CLOB];

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const rawFile = path.join(root, 'data', 'raw_marks_simulated.csv');
const outDir = path.join(root, 'analysis', 'exports');

if (!fs.existsSync(rawFile)) {
  console.error(`Missing ${rawFile}. Run: python data/generate_dataset.py (from the project root)`);
  process.exit(1);
}

const lines = fs.readFileSync(rawFile, 'utf8').split(/\r?\n/).filter((l) => l.length > 0);
const header = lines[0].split(',');
const num = (v) => (v === '' || v === undefined ? null : Number(v));
const binds = lines.slice(1).map((line) => {
  const c = Object.fromEntries(line.split(',').map((v, i) => [header[i], v])); // spaces are kept on purpose
  return {
    id: Number(c.record_id),
    stu: c.student_code,
    school: c.school_code,
    cls: c.class_level,
    year: num(c.school_year),
    term: num(c.term),
    subject: c.subject,
    mark: num(c.mark),
    max: num(c.max_mark),
    hours: num(c.study_hours_week),
    practice: num(c.practice_avg)
  };
});

const toCsv = (rows) => {
  if (rows.length === 0) return '';
  const cols = Object.keys(rows[0]);
  return [cols.join(','), ...rows.map((r) => cols.map((k) => (r[k] ?? '')).join(','))].join('\n') + '\n';
};

const connection = await oracledb.getConnection({
  user: process.env.ORACLE_USER || 'revision',
  password: process.env.ORACLE_PASSWORD,
  connectString: process.env.ORACLE_CONNECT_STRING || 'localhost:1521/XEPDB1',
  ...(process.env.ORACLE_WALLET_DIR
    ? { configDir: process.env.ORACLE_WALLET_DIR, walletLocation: process.env.ORACLE_WALLET_DIR, walletPassword: process.env.ORACLE_WALLET_PASSWORD || undefined }
    : {})
});

try {
  await connection.execute('DELETE FROM ds_raw_marks');
  await connection.executeMany(
    `INSERT INTO ds_raw_marks (record_id, student_code, school_code, class_level, school_year, term, subject, mark, max_mark, study_hours_week, practice_avg)
     VALUES (:id, :stu, :school, :cls, :year, :term, :subject, :mark, :max, :hours, :practice)`,
    binds
  );
  await connection.commit();
  console.log(`Loaded ${binds.length} raw rows.`);

  const res = await connection.execute(
    'BEGIN pkg_dataset.clean_all(:r); END;',
    { r: { dir: oracledb.BIND_OUT, type: oracledb.CLOB } }
  );
  await connection.commit();
  const lob = res.outBinds.r;
  const text = typeof lob === 'string' ? lob : await lob.getData();
  if (lob && typeof lob.destroy === 'function') lob.destroy();
  console.log('Cleaning result:', JSON.stringify(JSON.parse(text), null, 2));

  fs.mkdirSync(outDir, { recursive: true });
  const dump = async (sql, file) => {
    const { rows } = await connection.execute(sql);
    const lower = rows.map((r) => Object.fromEntries(Object.entries(r).map(([k, v]) => [k.toLowerCase(), v instanceof Date ? v.toISOString() : v])));
    fs.writeFileSync(path.join(outDir, file), toCsv(lower));
    console.log(`Wrote ${file} (${rows.length} rows)`);
  };
  await dump('SELECT student_code, school_code, term, subject_name, mark_pct, study_hours_week, practice_avg FROM ds_clean_marks ORDER BY student_code, term, subject_name', 'clean_marks.csv');
  await dump('SELECT student_code, school_code, term, subjects_reported, avg_pct, study_hours_week, practice_avg FROM v_student_term ORDER BY student_code, term', 'student_term.csv');
  await dump('SELECT step, row_count FROM ds_cleaning_log ORDER BY step', 'cleaning_log.csv');
} finally {
  await connection.close();
}
