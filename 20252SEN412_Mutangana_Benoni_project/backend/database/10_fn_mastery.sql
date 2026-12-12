-- Standalone function: weighted mastery of a topic from the student's last three practice attempts.
-- Newest attempt weighs 50%, the one before 30%, the one before that 20% (weights are renormalised
-- when fewer than three attempts exist). Returns 0 when the student has not practised the topic.

CREATE OR REPLACE FUNCTION fn_mastery_score(p_user_id VARCHAR2, p_topic_id VARCHAR2) RETURN NUMBER IS
  CURSOR c_recent IS
    SELECT score
      FROM practice_attempts
     WHERE user_id = p_user_id
       AND topic_id = p_topic_id
     ORDER BY taken_at DESC, id DESC
     FETCH FIRST 3 ROWS ONLY;

  l_pos    PLS_INTEGER := 0;
  l_weight NUMBER;
  l_sum    NUMBER := 0;
  l_wsum   NUMBER := 0;
BEGIN
  FOR r IN c_recent LOOP
    l_pos := l_pos + 1;
    IF l_pos = 1 THEN
      l_weight := 0.5;
    ELSIF l_pos = 2 THEN
      l_weight := 0.3;
    ELSE
      l_weight := 0.2;
    END IF;
    l_sum  := l_sum + r.score * l_weight;
    l_wsum := l_wsum + l_weight;
  END LOOP;

  IF l_wsum = 0 THEN
    RETURN 0;
  END IF;
  RETURN ROUND(l_sum / l_wsum, 2);
END fn_mastery_score;
/
