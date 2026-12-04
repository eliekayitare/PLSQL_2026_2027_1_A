OPTIONS (SKIP=1, DIRECT=TRUE)
LOAD DATA
CHARACTERSET UTF8
INFILE 'C:\Dev\PL\Capetown\neighbourhoods.csv'
BADFILE '02_etl\logs\neighbourhoods.bad'
DISCARDFILE '02_etl\logs\neighbourhoods.dsc'
TRUNCATE INTO TABLE dim_neighbourhoods
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
    neighbourhood_group CHAR(200),
    neighbourhood_name  CHAR(200)
)
