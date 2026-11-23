-- 08_continents.sql
-- Step 3.7: the 6 continents (typed in by hand) and the continent of each of the 224 partners.
-- Continents follow the UN M49 standard regions; countries are matched by their ISO code.
-- "Other Asia, nes" (S19) is placed in Asia. Run in the FINAL_PROJECT connection with F5.

-- 1. The continents
INSERT INTO continents (continent_id, continent_name) VALUES (1, 'Africa');
INSERT INTO continents (continent_id, continent_name) VALUES (2, 'Americas');
INSERT INTO continents (continent_id, continent_name) VALUES (3, 'Asia');
INSERT INTO continents (continent_id, continent_name) VALUES (4, 'Europe');
INSERT INTO continents (continent_id, continent_name) VALUES (5, 'Oceania');
INSERT INTO continents (continent_id, continent_name) VALUES (6, 'Antarctica');

-- 2. Each country's continent
-- Africa: 56 countries
UPDATE countries SET continent_id = 1 WHERE iso3 IN (
  'AGO', 'BDI', 'BEN', 'BFA', 'BWA', 'CAF', 'CIV', 'CMR', 'COD', 'COG', 'COM', 'CPV',
  'DJI', 'DZA', 'EGY', 'ERI', 'ESH', 'ETH', 'GAB', 'GHA', 'GIN', 'GMB', 'GNB', 'GNQ',
  'IOT', 'KEN', 'LBR', 'LBY', 'LSO', 'MAR', 'MDG', 'MLI', 'MOZ', 'MRT', 'MUS', 'MWI',
  'NAM', 'NER', 'NGA', 'SDN', 'SEN', 'SHN', 'SLE', 'SOM', 'SSD', 'STP', 'SWZ', 'SYC',
  'TCD', 'TGO', 'TUN', 'TZA', 'UGA', 'ZAF', 'ZMB', 'ZWE');

-- Americas: 44 countries
UPDATE countries SET continent_id = 2 WHERE iso3 IN (
  'ABW', 'AIA', 'ARG', 'ATG', 'BHS', 'BLM', 'BLZ', 'BMU', 'BOL', 'BRA', 'BRB', 'CAN',
  'CHL', 'COL', 'CRI', 'CUB', 'CUW', 'CYM', 'DMA', 'DOM', 'ECU', 'FLK', 'GRD', 'GTM',
  'GUY', 'HND', 'HTI', 'JAM', 'KNA', 'MEX', 'MSR', 'NIC', 'PAN', 'PER', 'PRY', 'SLV',
  'SUR', 'TCA', 'TTO', 'URY', 'USA', 'VCT', 'VEN', 'VGB');

-- Asia: 53 countries
UPDATE countries SET continent_id = 3 WHERE iso3 IN (
  'AFG', 'ARE', 'ARM', 'AZE', 'BGD', 'BHR', 'BRN', 'BTN', 'CCK', 'CHN', 'CXR', 'CYP',
  'GEO', 'HKG', 'IDN', 'IND', 'IRN', 'IRQ', 'ISR', 'JOR', 'JPN', 'KAZ', 'KGZ', 'KHM',
  'KOR', 'KWT', 'LAO', 'LBN', 'LKA', 'MAC', 'MDV', 'MMR', 'MNG', 'MYS', 'NPL', 'OMN',
  'PAK', 'PHL', 'PRK', 'PSE', 'QAT', 'S19', 'SAU', 'SGP', 'SYR', 'THA', 'TJK', 'TKM',
  'TLS', 'TUR', 'UZB', 'VNM', 'YEM');

-- Europe: 44 countries
UPDATE countries SET continent_id = 4 WHERE iso3 IN (
  'ALB', 'AND', 'AUT', 'BEL', 'BGR', 'BIH', 'BLR', 'CHE', 'CZE', 'DEU', 'DNK', 'ESP',
  'EST', 'FIN', 'FRA', 'FRO', 'GBR', 'GIB', 'GRC', 'HRV', 'HUN', 'IRL', 'ISL', 'ITA',
  'LTU', 'LUX', 'LVA', 'MDA', 'MKD', 'MLT', 'MNE', 'NLD', 'NOR', 'POL', 'PRT', 'ROU',
  'RUS', 'SMR', 'SRB', 'SVK', 'SVN', 'SWE', 'UKR', 'VAT');

-- Oceania: 23 countries
UPDATE countries SET continent_id = 5 WHERE iso3 IN (
  'ASM', 'AUS', 'COK', 'FJI', 'FSM', 'GUM', 'KIR', 'MHL', 'NCL', 'NFK', 'NIU', 'NRU',
  'NZL', 'PCN', 'PLW', 'PNG', 'PYF', 'SLB', 'TKL', 'TUV', 'UMI', 'VUT', 'WLF');

-- Antarctica: 4 countries
UPDATE countries SET continent_id = 6 WHERE iso3 IN (
  'ATA', 'BVT', 'HMD', 'SGS');

COMMIT;

-- 3. Checks
-- Expected: Africa 56, Americas 44, Asia 53, Europe 44, Oceania 23, Antarctica 4
SELECT c.continent_name, COUNT(k.country_code) AS countries
FROM   continents c
LEFT JOIN countries k ON k.continent_id = c.continent_id
GROUP  BY c.continent_id, c.continent_name
ORDER  BY c.continent_id;

-- Expected: 0 (every country has a continent)
SELECT COUNT(*) AS countries_without_continent FROM countries WHERE continent_id IS NULL;
