# Data Dictionary

Generated from `database/tables/01_create_tables.sql`: **27 tables**, **46 foreign keys**.


## ROLES

| Column | Type | Default | Constraints |
|---|---|---|---|
| **role_id** | NUMBER |  | PK |
| role_code | VARCHAR2(30) |  | NOT NULL; UNIQUE |
| role_name | VARCHAR2(80) |  | NOT NULL |
| description | VARCHAR2(300) |  |  |

## PERMISSIONS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **permission_id** | NUMBER |  | PK |
| permission_code | VARCHAR2(40) |  | NOT NULL; UNIQUE |
| description | VARCHAR2(300) |  |  |

## ROLE_PERMISSIONS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **role_id** | NUMBER |  | NOT NULL; FK -> roles.role_id |
| **permission_id** | NUMBER |  | NOT NULL; FK -> permissions.permission_id |

Table constraints: CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, permission_id)

## COUNTRIES

| Column | Type | Default | Constraints |
|---|---|---|---|
| **country_id** | NUMBER |  | PK |
| iso3_code | VARCHAR2(3) |  | NOT NULL; UNIQUE |
| country_name | VARCHAR2(120) |  | NOT NULL |
| is_great_lakes | CHAR(1) | 'N' | NOT NULL; CHECK is_great_lakes IN ('Y','N') |

Table constraints: CONSTRAINT ck_country_iso3 CHECK (REGEXP_LIKE(iso3_code,'^[A-Z]{3}$'))

## REGIONS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **region_id** | NUMBER |  | PK |
| country_id | NUMBER |  | NOT NULL; FK -> countries.country_id |
| region_name | VARCHAR2(120) |  | NOT NULL |

Table constraints: CONSTRAINT uq_regions_name UNIQUE (country_id, region_name)

## ORGANISATIONS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **org_id** | NUMBER |  | PK |
| org_name | VARCHAR2(160) |  | NOT NULL; UNIQUE |
| org_type | VARCHAR2(30) |  | NOT NULL; CHECK org_type IN ('UN_AGENCY','INGO','NGO','GOVERNMENT','COMMUNITY') |
| country_id | NUMBER |  | NOT NULL; FK -> countries.country_id |
| status | VARCHAR2(10) | 'ACTIVE' | NOT NULL; CHECK status IN ('ACTIVE','INACTIVE') |
| registered_on | DATE | SYSDATE | NOT NULL |

## USERS_ACCOUNT

| Column | Type | Default | Constraints |
|---|---|---|---|
| **user_id** | NUMBER |  | PK |
| username | VARCHAR2(40) |  | NOT NULL; UNIQUE |
| full_name | VARCHAR2(120) |  | NOT NULL |
| password_salt | VARCHAR2(32) |  | NOT NULL |
| password_hash | VARCHAR2(64) |  | NOT NULL |
| role_id | NUMBER |  | NOT NULL; FK -> roles.role_id |
| org_id | NUMBER |  | FK -> organisations.org_id |
| country_id | NUMBER |  | FK -> countries.country_id |
| status | VARCHAR2(10) | 'ACTIVE' | NOT NULL; CHECK status IN ('ACTIVE','INACTIVE','LOCKED') |
| failed_attempts | NUMBER(2) | 0 | NOT NULL |
| last_login | DATE |  |  |
| created_on | DATE | SYSDATE | NOT NULL |

## USER_SESSIONS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **session_token** | VARCHAR2(64) |  | PK; NOT NULL |
| user_id | NUMBER |  | NOT NULL; FK -> users_account.user_id |
| created_on | DATE | SYSDATE | NOT NULL |
| expires_on | DATE |  | NOT NULL |

## SYSTEM_SETTINGS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **setting_key** | VARCHAR2(40) |  | PK; NOT NULL |
| setting_value | VARCHAR2(200) |  | NOT NULL |
| description | VARCHAR2(300) |  |  |

