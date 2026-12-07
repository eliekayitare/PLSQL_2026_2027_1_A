-- Step 29.9: Verify payment codes across all accepted trips
SET LINESIZE 150

SELECT
    COUNT(*) AS accepted_trips,
    COUNT(CASE WHEN p.payment_type_id <> 5 THEN 1 END) AS other_known_codes,
    COUNT(CASE WHEN p.payment_type_id = 5 THEN 1 END) AS code_5_unknown,
    COUNT(CASE WHEN t.payment_type_id IS NULL THEN 1 END) AS missing_code,
    COUNT(CASE
              WHEN t.payment_type_id IS NOT NULL
               AND p.payment_type_id IS NULL THEN 1
          END) AS unrecognized_code
FROM taxi_trips t
LEFT JOIN payment_types p
    ON p.payment_type_id = t.payment_type_id;