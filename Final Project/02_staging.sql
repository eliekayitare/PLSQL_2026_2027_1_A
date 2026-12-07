-- ===========================================================
-- 02_staging.sql
-- Raw data stays raw: every column is text, so no row is lost or changed
-- at this stage. All cleaning happens later in PL/SQL.
-- ===========================================================

CREATE TABLE stg_wfp_price (
  price_date    VARCHAR2(30),
  admin1        VARCHAR2(100),
  admin2        VARCHAR2(100),
  market        VARCHAR2(100),
  market_id     VARCHAR2(30),
  latitude      VARCHAR2(30),
  longitude     VARCHAR2(30),
  category      VARCHAR2(100),
  commodity     VARCHAR2(150),
  commodity_id  VARCHAR2(30),
  unit          VARCHAR2(30),
  priceflag     VARCHAR2(30),
  pricetype     VARCHAR2(30),
  currency      VARCHAR2(10),
  price         VARCHAR2(40),
  usdprice      VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY food_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY DETECTED NEWLINE
    SKIP 1                                   -- skip the header line
    NOBADFILE NOLOGFILE
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LRTRIM
    MISSING FIELD VALUES ARE NULL
    (
      price_date, admin1, admin2, market, market_id, latitude, longitude,
      category, commodity, commodity_id, unit, priceflag, pricetype,
      currency, price, usdprice
    )
  )
  LOCATION ('wfp_food_prices_rwa.csv')
)
REJECT LIMIT UNLIMITED;

-- Checks 
SELECT COUNT(*) FROM stg_wfp_price;
SELECT * FROM stg_wfp_price FETCH FIRST 5 ROWS ONLY;