## MEASUREMENT_UNITS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **unit_id** | NUMBER |  | PK |
| unit_code | VARCHAR2(20) |  | NOT NULL; UNIQUE |
| unit_name | VARCHAR2(60) |  | NOT NULL |

## ASSISTANCE_CATEGORIES

| Column | Type | Default | Constraints |
|---|---|---|---|
| **category_id** | NUMBER |  | PK |
| category_code | VARCHAR2(20) |  | NOT NULL; UNIQUE |
| category_name | VARCHAR2(80) |  | NOT NULL |
| pillar | VARCHAR2(10) |  | NOT NULL; CHECK pillar IN ('HEALTH','SOCIAL') |

## SERVICE_LOCATIONS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **location_id** | NUMBER |  | PK |
| location_name | VARCHAR2(160) |  | NOT NULL |
| region_id | NUMBER |  | NOT NULL; FK -> regions.region_id |
| location_type | VARCHAR2(20) |  | NOT NULL; CHECK location_type IN ('CAMP','SETTLEMENT','URBAN','TRANSIT','CLINIC_SITE') |
| is_active | CHAR(1) | 'Y' | NOT NULL; CHECK is_active IN ('Y','N') |

Table constraints: CONSTRAINT uq_loc_name UNIQUE (region_id, location_name)

## PROGRAMMES

| Column | Type | Default | Constraints |
|---|---|---|---|
| **programme_id** | NUMBER |  | PK |
| org_id | NUMBER |  | NOT NULL; FK -> organisations.org_id |
| programme_name | VARCHAR2(160) |  | NOT NULL |
| status | VARCHAR2(10) | 'DRAFT' | NOT NULL; CHECK status IN ('DRAFT','APPROVED','CLOSED') |
| start_date | DATE |  | NOT NULL |
| end_date | DATE |  |  |

Table constraints: CONSTRAINT ck_prog_dates CHECK (end_date IS NULL OR end_date >= start_date) ; CONSTRAINT uq_prog_name UNIQUE (org_id, programme_name)

## HOUSEHOLDS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **household_id** | NUMBER |  | PK |
| household_code | VARCHAR2(20) |  | NOT NULL; UNIQUE |
| location_id | NUMBER |  | NOT NULL; FK -> service_locations.location_id |
| household_size | NUMBER(3) |  | NOT NULL; CHECK household_size BETWEEN 1 AND 40 |
| is_synthetic | CHAR(1) | 'Y' | NOT NULL; CHECK is_synthetic IN ('Y','N') |

## BENEFICIARIES

| Column | Type | Default | Constraints |
|---|---|---|---|
| **beneficiary_id** | NUMBER |  | PK |
| beneficiary_code | VARCHAR2(20) |  | NOT NULL; UNIQUE |
| household_id | NUMBER |  | NOT NULL; FK -> households.household_id |
| sex | CHAR(1) |  | CHECK sex IN ('F','M','U') |
| birth_year | NUMBER(4) |  | CHECK birth_year BETWEEN 1900 AND 2100 |
| vulnerability | VARCHAR2(10) | 'MEDIUM' | NOT NULL; CHECK vulnerability IN ('LOW','MEDIUM','HIGH','CRITICAL') |
| status | VARCHAR2(10) | 'ACTIVE' | NOT NULL; CHECK status IN ('ACTIVE','MOVED','CLOSED') |
| registered_on | DATE | SYSDATE | NOT NULL |
| is_synthetic | CHAR(1) | 'Y' | NOT NULL; CHECK is_synthetic IN ('Y','N') |

## MEDICAL_FACILITIES

