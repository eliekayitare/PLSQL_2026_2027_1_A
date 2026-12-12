-- Views for Python Charts
CREATE OR REPLACE VIEW v_heavy_rain_days AS
SELECT 
    d.district_name,
    p.province_name,
    EXTRACT(YEAR FROM r.reading_date) AS rain_year,
    COUNT(*) AS heavy_rain_days
FROM rainfall_readings r
JOIN districts d ON r.district_id = d.district_id
JOIN provinces p ON d.province_id = p.province_id
WHERE r.rainfall_mm >= 50
GROUP BY d.district_name, p.province_name, EXTRACT(YEAR FROM r.reading_date);

CREATE OR REPLACE VIEW v_monthly_rainfall AS
SELECT 
    p.province_name,
    EXTRACT(MONTH FROM r.reading_date) AS rain_month,
    AVG(r.rainfall_mm) AS avg_rainfall
FROM rainfall_readings r
JOIN districts d ON r.district_id = d.district_id
JOIN provinces p ON d.province_id = p.province_id
GROUP BY p.province_name, EXTRACT(MONTH FROM r.reading_date);