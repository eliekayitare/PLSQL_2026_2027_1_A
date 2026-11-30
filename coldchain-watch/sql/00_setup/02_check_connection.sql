-- Phase 0.  Run as COLDCHAIN. All three lines must return a result.
SELECT USER AS connected_as FROM dual;
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS container FROM dual;   -- expect XEPDB1
SELECT banner FROM v$version FETCH FIRST 1 ROWS ONLY;
