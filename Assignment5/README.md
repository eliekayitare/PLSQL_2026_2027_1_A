**0.1 REGISTRAR_LOG and REGISTRAR_LOG_SEQ**

Assignment 4 already created them, so they are kept. On a fresh database they are missing and are created here. EXECUTE IMMEDIATE is needed because DDL cannot be written directly inside PL/SQL, and because a static reference to a table that does not exist yet would stop the block from compiling.
