-- =====================================================================
-- MindCheck Rwanda - 10_views.sql
-- Read-only views: answers to the 5 questions, and the ONLY data the
-- "ask your system" AI may read. No names or emails are exposed.
-- Note: chatbot users enter country as text ('Rwanda'); dataset uses ISO
-- codes ('MY','US'). v_scores_base maps 'RWANDA' to 'RW' so they compare.
-- =====================================================================
CREATE OR REPLACE VIEW v_scores_base AS
SELECT s.screening_id, r.source,
       CASE WHEN UPPER(r.country) = 'RWANDA' THEN 'RW' ELSE UPPER(r.country) END AS country,
       r.age, r.gender, r.education,
       res.dep_score, res.anx_score, res.str_score,
       bd.band_name AS dep_band, ba.band_name AS anx_band, bs.band_name AS str_band
  FROM results res
  JOIN screenings s       ON s.screening_id = res.screening_id
  JOIN respondents r      ON r.respondent_id = s.respondent_id
  JOIN severity_bands bd  ON bd.band_id = res.dep_band_id
  JOIN severity_bands ba  ON ba.band_id = res.anx_band_id
  JOIN severity_bands bs  ON bs.band_id = res.str_band_id
WITH READ ONLY;

-- Q1. Which age groups have the highest average depression?
CREATE OR REPLACE VIEW v_dep_by_age_group AS
SELECT g.age_group, COUNT(*) AS people,
       ROUND(AVG(g.dep_score), 1) AS avg_depression,
       ROUND(100 * AVG(CASE WHEN g.dep_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END), 1) AS pct_severe
  FROM (SELECT CASE WHEN age < 18 THEN '13-17' WHEN age < 25 THEN '18-24'
                    WHEN age < 35 THEN '25-34' WHEN age < 45 THEN '35-44' ELSE '45+' END AS age_group,
               dep_score, dep_band
          FROM v_scores_base WHERE age IS NOT NULL) g
 GROUP BY g.age_group
 ORDER BY g.age_group
WITH READ ONLY;

-- Q2. How does severity differ by country (and how does Rwanda compare)?
CREATE OR REPLACE VIEW v_scores_by_country AS
SELECT country, COUNT(*) AS people,
       ROUND(AVG(dep_score), 1) AS avg_depression,
       ROUND(AVG(anx_score), 1) AS avg_anxiety,
       ROUND(AVG(str_score), 1) AS avg_stress,
       ROUND(100 * AVG(CASE WHEN dep_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END), 1) AS pct_severe_dep
  FROM v_scores_base
 GROUP BY country
HAVING COUNT(*) >= 100 OR country = 'RW'
 ORDER BY people DESC
WITH READ ONLY;

-- Q3. Does education level relate to stress severity?
CREATE OR REPLACE VIEW v_stress_by_education AS
SELECT NVL(education, 'Not stated') AS education, COUNT(*) AS people,
       ROUND(AVG(str_score), 1) AS avg_stress,
       ROUND(100 * AVG(CASE WHEN str_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END), 1) AS pct_severe_stress
  FROM v_scores_base
 GROUP BY NVL(education, 'Not stated')
 ORDER BY avg_stress DESC
WITH READ ONLY;

-- Extra: by gender
CREATE OR REPLACE VIEW v_scores_by_gender AS
SELECT NVL(gender, 'Not stated') AS gender, COUNT(*) AS people,
       ROUND(AVG(dep_score), 1) AS avg_depression,
       ROUND(AVG(anx_score), 1) AS avg_anxiety,
       ROUND(AVG(str_score), 1) AS avg_stress
  FROM v_scores_base
 GROUP BY NVL(gender, 'Not stated')
WITH READ ONLY;

-- Q4. What share of people fall in the severe / extremely severe bands?
CREATE OR REPLACE VIEW v_severe_share AS
SELECT 'Depression' AS subscale, source, COUNT(*) AS people,
       SUM(CASE WHEN dep_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END) AS severe_people,
       ROUND(100 * AVG(CASE WHEN dep_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END), 1) AS pct_severe
  FROM v_scores_base GROUP BY source
UNION ALL
SELECT 'Anxiety', source, COUNT(*),
       SUM(CASE WHEN anx_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END),
       ROUND(100 * AVG(CASE WHEN anx_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END), 1)
  FROM v_scores_base GROUP BY source
UNION ALL
SELECT 'Stress', source, COUNT(*),
       SUM(CASE WHEN str_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END),
       ROUND(100 * AVG(CASE WHEN str_band IN ('SEVERE','EXTREMELY SEVERE') THEN 1 ELSE 0 END), 1)
  FROM v_scores_base GROUP BY source
WITH READ ONLY;

-- Q5. Which cases are still open and unassigned?
CREATE OR REPLACE VIEW v_open_unassigned_cases AS
SELECT c.case_id, c.opened_at, rs.country, rs.age,
       res.dep_score, res.anx_score, res.str_score
  FROM cases c
  JOIN screenings s   ON s.screening_id = c.screening_id
  JOIN respondents rs ON rs.respondent_id = s.respondent_id
  LEFT JOIN results res ON res.screening_id = c.screening_id
 WHERE c.status <> 'CLOSED' AND c.counsellor_id IS NULL
WITH READ ONLY;

-- Data for the prediction notebook (dataset rows only)
CREATE OR REPLACE VIEW v_prediction_data AS
SELECT dep_score, anx_score, str_score, age, gender, education
  FROM v_scores_base WHERE source = 'DATASET'
WITH READ ONLY;
SHOW ERRORS
