
-- Create an external table to read January 2025 NYC taxi trip data
-- directly from the CSV file without loading it into Oracle storage.

CREATE TABLE TAXI_TRIPS_EXT (
    VendorID                  VARCHAR2(100),
    tpep_pickup_datetime      VARCHAR2(100),
    tpep_dropoff_datetime     VARCHAR2(100),
    passenger_count           VARCHAR2(100),
    trip_distance             VARCHAR2(100),
    RatecodeID                VARCHAR2(100),
    store_and_fwd_flag        VARCHAR2(100),
    PULocationID              VARCHAR2(100),
    DOLocationID              VARCHAR2(100),
    payment_type              VARCHAR2(100),
    fare_amount               VARCHAR2(100),
    extra                     VARCHAR2(100),
    mta_tax                   VARCHAR2(100),
    tip_amount                VARCHAR2(100),
    tolls_amount              VARCHAR2(100),
    improvement_surcharge     VARCHAR2(100),
    total_amount              VARCHAR2(100),
    congestion_surcharge      VARCHAR2(100),
    Airport_fee               VARCHAR2(100),
    cbd_congestion_fee        VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY TAXI_DATA_DIR
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY 0x'0A'
        NOBADFILE
        NODISCARDFILE
        NOLOGFILE
        SKIP 1
        FIELDS CSV WITHOUT EMBEDDED
        MISSING FIELD VALUES ARE NULL
    )
    LOCATION ('yellow_tripdata_2025-01.csv')
)
REJECT LIMIT UNLIMITED;
