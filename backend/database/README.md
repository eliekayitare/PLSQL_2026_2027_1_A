
# Database

## Overview

This folder contains the Oracle SQL scripts required to create the EVOLUA database objects and insert initial reference data.

**Database:** Oracle Database 21c XE  
**Pluggable database:** XEPDB1  
**Schema:** STOCK

## Folder Structure

- `tables/` – Table definitions.
- `constraints/` – Primary keys, unique constraints, check constraints and foreign keys.
- `packages/` – Package specifications and package bodies, including the read-only chatbot
  response package.
- `procedures/` – Standalone procedures.
- `triggers/` – Database triggers.
- `seed/` – Initial application roles and reference data.
- `install.sql` – Master installation script.


## Verification

After installation, run:

```sql
SELECT OBJECT_TYPE, STATUS, COUNT(*) AS TOTAL
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN (
    'TABLE',
    'PACKAGE',
    'PACKAGE BODY',
    'PROCEDURE',
    'TRIGGER'
)
GROUP BY OBJECT_TYPE, STATUS
ORDER BY OBJECT_TYPE, STATUS;
```

All created objects should have status `VALID`.

## Important Notes

- Identity columns generate their own Oracle sequences.
- The retail dataset is loaded through the separate raw import and data-cleaning process.
- Run the installation scripts only in the correct schema and environment.
