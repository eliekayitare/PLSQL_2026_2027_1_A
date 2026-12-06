
# Rwanda Household Poverty and Social Support Monitoring System

## Entity Relationship Diagram

This diagram presents the proposed database structure
consisting of 12 main tables.

```mermaid
erDiagram
    PM_PROVINCES ||--o{ PM_DISTRICTS : contains
    PM_DISTRICTS ||--o{ PM_HOUSEHOLDS : contains

    PM_HOUSEHOLDS ||--o{ PM_PERSONS : has
    PM_HOUSEHOLDS ||--o| PM_POVERTY : has
    PM_HOUSEHOLDS ||--o{ PM_ACCESS_SERVICES : accesses
    PM_HOUSEHOLDS ||--o{ PM_EXPENDITURE : records
    PM_HOUSEHOLDS ||--o{ PM_FOOD_RECORDS : consumes
    PM_HOUSEHOLDS ||--o{ PM_FINANCIAL_RECORDS : has
    PM_HOUSEHOLDS ||--o{ PM_DURABLES : owns
    PM_HOUSEHOLDS ||--o{ PM_SOCIAL_SUPPORT : receives
    PM_HOUSEHOLDS ||--o{ PM_INCOME : earns
    
    PM_PERSONS ||--o{ PM_FOOD_RECORDS : consumes
    PM_PERSONS ||--o{ PM_FINANCIAL_RECORDS : associated_with
    PM_PERSONS ||--o{ PM_SOCIAL_SUPPORT : participates

    PM_PROVINCES {
        NUMBER PROVINCE_ID PK
    }

    PM_DISTRICTS {
        NUMBER DISTRICT_ID PK
        NUMBER PROVINCE_ID FK
    }

    PM_HOUSEHOLDS {
        VARCHAR HHID PK
        NUMBER DISTRICT_ID FK
    }

    PM_PERSONS {
        NUMBER PERSON_ID PK
        VARCHAR HHID FK
    }

    PM_POVERTY {
        VARCHAR HHID PK,FK
    }

    PM_ACCESS_SERVICES {
        NUMBER ACCESS_ID PK
        VARCHAR HHID FK
    }

    PM_EXPENDITURE {
        NUMBER EXPENDITURE_ID PK
        VARCHAR HHID FK
    }

    PM_FOOD_RECORDS {
        NUMBER FOOD_RECORD_ID PK
        VARCHAR HHID FK
    }

    PM_FINANCIAL_RECORDS {
        NUMBER FINANCIAL_RECORD_ID PK
        VARCHAR HHID FK
        NUMBER PERSON_ID FK
    }

    PM_DURABLES {
        NUMBER DURABLE_ID PK
        VARCHAR HHID FK
    }

    PM_SOCIAL_SUPPORT {
        NUMBER SUPPORT_ID PK
        VARCHAR HHID FK
        NUMBER PERSON_ID FK
    }

    PM_INCOME {
        NUMBER INCOME_ID PK
        VARCHAR HHID FK
    }
```
