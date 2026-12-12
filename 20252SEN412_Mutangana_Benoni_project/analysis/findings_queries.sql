-- The three findings and the prediction, written as Oracle SQL on the cleaned data
-- (run after: npm run dataset:load). They give the same story as the notebook.

-- Data quality summary produced by pkg_dataset.clean_all
SELECT step, row_count FROM ds_cleaning_log ORDER BY step;

-- Finding 1: average mark by subject (lowest first)
SELECT subject_name,
       ROUND(AVG(mark_pct), 1) AS avg_pct,
       COUNT(*)                AS marks
  FROM ds_clean_marks
 GROUP BY subject_name
 ORDER BY avg_pct;

-- Finding 2: correlation and slope between weekly study hours and the Term 3 average
SELECT COUNT(*)                                 AS students,
       ROUND(CORR(study_hours_week, avg_pct), 2) AS correlation,
       ROUND(REGR_SLOPE(avg_pct, study_hours_week), 2) AS points_per_extra_hour
  FROM v_student_term
 WHERE term = 3;

-- Finding 3: improvement from Term 1 to Term 3, students above or below the median study time
WITH w AS (
  SELECT student_code,
         MAX(CASE WHEN term = 1 THEN avg_pct END) AS t1,
         MAX(CASE WHEN term = 3 THEN avg_pct END) AS t3,
         MAX(study_hours_week)                    AS hours
    FROM v_student_term
   GROUP BY student_code
  HAVING COUNT(*) = 3
)
SELECT CASE WHEN hours >= (SELECT MEDIAN(hours) FROM w) THEN 'studies at or above the median' ELSE 'studies below the median' END AS grp,
       COUNT(*)                      AS students,
       ROUND(AVG(t3 - t1), 1)        AS avg_gain_points
  FROM w
 GROUP BY CASE WHEN hours >= (SELECT MEDIAN(hours) FROM w) THEN 'studies at or above the median' ELSE 'studies below the median' END;

-- Prediction (simple version in SQL): Term 3 average from the Term 2 average
WITH w AS (
  SELECT student_code,
         MAX(CASE WHEN term = 2 THEN avg_pct END) AS t2,
         MAX(CASE WHEN term = 3 THEN avg_pct END) AS t3
    FROM v_student_term
   GROUP BY student_code
  HAVING COUNT(*) >= 2
)
SELECT ROUND(REGR_SLOPE(t3, t2), 3)     AS slope,
       ROUND(REGR_INTERCEPT(t3, t2), 2) AS intercept,
       ROUND(REGR_R2(t3, t2), 3)        AS r_squared
  FROM w
 WHERE t2 IS NOT NULL AND t3 IS NOT NULL;
