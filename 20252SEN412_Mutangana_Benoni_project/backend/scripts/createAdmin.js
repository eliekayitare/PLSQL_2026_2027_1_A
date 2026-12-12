// Creates (or promotes) an administrator account directly in Oracle.
// Admin is deliberately not selectable on the register page.
//
//   npm run admin:create -- admin@example.com "YourStrongPassword" Admin User
//
// Arguments: email, password, first name (optional), last name (optional).
import dotenv from 'dotenv';
import oracledb from 'oracledb';
import bcrypt from 'bcryptjs';

dotenv.config();

const [email, password, firstName = 'System', lastName = 'Admin'] = process.argv.slice(2);

if (!email || !password) {
  console.error('Usage: npm run admin:create -- <email> <password> [firstName] [lastName]');
  process.exit(1);
}
if (password.length < 8) {
  console.error('Use a password of at least 8 characters.');
  process.exit(1);
}

const connection = await oracledb.getConnection({
  user: process.env.ORACLE_USER || 'revision',
  password: process.env.ORACLE_PASSWORD,
  connectString: process.env.ORACLE_CONNECT_STRING || 'localhost:1521/FREEPDB1',
  ...(process.env.ORACLE_WALLET_DIR
    ? {
        configDir: process.env.ORACLE_WALLET_DIR,
        walletLocation: process.env.ORACLE_WALLET_DIR,
        walletPassword: process.env.ORACLE_WALLET_PASSWORD || undefined
      }
    : {})
});

try {
  const hash = await bcrypt.hash(password, 12);
  const mail = email.trim().toLowerCase();
  const existing = await connection.execute('SELECT id FROM users WHERE LOWER(email) = :e', { e: mail }, { outFormat: oracledb.OUT_FORMAT_OBJECT });
  if (existing.rows.length) {
    await connection.execute(
      `UPDATE users SET user_role = 'admin', password_hash = :h, is_verified = 1, is_active = 1 WHERE LOWER(email) = :e`,
      { h: hash, e: mail }
    );
    console.log(`Existing account ${mail} is now an admin and its password was reset.`);
  } else {
    await connection.execute(
      `INSERT INTO users (first_name, last_name, email, password_hash, user_role, is_verified, is_active)
       VALUES (:f, :l, :e, :h, 'admin', 1, 1)`,
      { f: firstName, l: lastName, e: mail, h: hash }
    );
    console.log(`Admin account created: ${mail}`);
  }
  await connection.commit();
} catch (err) {
  console.error('Could not create the admin:', err.message);
  process.exitCode = 1;
} finally {
  await connection.close();
}