| Column | Type | Default | Constraints |
|---|---|---|---|
| **facility_id** | NUMBER |  | PK |
| facility_name | VARCHAR2(160) |  | NOT NULL |
| location_id | NUMBER |  | NOT NULL; FK -> service_locations.location_id |
| org_id | NUMBER |  | FK -> organisations.org_id |
| facility_type | VARCHAR2(20) |  | NOT NULL; CHECK facility_type IN ('CLINIC','HOSPITAL','HEALTH_POST','MOBILE_UNIT') |
| bed_capacity | NUMBER(5) | 0 | NOT NULL; CHECK bed_capacity >= 0 |

Table constraints: CONSTRAINT uq_fac_name UNIQUE (location_id, facility_name)

## HEALTH_NEEDS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **need_id** | NUMBER |  | PK |
| beneficiary_id | NUMBER |  | NOT NULL; FK -> beneficiaries.beneficiary_id |
| category_id | NUMBER |  | NOT NULL; FK -> assistance_categories.category_id |
| location_id | NUMBER |  | NOT NULL; FK -> service_locations.location_id |
| severity | VARCHAR2(10) |  | NOT NULL; CHECK severity IN ('LOW','MEDIUM','HIGH','CRITICAL') |
| status | VARCHAR2(12) | 'OPEN' | NOT NULL; CHECK status IN ('OPEN','REFERRED','RESOLVED') |
| clinical_note | VARCHAR2(500) |  |  |
| recorded_by | NUMBER |  | NOT NULL; FK -> users_account.user_id |
| recorded_on | DATE | SYSDATE | NOT NULL |
| is_synthetic | CHAR(1) | 'Y' | NOT NULL; CHECK is_synthetic IN ('Y','N') |

