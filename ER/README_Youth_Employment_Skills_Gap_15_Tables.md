# Youth Employment and Skills Gap Intelligence System

## Project overview
This Oracle database system organizes occupational information and compares a user's self-reported skills with skill requirements associated with occupations. The occupational reference data is sourced from the U.S. O*NET database. O*NET describes U.S. occupations; it is **not** a measurement of Rwanda's youth skills, employment, or unemployment.

## Database structure: 15 tables

The database contains **13 core tables** and **2 supporting staging tables** used for importing O*NET CSV data.

### Core tables (13)
1. `APP_USERS` — system user accounts.
2. `APP_ROLES` — application role definitions.
3. `USER_ROLES` — user-to-role assignments.
4. `OCCUPATIONS` — O*NET occupation codes, titles, and descriptions.
5. `SKILLS` — skill identifiers, names, and descriptions.
6. `OCCUPATION_SKILLS` — occupation/skill associations with importance and level ratings.
7. `USER_SKILLS` — user self-assessed proficiency.
8. `USER_INTERESTS` — occupations selected by users.
9. `DATA_SOURCES` — external data-source metadata.
10. `IMPORT_BATCHES` — import-run tracking.
11. `STAGING_SKILLS` — raw records staged before validation and loading.
12. `REJECTED_RECORDS` — rejected staging rows and reasons.
13. `AUDIT_LOGS` — database action history.

### Supporting staging tables (2)
14. `ONET_SKILLS_STAGE` — rows imported from `essential_skills.csv` before transformation into `SKILLS` and `OCCUPATION_SKILLS`.
15. `ONET_REFERENCE_STAGE` — element identifiers, names, and descriptions imported from `content_model_reference.csv`.

The two additional staging tables support the ETL/import process. They do not replace any of the 13 core entities.

## Updated ER diagram
The updated ERD includes all 15 tables. The two supporting staging tables are highlighted in gold.

![Updated 15-table ERD](Youth_Employment_Skills_Gap_ERD_15_Tables.png)

## Main relationships
- `APP_USERS` 1:M `USER_ROLES`; `APP_ROLES` 1:M `USER_ROLES`.
- `APP_USERS` 1:M `USER_SKILLS`; `SKILLS` 1:M `USER_SKILLS`.
- `APP_USERS` 1:M `USER_INTERESTS`; `OCCUPATIONS` 1:M `USER_INTERESTS`.
- `OCCUPATIONS` 1:M `OCCUPATION_SKILLS`; `SKILLS` 1:M `OCCUPATION_SKILLS`.
- `DATA_SOURCES` 1:M `IMPORT_BATCHES`; `IMPORT_BATCHES` 1:M `STAGING_SKILLS`.
- `IMPORT_BATCHES` 1:M `REJECTED_RECORDS`; `STAGING_SKILLS` 1:M `REJECTED_RECORDS` (nullable staging reference).
- `APP_USERS` 1:M `AUDIT_LOGS` (nullable user reference for system-level actions).

## Skills-gap calculation
`gap = max(required_level - user_proficiency, 0)`

O*NET importance and level ratings are separate measures. User proficiency is self-reported unless a separate assessment process is implemented.

## Source data files
- `occupation_data.csv` — occupation code, title, and description.
- `essential_skills.csv` — occupation/skill ratings, including importance and level measures.
- `content_model_reference.csv` — element identifiers, names, and descriptions.

## Implemented database features
- Oracle tables, primary keys, foreign keys, and constraints.
- O*NET CSV imports and staging tables.
- PL/SQL procedure, function, and package for skill-gap calculations.
- Proficiency validation with a custom application error.
- Triggers for validation and audit logging.
- Database roles and object permissions.
- Analytical queries and skills-gap report.
- Rule-based skill-improvement recommendations.
- Database-backed question answering over an approved O*NET knowledge view.

**Prediction note:** The current recommendation feature is rule-based using skill-gap thresholds, not a machine-learning model. The question-answering feature is a database-backed keyword procedure, not a generative AI model.

## Data limitation
O*NET is a U.S. occupational reference dataset. The project uses it to demonstrate occupational skill requirements; it does not claim to measure actual youth skills or employment outcomes in Rwanda.
