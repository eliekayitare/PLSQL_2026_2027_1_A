OPTIONS (SKIP=1, LOAD=150000, ERRORS=10000)
LOAD DATA
CHARACTERSET UTF8
INFILE 'C:\Dev\PL\Capetown\reviews.csv' "STR '\n'"
BADFILE '02_etl\logs\reviews.bad'
DISCARDFILE '02_etl\logs\reviews.dsc'
TRUNCATE INTO TABLE stg_reviews
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
    listing_id,
    id,
    review_date CHAR(30),
    reviewer_id,
    reviewer_name CHAR(200),
    comments CHAR(32000)
)
