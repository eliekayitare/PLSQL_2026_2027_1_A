-- =====================================================================
-- MindCheck Rwanda - 02_seed.sql
-- Reference data: severity bands, the 42 questions (subscale mapping),
-- and advice text per band. Needs 01_create_tables.sql first.
-- =====================================================================

-- ---------- Severity bands (DASS-42 raw-score cut-offs) ----------
-- VERIFY these numbers against the official DASS manual before submitting.
-- D = Depression, A = Anxiety, S = Stress
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('D','NORMAL',0,9);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('D','MILD',10,13);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('D','MODERATE',14,20);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('D','SEVERE',21,27);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('D','EXTREMELY SEVERE',28,42);

INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('A','NORMAL',0,7);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('A','MILD',8,9);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('A','MODERATE',10,14);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('A','SEVERE',15,19);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('A','EXTREMELY SEVERE',20,42);

INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('S','NORMAL',0,14);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('S','MILD',15,18);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('S','MODERATE',19,25);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('S','SEVERE',26,33);
INSERT INTO severity_bands (subscale, band_name, min_score, max_score) VALUES ('S','EXTREMELY SEVERE',34,42);

-- ---------- Questions: subscale mapping for items 1..42 ----------
-- The question TEXT is a placeholder. Replace it with the official item
-- wording from the dataset's codebook (see UPDATE example at the bottom).
INSERT INTO questions (question_no, question_text, subscale)
SELECT LEVEL,
       'Item ' || LEVEL || ' - replace with wording from the codebook',
       CASE
         WHEN LEVEL IN (3,5,10,13,16,17,21,24,26,31,34,37,38,42) THEN 'D'
         WHEN LEVEL IN (2,4,7,9,15,19,20,23,25,28,30,36,40,41)   THEN 'A'
         ELSE 'S'
       END
FROM dual CONNECT BY LEVEL <= 42;

-- ---------- Recommendations: one advice text per band ----------
-- These are general awareness messages, not diagnoses.
INSERT INTO recommendations (band_id, advice_text, seek_help)
SELECT b.band_id,
       REPLACE(
         CASE b.band_name
           WHEN 'NORMAL' THEN
             'Your {x} score is in the normal range. Keep up healthy habits: regular sleep, physical activity, and staying connected with people you trust.'
           WHEN 'MILD' THEN
             'Your {x} score is mildly elevated. Try simple routines such as regular sleep, exercise, breathing or relaxation exercises, and talking with a friend or family member. You can take the screening again in a few weeks.'
           WHEN 'MODERATE' THEN
             'Your {x} score is moderately elevated. We recommend talking to someone you trust and considering a visit to a counsellor or your nearest health centre.'
           WHEN 'SEVERE' THEN
             'Your {x} score is high. Please reach out to a counsellor or health professional soon. You do not have to go through this alone.'
           WHEN 'EXTREMELY SEVERE' THEN
             'Your {x} score is very high. Please contact a health professional or counsellor as soon as possible. If you feel unsafe or are thinking of harming yourself, go to the nearest health facility or call emergency services right away.'
         END,
         '{x}',
         CASE b.subscale WHEN 'D' THEN 'depression' WHEN 'A' THEN 'anxiety' ELSE 'stress' END),
       CASE WHEN b.band_name IN ('NORMAL','MILD') THEN 'N' ELSE 'Y' END
FROM severity_bands b;

COMMIT;

-- ---------- Example: filling in real question text later ----------
-- UPDATE questions SET question_text = '<official wording>' WHERE question_no = 1;
-- COMMIT;

-- ---------- Quick checks ----------
-- SELECT subscale, COUNT(*) FROM questions GROUP BY subscale;        -- 14 / 14 / 14
-- SELECT COUNT(*) FROM severity_bands;                               -- 15
-- SELECT COUNT(*) FROM recommendations;                              -- 15