## MEDICAL_REFERRALS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **referral_id** | NUMBER |  | PK |
| need_id | NUMBER |  | NOT NULL; FK -> health_needs.need_id |
| from_facility | NUMBER |  | FK -> medical_facilities.facility_id |
| to_facility | NUMBER |  | NOT NULL; FK -> medical_facilities.facility_id |
| referral_date | DATE | SYSDATE | NOT NULL |
| status | VARCHAR2(10) | 'OPEN' | NOT NULL; CHECK status IN ('OPEN','CLOSED') |
| outcome | VARCHAR2(20) |  | CHECK outcome IN ('TREATED','ADMITTED','TRANSFERRED','DECLINED','DECEASED','LOST_FOLLO |
| closing_date | DATE |  |  |
| created_by | NUMBER |  | NOT NULL; FK -> users_account.user_id |

Table constraints: CONSTRAINT ck_ref_closure CHECK (status = 'OPEN' OR (outcome IS NOT NULL AND closing_date IS NOT NULL AND closing_date >= referral_date))

## ASSISTANCE_REQUESTS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **request_id** | NUMBER |  | PK |
| beneficiary_id | NUMBER |  | NOT NULL; FK -> beneficiaries.beneficiary_id |
| category_id | NUMBER |  | NOT NULL; FK -> assistance_categories.category_id |
| programme_id | NUMBER |  | NOT NULL; FK -> programmes.programme_id |
| location_id | NUMBER |  | NOT NULL; FK -> service_locations.location_id |
| request_date | DATE | SYSDATE | NOT NULL |
| period_code | VARCHAR2(7) |  | NOT NULL; CHECK REGEXP_LIKE(period_code,'^[0-9]{4}-(0[1-9]/1[0-2])$') |
| urgency | VARCHAR2(10) | 'NORMAL' | NOT NULL; CHECK urgency IN ('LOW','NORMAL','HIGH','URGENT') |
| status | VARCHAR2(12) | 'PENDING' | NOT NULL; CHECK status IN ('PENDING','IN_PROGRESS','ADDRESSED','REJECTED') |
| addressed_date | DATE |  |  |
| created_by | NUMBER |  | NOT NULL; FK -> users_account.user_id |
| is_synthetic | CHAR(1) | 'Y' | NOT NULL; CHECK is_synthetic IN ('Y','N') |

## ASSISTANCE_DISTRIBUTIONS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **distribution_id** | NUMBER |  | PK |
| request_id | NUMBER |  | FK -> assistance_requests.request_id |
| beneficiary_id | NUMBER |  | NOT NULL; FK -> beneficiaries.beneficiary_id |
| category_id | NUMBER |  | NOT NULL; FK -> assistance_categories.category_id |
| programme_id | NUMBER |  | NOT NULL; FK -> programmes.programme_id |
| org_id | NUMBER |  | NOT NULL; FK -> organisations.org_id |
| location_id | NUMBER |  | NOT NULL; FK -> service_locations.location_id |
| period_code | VARCHAR2(7) |  | NOT NULL; CHECK REGEXP_LIKE(period_code,'^[0-9]{4}-(0[1-9]/1[0-2])$') |
| quantity | NUMBER(12,2) |  | NOT NULL; CHECK quantity > 0 |
| unit_id | NUMBER |  | NOT NULL; FK -> measurement_units.unit_id |
| distribution_date | DATE | SYSDATE | NOT NULL |
| is_exception | CHAR(1) | 'N' | NOT NULL; CHECK is_exception IN ('Y','N') |
| exception_reason | VARCHAR2(300) |  |  |
| recorded_by | NUMBER |  | NOT NULL; FK -> users_account.user_id |
| is_synthetic | CHAR(1) | 'Y' | NOT NULL; CHECK is_synthetic IN ('Y','N') |

Table constraints: CONSTRAINT ck_dist_exc_reason CHECK (is_exception = 'N' OR (exception_reason IS NOT NULL AND LENGTH(TRIM(exception_reason)) >= 10))

## HUMANITARIAN_ACTIVITIES

| Column | Type | Default | Constraints |
|---|---|---|---|
| **activity_id** | NUMBER |  | PK |
| org_id | NUMBER |  | NOT NULL; FK -> organisations.org_id |
| programme_id | NUMBER |  | NOT NULL; FK -> programmes.programme_id |
| location_id | NUMBER |  | NOT NULL; FK -> service_locations.location_id |
| category_id | NUMBER |  | NOT NULL; FK -> assistance_categories.category_id |
| activity_date | DATE |  | NOT NULL |
| period_code | VARCHAR2(7) |  | NOT NULL; CHECK REGEXP_LIKE(period_code,'^[0-9]{4}-(0[1-9]/1[0-2])$') |
| participants | NUMBER(8) |  | NOT NULL; CHECK participants > 0 |
| description | VARCHAR2(300) |  |  |
| recorded_by | NUMBER |  | NOT NULL; FK -> users_account.user_id |
| is_synthetic | CHAR(1) | 'Y' | NOT NULL; CHECK is_synthetic IN ('Y','N') |

## AUDIT_LOG

| Column | Type | Default | Constraints |
|---|---|---|---|
| **audit_id** | NUMBER |  | PK |
| table_name | VARCHAR2(40) |  | NOT NULL |
| operation | VARCHAR2(6) |  | NOT NULL; CHECK operation IN ('INSERT','UPDATE','DELETE') |
| record_key | VARCHAR2(60) |  | NOT NULL |
| app_user_id | NUMBER |  |  |
| db_user | VARCHAR2(60) |  | NOT NULL |
| event_date | TIMESTAMP | SYSTIMESTAMP | NOT NULL |
| old_values | VARCHAR2(1000) |  |  |
| new_values | VARCHAR2(1000) |  |  |

## NOTIFICATIONS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **notification_id** | NUMBER |  | PK |
| region_id | NUMBER |  | NOT NULL; FK -> regions.region_id |
| alert_type | VARCHAR2(30) |  | NOT NULL; CHECK alert_type IN ('UNMET_REQUESTS','SYSTEM') |
| message | VARCHAR2(300) |  | NOT NULL |
| threshold_value | NUMBER |  |  |
| actual_value | NUMBER |  |  |
| target_role | VARCHAR2(30) | 'REGIONAL_COORD' | NOT NULL |
| created_on | DATE | SYSDATE | NOT NULL |
| is_read | CHAR(1) | 'N' | NOT NULL; CHECK is_read IN ('Y','N') |

## DATA_BATCHES

| Column | Type | Default | Constraints |
|---|---|---|---|
| **batch_id** | NUMBER |  | PK |
| dataset_name | VARCHAR2(120) |  | NOT NULL |
| source_name | VARCHAR2(120) |  | NOT NULL |
| download_url | VARCHAR2(400) |  | NOT NULL |
| licence | VARCHAR2(200) |  |  |
| retrieval_date | DATE |  | NOT NULL |
| raw_file_name | VARCHAR2(200) |  |  |
| original_rows | NUMBER |  |  |
| accepted_rows | NUMBER |  |  |
| rejected_rows | NUMBER |  |  |
| production_rows | NUMBER |  |  |
| cleaning_notes | VARCHAR2(1000) |  |  |
| started_on | DATE |  |  |
| finished_on | DATE |  |  |

## STG_UNHCR_POPULATION

| Column | Type | Default | Constraints |
|---|---|---|---|
| **stg_id** | NUMBER |  | PK |
| batch_id | NUMBER |  | NOT NULL; FK -> data_batches.batch_id |
| source_row_no | NUMBER |  |  |
| year_raw | VARCHAR2(40) |  |  |
| coa_name_raw | VARCHAR2(200) |  |  |
| coa_iso_raw | VARCHAR2(40) |  |  |
| coo_name_raw | VARCHAR2(200) |  |  |
| coo_iso_raw | VARCHAR2(40) |  |  |
| refugees_raw | VARCHAR2(40) |  |  |
| asylum_seekers_raw | VARCHAR2(40) |  |  |
| returned_refugees_raw | VARCHAR2(40) |  |  |
| idps_raw | VARCHAR2(40) |  |  |
| returned_idps_raw | VARCHAR2(40) |  |  |
| stateless_raw | VARCHAR2(40) |  |  |
| ooc_raw | VARCHAR2(40) |  |  |
| oip_raw | VARCHAR2(40) |  |  |
| hst_raw | VARCHAR2(40) |  |  |
| load_status | VARCHAR2(10) | 'NEW' | NOT NULL; CHECK load_status IN ('NEW','ACCEPTED','REJECTED') |

## UNHCR_POPULATION

| Column | Type | Default | Constraints |
|---|---|---|---|
| **pop_id** | NUMBER |  | PK |
| batch_id | NUMBER |  | NOT NULL; FK -> data_batches.batch_id |
| data_year | NUMBER(4) |  | NOT NULL; CHECK data_year BETWEEN 1951 AND 2100 |
| coa_country_id | NUMBER |  | NOT NULL; FK -> countries.country_id |
| coo_country_id | NUMBER |  | NOT NULL; FK -> countries.country_id |
| population_type | VARCHAR2(10) |  | NOT NULL; CHECK population_type IN ('REF','ASY','RET_REF','IDP','RET_IDP','STA','OOC','OIP','HST |
| population_value | NUMBER(14) |  | NOT NULL; CHECK population_value >= 0 |

Table constraints: CONSTRAINT uq_pop_key UNIQUE (data_year, coa_country_id, coo_country_id, population_type)

## REJECTED_RECORDS

| Column | Type | Default | Constraints |
|---|---|---|---|
| **reject_id** | NUMBER |  | PK |
| batch_id | NUMBER |  | FK -> data_batches.batch_id |
| source_table | VARCHAR2(40) |  | NOT NULL |
| source_row_id | NUMBER |  |  |
| raw_data | VARCHAR2(1000) |  |  |
| rejection_reason | VARCHAR2(60) |  | NOT NULL |
| rejection_detail | VARCHAR2(300) |  |  |
| rejected_on | DATE | SYSDATE | NOT NULL |