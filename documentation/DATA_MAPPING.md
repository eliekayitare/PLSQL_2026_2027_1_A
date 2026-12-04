# Task 3 – EICV7 Data Mapping

## 1. Project Objectives and Data Sources

The Rwanda Household Poverty and Social Support Monitoring System uses the EICV7 Integrated Household Living Conditions Survey 2023–2024.

The following mapping connects the project objectives to the relevant EICV7 source files.

| Project Objective                 | Source File                                          | Information Required             |
|-----------------------------------|------------------------------------------------------|----------------------------------|
| Identify poor households          | CS_EICV7_poverty_file.dta                            | Poverty category and consumption indicators |
| Compare districts                 | CS_EICV7_poverty_file.dta                            | District and poverty information |
| Understand household conditions   | CS_S01_S5_S7_Household.dta                           | Housing, water, electricity, sanitation and livestock |
| Study household size              | CS_S0_S1_S2_S3_S4_S6A_S6B_S6C_Person.dta             | Household members and household size |
| Understand employment             | Person file                                          | Employment and economic activity |
| Analyse education                 | Person file                                          | School attendance, education level and training |
| Monitor social assistance         | CS_S9D1_Direct_Support.dta and CS_S9D2–CS_S9D5 files | VUP and other social-support programmes |
| Study consumption and expenditure | Poverty file and CS_S8A1, CS_S8A2, CS_S8A3 and CS_S8B files | Aggregate consumption and detailed expenditure |

Additional sources include:

- CS_S5F_access_to_services.dta – access to basic services.
- CS_S10A1_A2_credits.dta – household loans and credit.
- CS_S10C_Savings.dta – household savings.

## 2. Common Identifiers

The main household identifier is `hhid`.

The person dataset contains `pid`, which identifies a person within a household.

Data quality checks established:

- Household records: 15,054.
- Unique household IDs: 15,054.
- Missing household IDs: 0.
- Duplicate household IDs in the household file: 0.
- Person records: 62,110.
- Unique household-person combinations (`hhid`, `pid`): 62,110.
- Duplicate household-person combinations: 0.
- Person household IDs not found in the household file: 0.

Therefore:

- `hhid` is the candidate primary key for the household table.
- (`hhid`, `pid`) is the candidate composite primary key for the person table.
- `hhid` connects person records to their household.

## 3. Data Mapping Verification Results

The following selected files were checked using Python and Pyreadstat.

| Source File                             | Rows      | Unique Household IDs | Missing Household IDs |
|-----------------------------------------|-----------|----------------------|-----------------------|
| CS_EICV7_poverty_file.dta               | 15,054    | 15,054               | 0 |
| CS_S01_S5_S7_Household.dta              | 15,054    | 15,054               | 0 |
| Person file                             | 62,110    | 15,054               | 0 |
| CS_S5F_access_to_services.dta           | 225,810   | 15,054               | 0 |
| CS_S8A1_Expenditure.dta                 | 1,159,158 | 15,054               | 0 |
| CS_S8A2_Expenditure.dta                 | 978,382   | 15,054               | 0 |
| CS_S8A3_Expenditure.dta                 | 346,220   | 15,054               | 0 |
| CS_S8B_Food_Expenditure_Consumption.dta | 2,227,992 | 15,054               | 0 |
| CS_S9D1_Direct_Support.dta              | 15,056    | 15,054               | 0 |
| CS_S9D2_Classic_Public_Work.dta         | 15,054    | 15,054               | 0 |
| CS_S9D3_Expanded_Public_Work.dta        | 15,055    | 15,054               | 0 |
| CS_S9D4_NSDS.dta                        | 15,057    | 15,054               | 0 |
| CS_S9D5_Financial_Services.dta          | 15,054    | 15,054               | 0 |
| CS_S10A1_A2_credits.dta                 | 20,509    | 15,054               | 0 |
| CS_S10C_Savings.dta                     | 43,810    | 15,054               | 0 |

## 4. Poverty Categories

The poverty dataset contains 15,054 records and three welfare categories.

| Code | Category        | Number of Households |
|------|-----------------|----------------------|
| 1    | Severaly Poor   | 628    |
| 2    | Moderately poor | 2,953  |
| 3    | Non Poor        | 11,473 |

The original dataset's category labels are retained.

## 5. Initial Database Design Decisions

Based on the checks:

1. Use `hhid` as the candidate primary key for HOUSEHOLDS.
2. Use (`hhid`, `pid`) as the candidate composite primary key for PERSONS.
3. Use `hhid` to connect household-related source records.
4. Keep detailed expenditure, services, savings, credit and social-support records separate from the main household record.
5. Investigate repeated household records in the social-support datasets before loading them.

## 6. Outstanding Checks

The following checks are still required:

- Verify duplicate household IDs in the social-support files.
- Identify appropriate keys for multi-record datasets.
- Verify the relationship between each source file and the household table.
- Inspect missing values and invalid values in important variables.
- Finalise the database tables and relationships.

## 7. Conclusion

The EICV7 data mapping identifies the source files required for the project's main objectives. The household identifier `hhid` provides a common connection across the selected datasets. The initial checks support the proposed household and person key structures, while additional validation is required before finalising the database design.
## 8. Social-Support Duplicate Investigation

The social-support datasets were investigated because their row counts were slightly higher than the number of unique household IDs.

The investigation found:

| Dataset              | Total Rows | Unique Households | Repeated Household Rows |
|----------------------|------------|-------------------|-------------------------|
| Direct Support       | 15,056     | 15,054            | 2                       |
| Expanded Public Work | 15,055     | 15,054            | 1                       |
| NSDS                 | 15,057     | 15,054            | 3                       |

The repeated household IDs were:

- Direct Support: 301479 and 310288.
- Expanded Public Work: 306501.
- NSDS: 303266, 304392 and 311272.

The repeated records have different `pid` values. This suggests that multiple household members may be represented in the same programme dataset.

The records will be preserved. Further validation of the combined `hhid` and `pid` key is required before finalising the table structure.
## 9. Social-Support Key Validation

The three social-support datasets were checked to determine whether the combination of `hhid` and `pid` could uniquely identify records.

| Dataset              | Total Rows | Missing PID | Duplicate (HHID, PID) |
|----------------------|------------|-------------|-----------------------|
| Direct Support       | 15,056     | 14,617      | 0                     |
| Expanded Public Work | 15,055     | 14,720      | 0                     |
| NSDS                 | 15,057     | 14,496      | 0                     |

Results:

- All three datasets have zero missing household IDs.
- No duplicate combinations of `hhid` and `pid` were found.
- Many records have missing `pid` values.

Design decision:

The combination of `hhid` and `pid` will not be used as a mandatory primary key for these social-support records because `pid` is frequently missing.

The proposed design is to assign a generated record identifier to each social-support record, retain `hhid` as a foreign key, and allow `pid` to be nullable where the source data does not identify a person.

All source records will be preserved.