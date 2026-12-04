OPTIONS (SKIP=1, LOAD=250000, DIRECT=TRUE)
LOAD DATA
CHARACTERSET UTF8
INFILE 'C:\Dev\PL\Capetown\calendar.csv'
BADFILE '02_etl\logs\calendar.bad'
DISCARDFILE '02_etl\logs\calendar.dsc'
TRUNCATE INTO TABLE stg_calendar
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
    listing_id,
    cal_date CHAR(30),
    available CHAR(10),
    minimum_nights,
    maximum_nights
)
