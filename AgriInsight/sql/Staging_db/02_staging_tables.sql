-- =====================================================================
-- 02_staging_tables.sql  –  AHS 2024 staging tables (generated)
-- Run as AHS_STG after 01_control_tables.sql.
-- Every table keeps the history of all loads: rows are identified by
-- LOAD_ID (the load batch) + the survey key, and carry LOADED_AT.
-- Foreign keys include LOAD_ID, so parents and children always come
-- from the same batch. Deleting a batch in ETL_LOAD_BATCH cascades.
-- =====================================================================

PROMPT Creating STG_HOUSEHOLD
CREATE TABLE STG_HOUSEHOLD (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    CLUST              NUMBER(10),
    PROVINCE           NUMBER(10),
    DISTRICT           NUMBER(10),
    S0Q13              NUMBER(10),
    S0Q14              NUMBER(10),
    S0Q15              NUMBER(10),
    S0Q16              NUMBER(10),
    QUINTILE           NUMBER(10),
    POV_JAN            NUMBER(10),
    EPOV_JAN           NUMBER(10),
    TOTAL_AGR_LAND     NUMBER(10,4),
    WEIGHT             NUMBER(14,6),
    CONSTRAINT PK_STG_HH PRIMARY KEY (LOAD_ID, HHID),
    CONSTRAINT FK_STG_HH_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE
);
COMMENT ON TABLE STG_HOUSEHOLD IS 'One row per surveyed household. Geography, poverty indicators and the Season A weight are stored here once instead of in every section file. Source: Sec 0 & 2.';
COMMENT ON COLUMN STG_HOUSEHOLD.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_HOUSEHOLD.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_HOUSEHOLD.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_HOUSEHOLD.HHID IS 'Household Identification | BIGINT | NOT NULL';
COMMENT ON COLUMN STG_HOUSEHOLD.CLUST IS 'Clust | INT | NOT NULL; survey cluster code (581 clusters); clust → province/district kept here only';
COMMENT ON COLUMN STG_HOUSEHOLD.PROVINCE IS 'Province | INT | NOT NULL; CHECK 1–5';
COMMENT ON COLUMN STG_HOUSEHOLD.DISTRICT IS 'District | INT | NOT NULL; 30 district codes; first digit = province';
COMMENT ON COLUMN STG_HOUSEHOLD.S0Q13 IS '0. 13 Relationship of respondent to the Household head | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD.S0Q14 IS '0.14 The main livelihood activity of your household | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD.S0Q15 IS '0.15 What is the agricultural activity of the Household? | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD.S0Q16 IS '0.16 No agricultural activities | INT | NULL; coded (14 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD.QUINTILE IS 'Quintiles of real consumption per ae | INT | NOT NULL; coded (5 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD.POV_JAN IS 'Poverty Rate | INT | NOT NULL; CHECK IN (0,1)';
COMMENT ON COLUMN STG_HOUSEHOLD.EPOV_JAN IS 'Extreme Poverty | INT | NOT NULL; CHECK IN (0,1)';
COMMENT ON COLUMN STG_HOUSEHOLD.TOTAL_AGR_LAND IS 'Total agriculture land/household in ha | DECIMAL(10,4) | NULL; CHECK ≥ 0 (ha)';
COMMENT ON COLUMN STG_HOUSEHOLD.WEIGHT IS 'Final Season A sampling weight | DECIMAL(14,6) | NOT NULL; CHECK > 0';
CREATE OR REPLACE TRIGGER TRG_STG_HH_BI
FOR INSERT ON STG_HOUSEHOLD
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_HH_BI;
/

PROMPT Creating STG_HOUSEHOLD_MEMBER
CREATE TABLE STG_HOUSEHOLD_MEMBER (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    PID                NUMBER(10) NOT NULL,
    S1Q1               NUMBER(10),
    S1Q2               NUMBER(10),
    S1Q3Y              NUMBER(10),
    S1Q3M              NUMBER(10),
    S1Q4               NUMBER(10),
    S1Q5A              NUMBER(10),
    S1Q5B              NUMBER(10),
    S1Q6               NUMBER(10),
    S1Q7A              NUMBER(10),
    S1Q7               NUMBER(10),
    S1Q8               NUMBER(10),
    S1Q9               NUMBER(10),
    S1Q10              NUMBER(10),
    S1Q11              NUMBER(10),
    S1Q12              NUMBER(10),
    S1Q13              NUMBER(10),
    S1Q14              NUMBER(10),
    S2Q2               NUMBER(10),
    S2Q3Y              NUMBER(10),
    S2Q3M              NUMBER(10),
    S2Q4A              NUMBER(10),
    S2Q4B              NUMBER(10),
    S2Q5               NUMBER(10),
    S2Q6               NUMBER(10),
    S2Q7               NUMBER(10),
    S2Q8               NUMBER(10),
    S3Q2               NUMBER(10),
    S3Q3               NUMBER(10),
    S3Q4               NUMBER(10),
    S3Q5               NUMBER(10),
    S3Q5A              NUMBER(10),
    S3Q6               NUMBER(10),
    S3Q7               NUMBER(10),
    S3Q8               NUMBER(10),
    S3Q9               NUMBER(10),
    S3Q10              NUMBER(10),
    S3Q11              NUMBER(10),
    S3Q12              NUMBER(10),
    S4AQ1              NUMBER(10),
    S4AQ1A             NUMBER(10),
    S4AQ2              NUMBER(10),
    S4AQ2A             NUMBER(10),
    S4AQ3              NUMBER(10),
    S4AQ6A             NUMBER(10),
    S4AQ6B             NUMBER(10),
    S4AQ6C             NUMBER(10),
    S4AQ6D             NUMBER(10),
    S4AQ7              NUMBER(10),
    S4AQ8              NUMBER(10),
    S4AQ8A             NUMBER(10),
    S4AQ8B             NUMBER(10),
    S4AQ9              NUMBER(10),
    S4AQ10             NUMBER(10),
    S4AQ11             NUMBER(10),
    S4AQ14A            NUMBER(14,2),
    S4AQ14B            NUMBER(14,2),
    S4AQ14C            NUMBER(14,2),
    S4AQ14D            NUMBER(14,2),
    S4AQ14E            NUMBER(14,2),
    S4AQ14F            NUMBER(14,2),
    S4AQ14G            NUMBER(14,2),
    S4AQ14H            NUMBER(14,2),
    S4AQ20             NUMBER(10),
    S4BQ1              NUMBER(10),
    S4BQ2              NUMBER(14,2),
    S4BQ3              NUMBER(10),
    S4BQ4              NUMBER(10),
    S4BQ5              NUMBER(10),
    S4BQ6              NUMBER(10),
    S4BQ7              NUMBER(10),
    S4BQ8              NUMBER(10),
    S4BQ9              NUMBER(10),
    S4BQ10             NUMBER(10),
    S4BQ11             NUMBER(10),
    S4BQ12             NUMBER(10),
    S4BQ13A            NUMBER(10),
    S4BQ13B            NUMBER(10),
    S4BQ13C            NUMBER(10),
    S4BQ14A            NUMBER(10),
    S4BQ14B            NUMBER(10),
    S4BQ14C            NUMBER(10),
    S4BQ14D            NUMBER(10),
    S4BQ14E            NUMBER(10),
    S4BQ14F            NUMBER(10),
    S4BQ14G            NUMBER(10),
    S4BQ14H            NUMBER(10),
    S4BQ14I            NUMBER(10),
    S4BQ15             NUMBER(10),
    S4BQ16             NUMBER(10),
    S4BQ17             NUMBER(10),
    S4BQ18             NUMBER(10),
    S4BQ19             NUMBER(10),
    S4BQ20             NUMBER(10),
    S4BQ21             NUMBER(10),
    S4BQ22             NUMBER(10),
    S4BQ23             VARCHAR2(30 CHAR),
    S4BQ23A            NUMBER(10),
    S4BQ23B            NUMBER(10),
    S4BQ23C            NUMBER(10),
    S4BQ23D            NUMBER(10),
    S4BQ23E            NUMBER(10),
    S4BQ23F            NUMBER(10),
    S4BQ23G            NUMBER(10),
    S4BQ23H            NUMBER(10),
    S4BQ25             NUMBER(10),
    S4BQ26             NUMBER(10),
    S6AQ2              NUMBER(10),
    S6AQ3              NUMBER(10),
    S6AQ4              NUMBER(10),
    S6AQ5              NUMBER(10),
    S6AQ6              NUMBER(10),
    S6AQ7              NUMBER(10),
    S6AQ8              NUMBER(10),
    S6AQ9              NUMBER(10),
    S6AQ10             NUMBER(10),
    S6AQ11             NUMBER(10),
    S6AQ12             NUMBER(10),
    S6BQ1              NUMBER(5,1),
    S6BQ2              NUMBER(5,1),
    S6BQ3A             VARCHAR2(200 CHAR),
    S6BQ5              NUMBER(10),
    S6BQ6              NUMBER(10),
    S6BQ7              NUMBER(10),
    S6BQ8              NUMBER(10),
    S6BQ9A             NUMBER(14,2),
    S6BQ9B             NUMBER(10),
    S6CQ2              NUMBER(5,1),
    S6CQ3              NUMBER(10),
    S6CQ4              NUMBER(5,1),
    S6CQ5              NUMBER(10),
    S6CQ6              NUMBER(5,1),
    S6CQ7              NUMBER(10),
    S6CQ8              NUMBER(5,1),
    S6CQ9              NUMBER(10),
    S6CQ10             NUMBER(5,1),
    S6CQ11             NUMBER(10),
    S6CQ12             NUMBER(5,1),
    CONSTRAINT PK_STG_MEM PRIMARY KEY (LOAD_ID, HHID, PID),
    CONSTRAINT FK_STG_MEM_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_MEM_HH FOREIGN KEY (LOAD_ID, HHID)
        REFERENCES STG_HOUSEHOLD (LOAD_ID, HHID) ON DELETE CASCADE
);
COMMENT ON TABLE STG_HOUSEHOLD_MEMBER IS 'One row per household member: demographics, migration, health and disability, education, ICT/literacy, and labour and time use. Source: Sec 1.';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.HHID IS 'Household Identification | BIGINT | NOT NULL; → HOUSEHOLD';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.PID IS 'Person ID Number(EICV7) | INT | NOT NULL; CHECK ≥ 1; UNIQUE within household';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q1 IS 'Sex | INT | NOT NULL; CHECK IN (1,2): 1 = Male, 2 = Female';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q2 IS 'Relation with the head of household | INT | NOT NULL; coded (13 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q3Y IS 'Age (Years) | INT | NOT NULL; CHECK 0–120';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q3M IS 'Age (Months) | INT | NULL; CHECK 0–11';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q4 IS 'Marital status | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q5A IS 'country of birth | INT | NOT NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q5B IS 'District of birth | INT | NULL; coded (30 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q6 IS 'Nationality | INT | NOT NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q7A IS 'Absent during past 12 months | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q7 IS 'how many months has been away from this household during past 12 months | INT | NULL; CHECK 1–12';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q8 IS 'primary  reason of absence from household in the last 12 months | INT | NULL; coded (11 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q9 IS 'Resident of another household in the last 12 months | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q10 IS 'Will be resident in the household during the period of enumeration | INT | NOT NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q11 IS 'primary n reason for absence during enumeration | INT | NULL; coded (8 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q12 IS 'Father still alive | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q13 IS 'Mother still alive | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S1Q14 IS 'Household membership | INT | NOT NULL; coded (1 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q2 IS 'Always lived in the district | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q3Y IS 'Duration since last move (years) | INT | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q3M IS 'Duration since last move (months) | INT | NULL; CHECK 0–11';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q4A IS 'country  lived prior to current place | INT | NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q4B IS 'District lived prior to current place | INT | NULL; coded (30 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q5 IS 'Kind of place lived prior to current place | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q6 IS 'Duration lived in the previuos location years | INT | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q7 IS 'Primary reason for moving | INT | NULL; coded (17 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S2Q8 IS 'Move alone or with other members of your household | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q2 IS 'In the last 12 Months was covered by any health insurance? | INT | NOT NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q3 IS 'Main health insurance carry | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q4 IS 'Suffer from an illness or injury over the last 4weeks | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q5 IS 'Medical consultation in the over last 4 weeks | INT | NOT NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q5A IS 'why not consult any Medical profession | INT | NULL; coded (9 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q6 IS 'Main reason for medical consultation | INT | NULL; coded (8 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q7 IS 'Difficulty in seeing | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q8 IS 'Difficulty hearing | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q9 IS 'Difficulty in moving | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q10 IS 'Difficulty in remembering or concentrating | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q11 IS 'Difficulty communicating | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S3Q12 IS 'Difficulty in self-care (such as: washing all over or dressing) | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ1 IS 'Ever been to school or organized learning | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ1A IS 'Main reason of never attended school | INT | NULL; coded (16 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ2 IS 'Highest class succesfully attended in school | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ2A IS 'years of school  complete successfully at that level? | INT | NULL; coded (9 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ3 IS 'Highest diploma/certificate/ degree you have ever obtained | INT | NULL; coded (15 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ6A IS 'Class attended in 2022/2023 | INT | NULL; coded (15 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ6B IS 'Class attended in 2023/2024 | INT | NULL; coded (15 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ6C IS 'Class attended in 2024/2025 | INT | NULL; coded (14 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ6D IS 'Cause of repeat the 2023 class in 2024 | INT | NULL; coded (5 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ7 IS 'Attended school in the last 12 months | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ8 IS 'Highest level of education attended in last 12 months | INT | NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ8A IS 'Highest class attended in last 12 months | INT | NULL; coded (12 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ8B IS 'Boarding School | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ9 IS 'Age when studying in the Reported class | INT | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ10 IS 'Reason for delaying start the school? | INT | NULL; coded (12 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ11 IS 'Type of school | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ14A IS 'Registration and school fees | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ14B IS 'Parent contributions | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ14C IS 'School uniforms | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ14D IS 'Books and school supplies | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ14E IS 'Transport to and from school | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ14F IS 'Room and board (or board only) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ14G IS 'Other schooling expenditures | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ14H IS 'Total education expenses (non-distributed option) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4AQ20 IS 'Reason for leaving school | INT | NULL; coded (19 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ1 IS 'attended any vocational training | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ2 IS 'Expense of this training including fees, expenses and accommodation | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ3 IS 'Have you attended a literacy course? | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ4 IS 'Able to read a simple note | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ5 IS 'Can read proposed a sentence | INT | NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ6 IS 'Able to write a simple note | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ7 IS 'Able to do a written calculation | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ8 IS 'Have a mobile telephone | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ9 IS 'Phone functionalities. Owned by ... | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ10 IS 'type of phone do you own? | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ11 IS 'reasons for not having a smartphone | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ12 IS 'Why does not have a mobile telephone | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ13A IS 'Own a computer | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ13B IS 'Computer literacy | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ13C IS 'How often did use a computer in the last three months? | INT | NULL; coded (5 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14A IS 'Copying or moving a file or a folder | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14B IS 'Using copy and paste tools to duplicate or move information | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14C IS 'Sending e-mails with attached files | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14D IS 'Using basic arithmetic formula in a spreadsheet | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14E IS 'Connecting and installing new devices | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14F IS 'Finding, downloading, installing and configuring software | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14G IS 'Creating electronic presentations with presentation software | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14H IS 'Transferring files between a computer and other devices | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ14I IS 'Writing a computer program using a specialized programming language | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ15 IS 'Used of internet in the last 3 months | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ16 IS 'Reason for not using internet in the last three months? | INT | NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ17 IS 'How often did use the internet in the last three months? | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ18 IS 'Use of the internet in the last three months for finding information about goods | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ19 IS 'Use of internet in the last three months for reading or downloading online news/ | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ20 IS 'Use of the internet in the last three months for obtaining information from webs | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ21 IS 'Use of the internet in the last three months for seeking health information | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ22 IS 'Use of internet on social media in the last 3 months | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23 IS 'able to apply any of the following digital skills | VARCHAR(30) | NULL; packed multi-select letter codes (e.g. ''AEI''); blank = none';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23A IS 'Use only USSD code  to access E-services or information | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23B IS 'Use application based system  to access E-services or information | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23C IS 'Use mobile financial services(MOMO/AIRTEL MONEY/MOCASH/PUSH AND PULL) | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23D IS 'Use any social media (whatsapp or facebook, or instagram or youtube or twitter | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23E IS 'Access information through web browser | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23F IS 'Access IREMBO services | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23G IS 'Use any E-commerce plaforms | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ23H IS 'Access E-learning platforms | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ25 IS 'Use the internet from  in the last 3 months | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S4BQ26 IS 'Type of device used in accessing social media in the last three months | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ2 IS 'Worked on own farm no payment | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ3 IS 'products obtained from this agricultural  activity for | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ4 IS 'Carry out any agricultural activity | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ5 IS 'Worked for salary or wages in non-farm sector | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ6 IS 'Run a non-farm business for cash or profit | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ7 IS 'Worked in a non-fam business | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ8 IS 'work as an unpaid trainee worker or as a volunteer worker in any economic activi | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ9 IS 'any economic activity (job, business or agriculture) from which he/she was tempo | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ10 IS 'Main reason not working over the last 7 days | INT | NULL; coded (10 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ11 IS 'Receiving an income from his/her economic activity during absence? | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6AQ12 IS 'to work for a period less than 3 months? | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ1 IS 'Hours usually work in the all economic activities over a week | DECIMAL(5,1) | NULL; CHECK 0–168';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ2 IS 'Hours  actually work in all economic activities last 7 days | DECIMAL(5,1) | NULL; CHECK 0–168';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ3A IS 'ISCO code description from table | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ5 IS 'What is [NAME]?s institutional sector of the main economic activity? | INT | NULL; coded (9 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ6 IS 'perform this main economic activity overnight from 6pm to 6 am? | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ7 IS 'What is [NAME]?s status in economic activity | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ8 IS 'nature of ???s? economic activity contract? | INT | NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ9A IS 'usually earn in this main job (Amount) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6BQ9B IS 'usually earn in this main job (Unit) | INT | NULL; unit code (7 codes, see codebook)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ2 IS 'Number of hours spend fetching water over the last 7 days | DECIMAL(5,1) | NULL; CHECK 0–168';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ3 IS 'Over the last 7 days,   forage for firewood for the household | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ4 IS 'How many hours    spend foraging for wood over the last 7 days | DECIMAL(5,1) | NULL; CHECK 0–168';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ5 IS 'Over the last 7 days, searching for  fodder or grazing for the household?s anima | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ6 IS 'How many hours spend  caring for or searching for fodder over the last 7 days? | DECIMAL(5,1) | NULL; CHECK 0–168';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ7 IS 'Over the last 7 days, did go to the market for the household for shopping? | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ8 IS 'How many hours did spend going to market for shopping the last 7 days (to and fr | DECIMAL(5,1) | NULL; CHECK 0–168';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ9 IS 'Over the last 7 days, did cook for the household? | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ10 IS 'How many hours did spend cooking over the last 7 days? | DECIMAL(5,1) | NULL; CHECK 0–168';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ11 IS 'Over the last 7 days, did spend any time on other household chores such as laund | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_HOUSEHOLD_MEMBER.S6CQ12 IS 'How many hours did spend on other household chores over the last 7 days? | DECIMAL(5,1) | NULL; CHECK 0–168';
CREATE OR REPLACE TRIGGER TRG_STG_MEM_BI
FOR INSERT ON STG_HOUSEHOLD_MEMBER
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_MEM_BI;
/

PROMPT Creating STG_SUSTAINABLE_AGRICULTURE
CREATE TABLE STG_SUSTAINABLE_AGRICULTURE (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    S8Q1               NUMBER(10),
    S8Q2               NUMBER(10),
    S8Q3               VARCHAR2(30 CHAR),
    S8Q4               NUMBER(10),
    S8Q5               VARCHAR2(30 CHAR),
    S8Q6               VARCHAR2(30 CHAR),
    CONSTRAINT PK_STG_SUS PRIMARY KEY (LOAD_ID, HHID),
    CONSTRAINT FK_STG_SUS_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_SUS_HH FOREIGN KEY (LOAD_ID, HHID)
        REFERENCES STG_HOUSEHOLD (LOAD_ID, HHID) ON DELETE CASCADE
);
COMMENT ON TABLE STG_SUSTAINABLE_AGRICULTURE IS 'One row per household: awareness of fertilizer and pesticide risks and the mitigation measures taken. Source: Sec 8.';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.HHID IS 'Household Identification | BIGINT | NOT NULL; → HOUSEHOLD; one row per household';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.S8Q1 IS '8.1 Are you aware of the environmental risks associated with the excessive use o | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.S8Q2 IS '8.2 Did your household take specific measures to mitigate the environmental risk | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.S8Q3 IS '8.3 Among the following specific measures to mitigate the environmental risks as | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.S8Q4 IS '8.4 Are you aware of the environmental and health risks associated with the use | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.S8Q5 IS '8.5 In this season, which of the following measures did your household adopt to | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
COMMENT ON COLUMN STG_SUSTAINABLE_AGRICULTURE.S8Q6 IS '8.6 To avoid environment-related risk, which of the following measures did your | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
CREATE OR REPLACE TRIGGER TRG_STG_SUS_BI
FOR INSERT ON STG_SUSTAINABLE_AGRICULTURE
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_SUS_BI;
/

PROMPT Creating STG_EXTENSION_PROGRAMME
CREATE TABLE STG_EXTENSION_PROGRAMME (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    S6Q1               NUMBER(10) NOT NULL,
    S6Q2               VARCHAR2(30 CHAR),
    S6Q3               VARCHAR2(30 CHAR),
    S6Q4               VARCHAR2(30 CHAR),
    S6Q4_1             NUMBER(10),
    S6Q4_2             NUMBER(10),
    S6Q4_3             NUMBER(10),
    S6Q5               NUMBER(10),
    S6Q5_A             VARCHAR2(30 CHAR),
    S6Q6               NUMBER(10),
    S6Q6_A             VARCHAR2(30 CHAR),
    S6Q7               NUMBER(10),
    S6Q7_A             VARCHAR2(30 CHAR),
    S6Q8               NUMBER(10),
    S6Q8_A             VARCHAR2(30 CHAR),
    S6Q9               NUMBER(10),
    S6Q9_A             VARCHAR2(30 CHAR),
    S6Q10              NUMBER(10),
    S6Q10_A            VARCHAR2(30 CHAR),
    S6Q11              VARCHAR2(30 CHAR),
    S6Q12              VARCHAR2(30 CHAR),
    S6Q13              NUMBER(10),
    S6Q14              NUMBER(10),
    S6Q15              VARCHAR2(30 CHAR),
    S6Q16              VARCHAR2(30 CHAR),
    CONSTRAINT PK_STG_EXT PRIMARY KEY (LOAD_ID, HHID, S6Q1),
    CONSTRAINT FK_STG_EXT_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_EXT_HH FOREIGN KEY (LOAD_ID, HHID)
        REFERENCES STG_HOUSEHOLD (LOAD_ID, HHID) ON DELETE CASCADE
);
COMMENT ON TABLE STG_EXTENSION_PROGRAMME IS 'One row per household per extension/advisory service, with programme membership, cooperative, kitchen garden and support answers. Source: Sec 6.';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.HHID IS 'Household Identification | BIGINT | NOT NULL; → HOUSEHOLD';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q1 IS 'Extension service code and name | INT | NOT NULL; coded (16 codes, see codebook)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q2 IS 'Household members who ever received extension/advisory services. | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q3 IS 'Household members who received extension/advisory services in this season | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q4 IS 'Source of extension/advisory services? | VARCHAR(30) | NULL; packed multi-select letter codes (e.g. ''AEI''); blank = none';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q4_1 IS 'Source of extension services (1) | INT | NULL; coded (12 codes, see codebook)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q4_2 IS 'Source of extension services (2) | INT | NULL; coded (11 codes, see codebook)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q4_3 IS 'Source of extension services (3) | INT | NULL; coded (10 codes, see codebook)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q5 IS 'Does any household member belong to ?Twigire muhinzi/mworozi? group? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q5_A IS 'Household member belong to ?Twigire muhinzi/mworozi? group? | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q6 IS 'Does any household member belong to ?Farmer field school?? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q6_A IS 'Does any household member belong to ?Farmer field school?? | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q7 IS 'Is there any household member who benefited from contract farming in this s | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q7_A IS 'Is there any household member who benefited from contract farming in this s | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q8 IS 'Is there any household member who took crop insurance in this season? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q8_A IS 'Is there any household member who took crop insurance in this season? | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q9 IS 'Is there any household member who took livestock insurance in this season? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q9_A IS 'Is there any household member who took livestock insurance in this season? | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q10 IS 'Does any member of this household belong to agricultural cooperatives/Asso | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q10_A IS 'Does any member of this household belong to agricultural cooperatives/Asso | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q11 IS 'Type of cooperative | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q12 IS 'What types of services do you get from these cooperative/or associations? | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q13 IS 'Do you have a kitchen garden at your home? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q14 IS 'Have you received any support/ fund for grant for agricultural purpose in | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q15 IS 'What types of support/funds received? | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
COMMENT ON COLUMN STG_EXTENSION_PROGRAMME.S6Q16 IS 'What is the origin of that support? | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
CREATE OR REPLACE TRIGGER TRG_STG_EXT_BI
FOR INSERT ON STG_EXTENSION_PROGRAMME
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_EXT_BI;
/

PROMPT Creating STG_AGRICULTURAL_TOOL
CREATE TABLE STG_AGRICULTURAL_TOOL (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    TOOL_RECORD_ID     NUMBER(10) NOT NULL,
    S7QA               NUMBER(10),
    S7Q1               NUMBER(10),
    S7Q1_O             VARCHAR2(200 CHAR),
    S7Q2               NUMBER(10),
    S7Q3               NUMBER(10),
    S7Q4               NUMBER(14,2),
    S7Q5               NUMBER(10),
    S7Q6               NUMBER(14,2),
    S7Q7               NUMBER(10),
    S7Q7_O             VARCHAR2(200 CHAR),
    S7Q8               NUMBER(10),
    S7Q9               NUMBER(10),
    S7Q10              NUMBER(14,2),
    S7Q11              NUMBER(10),
    S7Q12              NUMBER(14,2),
    CONSTRAINT PK_STG_TOOL PRIMARY KEY (LOAD_ID, HHID, TOOL_RECORD_ID),
    CONSTRAINT FK_STG_TOOL_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_TOOL_HH FOREIGN KEY (LOAD_ID, HHID)
        REFERENCES STG_HOUSEHOLD (LOAD_ID, HHID) ON DELETE CASCADE
);
COMMENT ON TABLE STG_AGRICULTURAL_TOOL IS 'One row per tool or piece of equipment the household bought or rented in the season. Source: Sec 7.';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.HHID IS 'Household Identification | BIGINT | NOT NULL; → HOUSEHOLD';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.TOOL_RECORD_ID IS 'Tool row number within the household (surrogate; s7q1 is blank on 12 % of rows) | INT | NOT NULL; CHECK ≥ 1';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7QA IS 'did your household purchased and used any tool during this season? | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q1 IS 'tool_name | INT | NULL; coded (24 codes, see codebook)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q1_O IS 'other tool | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q2 IS '7.2 Has any member of your household purchased and used this tool during this se | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q3 IS '7.3 Number of tools purchased and used during this season? | INT | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q4 IS '7.4 What was the average unit price for the purchased tools? (RwF) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q5 IS '7.5 What is the number of the tool that any member of your household has rented | INT | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q6 IS '7.6 Amount paid for rented small tools | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q7 IS 'tool_name | INT | NULL; coded (11 codes, see codebook)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q7_O IS 'other tool | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q8 IS '7.8 Has any member of your household purchased this equipment during this season | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q9 IS '7.9 What was the number of this equipment purchased by your household in this se | INT | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q10 IS '7.10 What was the unit price for the purchased equipment? (RwF) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q11 IS '7.11 Number of the equipment that any member of your household has rented in thi | INT | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_AGRICULTURAL_TOOL.S7Q12 IS '7.12 Amount paid for rented durable tools | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
CREATE OR REPLACE TRIGGER TRG_STG_TOOL_BI
FOR INSERT ON STG_AGRICULTURAL_TOOL
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_TOOL_BI;
/

PROMPT Creating STG_PLOT
CREATE TABLE STG_PLOT (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    SEASON             NUMBER(10) NOT NULL,
    S2Q1               NUMBER(10) NOT NULL,
    S2Q2               NUMBER(12,2),
    S2Q2A              NUMBER(10),
    S2Q3               VARCHAR2(30 CHAR),
    S2Q4               NUMBER(10),
    S2Q5               NUMBER(14,2),
    S2Q6               NUMBER(14,2),
    S2Q7               NUMBER(10),
    S2Q8               VARCHAR2(30 CHAR),
    S2Q9               VARCHAR2(30 CHAR),
    S3_Q3              NUMBER(10),
    PLOT_WEIGHT        NUMBER(14,6),
    CONSTRAINT PK_STG_PLOT PRIMARY KEY (LOAD_ID, HHID, SEASON, S2Q1),
    CONSTRAINT FK_STG_PLOT_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_PLOT_HH FOREIGN KEY (LOAD_ID, HHID)
        REFERENCES STG_HOUSEHOLD (LOAD_ID, HHID) ON DELETE CASCADE
);
COMMENT ON TABLE STG_PLOT IS 'One row per plot per season. Identified by household, season and plot number. Source: Sec 2.';
COMMENT ON COLUMN STG_PLOT.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_PLOT.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_PLOT.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_PLOT.HHID IS 'Household identification | BIGINT | NOT NULL; → HOUSEHOLD';
COMMENT ON COLUMN STG_PLOT.SEASON IS 'Agricultural season (1 = A, 2 = B, 3 = C) | INT | NOT NULL; CHECK IN (1,2,3)';
COMMENT ON COLUMN STG_PLOT.S2Q1 IS 'Plot number | INT | NOT NULL; CHECK ≥ 1';
COMMENT ON COLUMN STG_PLOT.S2Q2 IS 'Area in sqm | DECIMAL(12,2) | NOT NULL; CHECK > 0 (m²)';
COMMENT ON COLUMN STG_PLOT.S2Q2A IS 'Plot land use | INT | NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT.S2Q3 IS '2.3 Owners/users of this plot | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_PLOT.S2Q4 IS '2.4 How did the owners/users get access to this plot? | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT.S2Q5 IS '2.5 How much did you pay in cash for renting this plot this season? | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT.S2Q6 IS '2.6 What is the value of the products you shared as a payment of the rent of thi | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT.S2Q7 IS '2.7 Is this plot belong in household parcels that have a land title? | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT.S2Q8 IS '2.8 Household members with the right to sell/use the land as a guarantee for a l | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_PLOT.S2Q9 IS '2.9 Household members with the right to bequeath the land. | VARCHAR(30) | NULL; packed member codes (e.g. ''0102'' = members 01 and 02; ''99'' = non-member)';
COMMENT ON COLUMN STG_PLOT.S3_Q3 IS '3.3 Number of crops to be surveyed on during this season in the plot. | INT | NULL; CHECK 1–7';
COMMENT ON COLUMN STG_PLOT.PLOT_WEIGHT IS 'Sampling weight of the plot''s season (weights differ by season) | DECIMAL(14,6) | NULL; CHECK > 0';
CREATE OR REPLACE TRIGGER TRG_STG_PLOT_BI
FOR INSERT ON STG_PLOT
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_PLOT_BI;
/

PROMPT Creating STG_PLOT_CROP
CREATE TABLE STG_PLOT_CROP (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    SEASON             NUMBER(10) NOT NULL,
    S2Q1               NUMBER(10) NOT NULL,
    CROP_SEQ_NO        NUMBER(10) NOT NULL,
    S3_Q4              NUMBER(10),
    S3Q4_O             VARCHAR2(200 CHAR),
    S3_Q4A             NUMBER(5,2),
    S3_Q4B             NUMBER(5,2),
    S3_Q5              NUMBER(10),
    S3_Q6              NUMBER(10),
    S3_Q7              NUMBER(10),
    S3_Q7A             NUMBER(10),
    S3_Q7B             NUMBER(10),
    S3_Q8              NUMBER(10),
    S3_Q9              NUMBER(10),
    S3Q10              NUMBER(10),
    S3Q10_O            VARCHAR2(200 CHAR),
    S3_Q11             NUMBER(10),
    S3_Q11B            NUMBER(12,3),
    S3_Q12             NUMBER(12,3),
    S3_Q13             NUMBER(14,2),
    S3_Q14             NUMBER(10),
    S3_Q14B            NUMBER(12,3),
    S3_Q15             NUMBER(12,3),
    S3_Q16             NUMBER(14,2),
    S3_Q17             NUMBER(10),
    S3_Q17_O           VARCHAR2(200 CHAR),
    S3_Q18             NUMBER(12,3),
    S3Q18_3            NUMBER(12,3),
    S3_Q19             NUMBER(12,3),
    S3Q19_3            NUMBER(12,3),
    S3_Q20             NUMBER(12,3),
    S2Q23              NUMBER(10),
    S3_Q21             VARCHAR2(30 CHAR),
    S3_Q21_O           VARCHAR2(200 CHAR),
    CONSTRAINT PK_STG_CROP PRIMARY KEY (LOAD_ID, HHID, SEASON, S2Q1, CROP_SEQ_NO),
    CONSTRAINT FK_STG_CROP_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_CROP_PLOT FOREIGN KEY (LOAD_ID, HHID, SEASON, S2Q1)
        REFERENCES STG_PLOT (LOAD_ID, HHID, SEASON, S2Q1) ON DELETE CASCADE
);
COMMENT ON TABLE STG_PLOT_CROP IS 'One row per crop grown on a plot in a season (up to 7). The seven repeating column groups of Section 3 become rows. Source: Sec 3.';
COMMENT ON COLUMN STG_PLOT_CROP.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_PLOT_CROP.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_PLOT_CROP.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_PLOT_CROP.HHID IS 'Household identification | BIGINT | NOT NULL; → PLOT';
COMMENT ON COLUMN STG_PLOT_CROP.SEASON IS 'Agricultural season (1 = A, 2 = B, 3 = C) | INT | NOT NULL; → PLOT; CHECK IN (1,2,3)';
COMMENT ON COLUMN STG_PLOT_CROP.S2Q1 IS 'Plot number | INT | NOT NULL; → PLOT';
COMMENT ON COLUMN STG_PLOT_CROP.CROP_SEQ_NO IS 'Crop position on the plot (replaces suffix _1 … _7) | INT | NOT NULL; CHECK 1–7';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q4 IS 'Crop name (code) | INT | NOT NULL; crop code (64 codes, see crop list)';
COMMENT ON COLUMN STG_PLOT_CROP.S3Q4_O IS '3.4 Other Crop name | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q4A IS 'Crop proportion (in %) | DECIMAL(5,2) | NOT NULL; CHECK 0–100';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q4B IS 'Crop density (in %) | DECIMAL(5,2) | NOT NULL; CHECK ≥ 0 (values > 100 to be reviewed)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q5 IS '3.5  Number of plants in this plot (for perennial crops) | INT | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q6 IS '3.6 Number of plants to be harvested in this season (for perennial crops) | INT | NULL; CHECK ≥ 0; ≤ s3_q5';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q7 IS '3. 7 Sowing date | INT | NOT NULL; period code (26 codes)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q7A IS 'Was this crop planted in this season? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q7B IS 'Will this crop be harvested in this season? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q8 IS '3.8 Expected period for crop harvesting | INT | NOT NULL; period code (25 codes)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q9 IS '3.9 Type of seeds sown in this plot | INT | NULL; coded (3 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_CROP.S3Q10 IS '3.10 Where did improved seeds sown come from? | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_CROP.S3Q10_O IS '3.10 Where did improved seeds sown come from? | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q11 IS '3.11 Quantity of traditional seeds sown in this plot-Unit | INT | NULL; unit code (4 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q11B IS '3.11 Quantity of traditional seeds sown in this plot-Quantity | DECIMAL(12,3) | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q12 IS '3.12 Quantity of traditional seeds purchased and sown in the plot | DECIMAL(12,3) | NULL; CHECK ≥ 0; ≤ s3_q11b';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q13 IS '3.13 Amount spent for the purchase of traditional seeds for this plot (Rwf) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q14 IS '3.14 Quantity of improved seeds sown in this plot-Unit | INT | NULL; unit code (4 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q14B IS '3.14 Quantity of improved seeds sown in this plot-Quantity | DECIMAL(12,3) | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q15 IS '3.15 Quantity of improved seeds purchased and sown in this plot | DECIMAL(12,3) | NULL; CHECK ≥ 0; ≤ s3_q14b';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q16 IS '3.16 Amount spent for the purchase of improved seeds sown in this plot (Rwf) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q17 IS '3.17 Unit measurement (in used local recipient) | INT | NULL; unit code (6 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q17_O IS '3.17 Other unit measurement (in used local recipient) | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q18 IS '3.18 Quantity already harvested in this season for this plot-Quantity harvested | DECIMAL(12,3) | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_CROP.S3Q18_3 IS '3.18 Quantity already harvested in this season for this plot-Estimate of harvest | DECIMAL(12,3) | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q19 IS '3.19 Remaining quantity to be harvested in this season for this plot-Quantity to | DECIMAL(12,3) | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_CROP.S3Q19_3 IS '3.19 Remaining quantity to be harvested in this season for this plot-Estimates o | DECIMAL(12,3) | NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q20 IS '3.20 Total quantity of harvest for this season in this plot (in Kg) | DECIMAL(12,3) | NULL; CHECK ≥ 0; should equal s3q18_3 + s3q19_3';
COMMENT ON COLUMN STG_PLOT_CROP.S2Q23 IS '2.22 How do you compare the production of this crop in this season and its produ | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q21 IS '3.21. Explanation on crop production status(Order the explanations starting by t | VARCHAR(30) | NULL; packed multi-select letter codes (e.g. ''AEI''); blank = none';
COMMENT ON COLUMN STG_PLOT_CROP.S3_Q21_O IS '3.21. Other explanation on crop production status | VARCHAR(200) | NULL; free text; blank stored as NULL';
CREATE OR REPLACE TRIGGER TRG_STG_CROP_BI
FOR INSERT ON STG_PLOT_CROP
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_CROP_BI;
/

PROMPT Creating STG_PLOT_INPUT_PRACTICE
CREATE TABLE STG_PLOT_INPUT_PRACTICE (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    SEASON             NUMBER(10) NOT NULL,
    S2Q1               NUMBER(10) NOT NULL,
    S4_Q1              NUMBER(10),
    S4_Q2              VARCHAR2(30 CHAR),
    S4_Q2_1            NUMBER(10),
    S4_Q2_2            NUMBER(10),
    S4_Q2_3            NUMBER(10),
    S4_Q2_O            VARCHAR2(200 CHAR),
    S4_Q3              NUMBER(14,2),
    S4_Q4              NUMBER(10),
    S4_Q5              NUMBER(10),
    S4_Q5_O            VARCHAR2(200 CHAR),
    S4_Q12             NUMBER(10),
    S4_Q18             VARCHAR2(30 CHAR),
    S4_Q18_1           NUMBER(10),
    S4_Q18_2           NUMBER(10),
    S4_Q18_3           NUMBER(10),
    S4_Q18_O           VARCHAR2(200 CHAR),
    S4_Q19             NUMBER(10),
    S4_Q19_A           VARCHAR2(30 CHAR),
    S4_Q19_A_O         VARCHAR2(200 CHAR),
    S4_Q19_A1          NUMBER(10),
    S4_Q19_A2          NUMBER(10),
    S4_Q19_A3          NUMBER(10),
    S4_Q20             NUMBER(10),
    S4_Q21             NUMBER(14,2),
    S4_Q22             NUMBER(10),
    S4_Q23             NUMBER(10),
    S4_Q24             VARCHAR2(30 CHAR),
    S4_Q24_1           NUMBER(10),
    S4_Q24_2           NUMBER(10),
    S4_Q24_3           NUMBER(10),
    S4_Q24_O           VARCHAR2(200 CHAR),
    S4_Q25             VARCHAR2(30 CHAR),
    S4_Q25_1           NUMBER(10),
    S4_Q25_2           NUMBER(10),
    S4_Q25_O           VARCHAR2(200 CHAR),
    S4_Q26             NUMBER(14,2),
    S4_Q27             NUMBER(10),
    S4_Q28             NUMBER(10),
    S4_Q28_O           VARCHAR2(200 CHAR),
    S4_Q29             NUMBER(14,2),
    S4_Q30             NUMBER(14,2),
    S4_Q31             NUMBER(10),
    S4_Q32             VARCHAR2(30 CHAR),
    S4_Q32_O           VARCHAR2(200 CHAR),
    S4_Q33             NUMBER(10),
    S4_Q34             NUMBER(10),
    S4_Q35             NUMBER(10),
    S4_Q36             NUMBER(10),
    CONSTRAINT PK_STG_IPP PRIMARY KEY (LOAD_ID, HHID, SEASON, S2Q1),
    CONSTRAINT FK_STG_IPP_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_IPP_PLOT FOREIGN KEY (LOAD_ID, HHID, SEASON, S2Q1)
        REFERENCES STG_PLOT (LOAD_ID, HHID, SEASON, S2Q1) ON DELETE CASCADE
);
COMMENT ON TABLE STG_PLOT_INPUT_PRACTICE IS 'One row per plot-season: organic fertilizer, inorganic fertilizer source, pesticide use flag, soil degradation and anti-erosion, irrigation, mechanisation, other costs and agroforestry. Source: Sec 4 (plot level).';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.HHID IS 'Household identification | BIGINT | NOT NULL; → PLOT';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.SEASON IS 'Agricultural season (1 = A, 2 = B, 3 = C) | INT | NOT NULL; → PLOT; CHECK IN (1,2,3)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S2Q1 IS 'Plot number | INT | NOT NULL; → PLOT';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q1 IS '4.1 Have you used organic fertilizer in this plot during this season? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q2 IS '4.2 Where did organic fertilizer used came from? | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q2_1 IS 'q.4.2 Where did organic fertilizer used came from?_source 1 | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q2_2 IS 'q.4.2 Where did organic fertilizer used came from?_source 2 | INT | NULL; coded (2 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q2_3 IS 'q.4.2 Where did organic fertilizer used came from?_source 3 | INT | NULL; coded (1 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q2_O IS '4.2 Where did organic fertilizer used came from-Other | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q3 IS '4.3 Total cost of organic fertilizer purchased (Frw) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q4 IS '4.4 Have you used inorganic fertilizer in this plot during this season? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q5 IS '4.5 What is the main source of fertilizer used? | INT | NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q5_O IS '4.5 Other main source of fertilizer used? | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q12 IS '4.12 Have you used pesticide/Fungicide in this plot during this current season? | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q18 IS '4.18 Have you experienced any of the following soil degradation threats on this | VARCHAR(30) | NOT NULL; packed multi-select codes (e.g. ''13''); split copies in s4_q18_1–3';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q18_1 IS 'Have you experienced any of the following soil degradation threats on this | INT | NOT NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q18_2 IS 'Have you experienced any of the following soil degradation threats on this | INT | NULL; coded (5 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q18_3 IS 'Have you experienced any of the following soil degradation threats on this | INT | NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q18_O IS '4.18 Other soil degradation threats on this plot? | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q19 IS 'Anti-erosion activity on this plot | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q19_A IS 'Anti-erosion activities existing on this plot | VARCHAR(30) | NULL; packed multi-select letter codes (e.g. ''AEI''); blank = none';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q19_A_O IS 'Other anti-erosion activities existing on this plot | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q19_A1 IS 'Anti-erosion activities existing on this plot type 1 | INT | NULL; coded (10 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q19_A2 IS 'Anti-erosion activities existing on this plot type 2 | INT | NULL; coded (9 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q19_A3 IS 'Anti-erosion activities existing on this plot type 3 | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q20 IS '4.20 Were these anti-erosion activities done during the current agricultural sea | INT | NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q21 IS '4.21 What is the total cost of anti-erosion activities done during this season ( | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q22 IS '4.22 Has this plot been irrigated during this agricultural season? | INT | NOT NULL; coded (4 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q23 IS '4.23 What is irrigation technique used on this plot? | INT | NULL; coded (6 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q24 IS '4.24 What is the source of water for irrigation? | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q24_1 IS 'What is the source of water for irrigation? | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q24_2 IS 'What is the source of water for irrigation? | INT | NULL; coded (5 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q24_3 IS 'What is the source of water for irrigation? | INT | NULL; coded (1 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q24_O IS '4.24 Other source of water for irrigation? | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q25 IS '4.25 What is the irrigation tool have you used? | VARCHAR(30) | NULL; packed multi-select codes (e.g. ''123''); blank = none';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q25_1 IS 'What is the irrigation tool have you used? | INT | NULL; coded (7 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q25_2 IS 'What is the irrigation tool have you used? | INT | NULL; coded (5 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q25_O IS '4.25 Other irrigation tool have you used? | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q26 IS '4.26 What is the cost spent for irrigation activities? (Rwf) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q27 IS '4.27 Did you use any mechanical equipment for agriculture activities on this plo | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q28 IS '4.28 Type of mechanical equipment used. | INT | NULL; coded (2 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q28_O IS '4.28 Other type of mechanical equipment used. | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q29 IS '4.29 Amount paid for use of mechanical equipment on this plot during this season | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q30 IS '4.30 Amount spent on any other agricultural related activities including hired l | DECIMAL(14,2) | NOT NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q31 IS 'agroforestry practice on this plot | INT | NOT NULL; CHECK IN (1,2)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q32 IS 'Agroforestry trees planted in this plot | VARCHAR(30) | NULL; packed multi-select letter codes (e.g. ''AEI''); blank = none';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q32_O IS 'Other agroforestry trees planted in this plot | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q33 IS 'Agroforestry trees planted in this plot-type 1 | INT | NULL; coded (16 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q34 IS 'Agroforestry trees planted in this plot-type 2 | INT | NULL; coded (15 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q35 IS 'Agroforestry trees planted in this plot-type 3 | INT | NULL; coded (9 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INPUT_PRACTICE.S4_Q36 IS 'Agroforestry trees planted in this plot-type 4 | INT | NULL; coded (8 codes, see codebook)';
CREATE OR REPLACE TRIGGER TRG_STG_IPP_BI
FOR INSERT ON STG_PLOT_INPUT_PRACTICE
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_IPP_BI;
/

PROMPT Creating STG_PLOT_INORGANIC_FERTILIZER
CREATE TABLE STG_PLOT_INORGANIC_FERTILIZER (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    SEASON             NUMBER(10) NOT NULL,
    S2Q1               NUMBER(10) NOT NULL,
    FERTILIZER_SEQ_NO  NUMBER(10) NOT NULL,
    S4_Q6              NUMBER(10),
    S4_Q6_O            VARCHAR2(200 CHAR),
    S4_Q7              NUMBER(10),
    S4_Q8              NUMBER(12,3),
    S4_Q9              NUMBER(12,3),
    S4_Q10             NUMBER(14,2),
    S4_Q11             NUMBER(10),
    S4_Q11_O           VARCHAR2(200 CHAR),
    CONSTRAINT PK_STG_FERT PRIMARY KEY (LOAD_ID, HHID, SEASON, S2Q1, FERTILIZER_SEQ_NO),
    CONSTRAINT FK_STG_FERT_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_FERT_IPP FOREIGN KEY (LOAD_ID, HHID, SEASON, S2Q1)
        REFERENCES STG_PLOT_INPUT_PRACTICE (LOAD_ID, HHID, SEASON, S2Q1) ON DELETE CASCADE
);
COMMENT ON TABLE STG_PLOT_INORGANIC_FERTILIZER IS 'One row per inorganic fertilizer applied to a plot in a season (up to 4). Source: Sec 4.6–4.11.';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.HHID IS 'Household identification | BIGINT | NOT NULL; → PLOT_INPUT_PRACTICE';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.SEASON IS 'Agricultural season (1 = A, 2 = B, 3 = C) | INT | NOT NULL; → PLOT_INPUT_PRACTICE; CHECK IN (1,2,3)';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S2Q1 IS 'Plot number | INT | NOT NULL; → PLOT_INPUT_PRACTICE';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.FERTILIZER_SEQ_NO IS 'Fertilizer application number (replaces suffix _2 … _4) | INT | NOT NULL; CHECK 1–4';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S4_Q6 IS '4.6 Type of inorganic fertilizer used | INT | NOT NULL; coded (16 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S4_Q6_O IS '4.6 Other type of inorganic fertilizer used | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S4_Q7 IS '4.7 Measurement unit | INT | NOT NULL; unit code (4 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S4_Q8 IS '4.8 Total quantity used in this plot | DECIMAL(12,3) | NOT NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S4_Q9 IS '4.9 Quantity purchased and used in this plot | DECIMAL(12,3) | NULL; CHECK ≥ 0; ≤ s4_q8';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S4_Q10 IS '4.10 Unit price (Rwf) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S4_Q11 IS '4.11 Main crops to be fertilized? | INT | NULL; crop code (see crop list)';
COMMENT ON COLUMN STG_PLOT_INORGANIC_FERTILIZER.S4_Q11_O IS '4.11 Other main crops to be fertilized? | VARCHAR(200) | NULL; free text; blank stored as NULL';
CREATE OR REPLACE TRIGGER TRG_STG_FERT_BI
FOR INSERT ON STG_PLOT_INORGANIC_FERTILIZER
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_FERT_BI;
/

PROMPT Creating STG_PLOT_PESTICIDE
CREATE TABLE STG_PLOT_PESTICIDE (
    LOAD_ID      NUMBER(10)   NOT NULL,
    SRC_ROW_NUM  NUMBER(10),
    LOADED_AT    TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    HHID               NUMBER(19) NOT NULL,
    SEASON             NUMBER(10) NOT NULL,
    S2Q1               NUMBER(10) NOT NULL,
    PESTICIDE_SEQ_NO   NUMBER(10) NOT NULL,
    S4_Q13             NUMBER(10),
    S4_Q13_O           VARCHAR2(200 CHAR),
    S4_Q14             NUMBER(10),
    S4_Q15             NUMBER(12,3),
    S4_Q16             NUMBER(12,3),
    S4_Q17             NUMBER(14,2),
    CONSTRAINT PK_STG_PEST PRIMARY KEY (LOAD_ID, HHID, SEASON, S2Q1, PESTICIDE_SEQ_NO),
    CONSTRAINT FK_STG_PEST_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_STG_PEST_IPP FOREIGN KEY (LOAD_ID, HHID, SEASON, S2Q1)
        REFERENCES STG_PLOT_INPUT_PRACTICE (LOAD_ID, HHID, SEASON, S2Q1) ON DELETE CASCADE
);
COMMENT ON TABLE STG_PLOT_PESTICIDE IS 'One row per pesticide/fungicide used on a plot in a season (up to 4). Source: Sec 4.13–4.17.';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.LOAD_ID IS 'Load batch (ETL_LOAD_BATCH.LOAD_ID)';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.SRC_ROW_NUM IS 'Row number in the staging CSV (1 = first data row); filled by the Python loader, NULL when imported with the SQL Developer wizard';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.LOADED_AT IS 'Time the row was inserted into Oracle';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.HHID IS 'Household identification | BIGINT | NOT NULL; → PLOT_INPUT_PRACTICE';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.SEASON IS 'Agricultural season (1 = A, 2 = B, 3 = C) | INT | NOT NULL; → PLOT_INPUT_PRACTICE; CHECK IN (1,2,3)';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.S2Q1 IS 'Plot number | INT | NOT NULL; → PLOT_INPUT_PRACTICE';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.PESTICIDE_SEQ_NO IS 'Pesticide/fungicide number (replaces suffix _2 … _4) | INT | NOT NULL; CHECK 1–4';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.S4_Q13 IS '4.13 Type of pesticide/fungicide used | INT | NOT NULL; coded (28 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.S4_Q13_O IS '4.13 Other type of pesticide/fungicide used | VARCHAR(200) | NULL; free text; blank stored as NULL';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.S4_Q14 IS '4.14 Measurement unit | INT | NOT NULL; unit code (4 codes, see codebook)';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.S4_Q15 IS '4.15 Total quantity used | DECIMAL(12,3) | NOT NULL; CHECK ≥ 0';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.S4_Q16 IS '4.16 Quantity purchased and used in the plot | DECIMAL(12,3) | NULL; CHECK ≥ 0; ≤ s4_q15';
COMMENT ON COLUMN STG_PLOT_PESTICIDE.S4_Q17 IS '4.17 Total amount spent on quantity purchased (Frw) | DECIMAL(14,2) | NULL; CHECK ≥ 0 (RWF)';
CREATE OR REPLACE TRIGGER TRG_STG_PEST_BI
FOR INSERT ON STG_PLOT_PESTICIDE
COMPOUND TRIGGER
    v_open NUMBER;
    BEFORE STATEMENT IS
    BEGIN
        v_open := AHS_STG_CTL.CURRENT_LOAD_ID;
    END BEFORE STATEMENT;
    BEFORE EACH ROW IS
    BEGIN
        IF v_open IS NULL THEN
            RAISE_APPLICATION_ERROR(-20010, 'No open load batch. Run AHS_STG_CTL.BEGIN_BATCH first.');
        END IF;
        IF :NEW.LOAD_ID IS NULL THEN
            :NEW.LOAD_ID := v_open;
        ELSIF :NEW.LOAD_ID <> v_open THEN
            RAISE_APPLICATION_ERROR(-20011, 'Batch ' || :NEW.LOAD_ID || ' is closed; rows can only be added to batch ' || v_open || '.');
        END IF;
        :NEW.LOADED_AT := SYSTIMESTAMP;
    END BEFORE EACH ROW;
END TRG_STG_PEST_BI;
/

