-- MindCheck Rwanda - 11_questions_queries.sql
-- The 5 questions from the proposal, answered from the read-only views.
-- (Question 4 was changed from "per year" to "by source" because the
--  dataset has no date column.)

-- Q1. Which age groups have the highest average depression?
SELECT * FROM v_dep_by_age_group;

-- Q2. How does severity differ by country? Where is Rwanda (RW, chatbot users only)?
SELECT * FROM v_scores_by_country;

-- Q3. Does education level relate to stress severity?
SELECT * FROM v_stress_by_education;

-- Q4. Share of people in severe / extremely severe bands, per subscale and source
SELECT * FROM v_severe_share ORDER BY subscale, source;

-- Q5. Open cases that nobody has taken yet
SELECT * FROM v_open_unassigned_cases ORDER BY opened_at;

-- Extra: by gender
SELECT * FROM v_scores_by_gender;
