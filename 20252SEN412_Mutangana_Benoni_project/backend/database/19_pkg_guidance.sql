-- Educational guidance: explained S3 pathway and S6/L5 programme recommendations.
--
-- How a recommendation is worked out (recommend):
--   * The marks come from one school report of the student (S3 -> pathways, S6 or L5 -> programmes).
--     A verified or approved report gives a firm recommendation; a report still waiting for review
--     gives a provisional one; a rejected report cannot be used.
--   * performance = weighted average of the subject results the target asks for. Each subject
--     result is 70% school mark and 30% the student's own practice average (school mark only when
--     the student has not practised that subject).
--   * interest score = share of the target's interest areas the student chose (50 when the student
--     chose none).
--   * total score = 60% performance + 40% interest score.
--   * eligible = every required subject has a mark at or above its minimum (and, for a programme,
--     the report average reaches the programme minimum). Eligible targets are listed first.

CREATE OR REPLACE PACKAGE pkg_guidance AS
  c_w_performance  CONSTANT NUMBER      := 0.6;
  c_w_interest     CONSTANT NUMBER      := 0.4;
  c_w_school_mark  CONSTANT NUMBER      := 0.7;
  c_max_interests  CONSTANT PLS_INTEGER := 5;
  c_max_results    CONSTANT PLS_INTEGER := 6;

  -- Lower-case subject name with aliases resolved (maths -> mathematics)
  FUNCTION canon(p_name VARCHAR2) RETURN VARCHAR2;
  -- Percentage the report shows for a subject, or NULL when the subject is not on the report
  FUNCTION subject_percent(p_report_id VARCHAR2, p_subject VARCHAR2) RETURN NUMBER;

  PROCEDURE list_interests(p_user_id VARCHAR2, p_result OUT CLOB);
  -- p_codes: JSON array of interest codes (at most c_max_interests)
  PROCEDURE set_interests(p_user_id VARCHAR2, p_codes CLOB, p_result OUT CLOB);
  -- p_report_id may be NULL: the student's best usable S3, S6 or L5 report is taken
  PROCEDURE recommend(p_user_id VARCHAR2, p_report_id VARCHAR2, p_result OUT CLOB);
END pkg_guidance;
/

CREATE OR REPLACE PACKAGE BODY pkg_guidance AS

  FUNCTION canon(p_name VARCHAR2) RETURN VARCHAR2 IS
    l_key VARCHAR2(100) := LOWER(TRIM(p_name));
    l_c   VARCHAR2(100);
  BEGIN
    IF l_key IS NULL THEN
      RETURN NULL;
    END IF;
    SELECT canonical INTO l_c FROM subject_aliases WHERE alias = l_key;
    RETURN l_c;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN l_key;
  END canon;

  FUNCTION subject_percent(p_report_id VARCHAR2, p_subject VARCHAR2) RETURN NUMBER IS
    CURSOR c_marks IS
      SELECT subject_name, mark_value, max_value
        FROM report_marks
       WHERE report_id = p_report_id AND max_value > 0 AND mark_value BETWEEN 0 AND max_value;
    l_target VARCHAR2(100) := canon(p_subject);
    l_sum    NUMBER := 0;
    l_n      PLS_INTEGER := 0;
  BEGIN
    FOR m IN c_marks LOOP
      IF canon(m.subject_name) = l_target THEN
        l_sum := l_sum + m.mark_value / m.max_value * 100;
        l_n   := l_n + 1;
      END IF;
    END LOOP;
    IF l_n = 0 THEN
      RETURN NULL;
    END IF;
    RETURN ROUND(l_sum / l_n, 2);
  END subject_percent;

  ----------------------------------------------------------------------------------------
  PROCEDURE list_interests(p_user_id VARCHAR2, p_result OUT CLOB) IS
    CURSOR c_int IS
      SELECT i.code, i.name, CASE WHEN si.user_id IS NULL THEN 0 ELSE 1 END AS selected
        FROM interests i
        LEFT JOIN student_interests si ON si.interest_code = i.code AND si.user_id = p_user_id
       ORDER BY i.name;
    l_arr JSON_ARRAY_T := JSON_ARRAY_T();
    o     JSON_OBJECT_T;
  BEGIN
    FOR x IN c_int LOOP
      o := JSON_OBJECT_T();
      pkg_util.put_str(o, 'code', x.code);
      pkg_util.put_str(o, 'name', x.name);
      pkg_util.put_bool(o, 'selected', x.selected);
      l_arr.append(o);
    END LOOP;
    p_result := l_arr.to_clob();
  END list_interests;

  ----------------------------------------------------------------------------------------
  PROCEDURE set_interests(p_user_id VARCHAR2, p_codes CLOB, p_result OUT CLOB) IS
    CURSOR c_codes(cp_codes CLOB) IS
      SELECT DISTINCT jt.code, i.code AS found
        FROM JSON_TABLE(cp_codes, '$[*]' COLUMNS (code VARCHAR2(30) PATH '$')) jt
        LEFT JOIN interests i ON i.code = jt.code;
    l_check JSON_ARRAY_T;
    l_n     PLS_INTEGER := 0;
  BEGIN
    BEGIN
      l_check := JSON_ARRAY_T.parse(p_codes);
    EXCEPTION
      WHEN OTHERS THEN
        pkg_util.fail(pkg_util.c_validation, 'Interests must be a JSON array of codes');
    END;

    FOR x IN c_codes(p_codes) LOOP
      IF x.found IS NULL THEN
        pkg_util.fail(pkg_util.c_validation, 'Unknown interest: ' || x.code);
      END IF;
      l_n := l_n + 1;
    END LOOP;
    IF l_n > c_max_interests THEN
      pkg_util.fail(pkg_util.c_validation, 'Choose at most ' || c_max_interests || ' interests');
    END IF;

    DELETE FROM student_interests WHERE user_id = p_user_id;
    FOR x IN c_codes(p_codes) LOOP
      INSERT INTO student_interests (user_id, interest_code) VALUES (p_user_id, x.code);
    END LOOP;

    list_interests(p_user_id, p_result);
  END set_interests;

  ----------------------------------------------------------------------------------------
  PROCEDURE recommend(p_user_id VARCHAR2, p_report_id VARCHAR2, p_result OUT CLOB) IS
    r            report_uploads%ROWTYPE;
    l_report_id  report_uploads.id%TYPE := p_report_id;
    l_kind       VARCHAR2(10);
    l_prov       NUMBER := 0;
    l_student_i  NUMBER;

    CURSOR c_cand(cp_kind VARCHAR2, cp_level VARCHAR2) IS
      SELECT id, name, institution, description, min_average
        FROM (SELECT p.id, p.name, CAST(NULL AS VARCHAR2(150)) AS institution, p.description,
                     0 AS min_average
                FROM pathways p
               WHERE cp_kind = 'pathway'
              UNION ALL
              SELECT g.id, g.name, g.institution, g.description, g.min_average
                FROM programmes g
               WHERE cp_kind = 'programme' AND g.entry_level = cp_level)
       ORDER BY name;

    CURSOR c_req(cp_kind VARCHAR2, cp_id VARCHAR2) IS
      SELECT subject_name, min_mark, weight
        FROM (SELECT subject_name, min_mark, weight
                FROM pathway_requirements
               WHERE cp_kind = 'pathway' AND pathway_id = cp_id
              UNION ALL
              SELECT subject_name, min_mark, weight
                FROM programme_requirements
               WHERE cp_kind = 'programme' AND programme_id = cp_id)
       ORDER BY subject_name;

    CURSOR c_int(cp_kind VARCHAR2, cp_id VARCHAR2) IS
      SELECT i.name, CASE WHEN si.user_id IS NULL THEN 0 ELSE 1 END AS matched
        FROM interests i
        JOIN (SELECT interest_code FROM pathway_interests
               WHERE cp_kind = 'pathway' AND pathway_id = cp_id
              UNION ALL
              SELECT interest_code FROM programme_interests
               WHERE cp_kind = 'programme' AND programme_id = cp_id) t
          ON t.interest_code = i.code
        LEFT JOIN student_interests si ON si.interest_code = i.code AND si.user_id = p_user_id
       ORDER BY i.name;

    CURSOR c_out(cp_kind VARCHAR2, cp_report VARCHAR2) IS
      SELECT target_id, target_name, institution, score, eligible, explanation
        FROM recommendations
       WHERE user_id = p_user_id AND report_id = cp_report AND kind = cp_kind
       ORDER BY eligible DESC, score DESC, target_name
       FETCH FIRST c_max_results ROWS ONLY;

    l_mark      NUMBER;
    l_prac      NUMBER;
    l_blend     NUMBER;
    l_met       NUMBER;
    l_all_met   BOOLEAN;
    l_sum       NUMBER;
    l_sum_w     NUMBER;
    l_perf      NUMBER;
    l_total_i   PLS_INTEGER;
    l_matched   PLS_INTEGER;
    l_iscore    NUMBER;
    l_score     NUMBER;
    l_eligible  NUMBER;
    l_text      VARCHAR2(1500);
    l_notes     VARCHAR2(600);
    l_reqs      JSON_ARRAY_T;
    l_names     JSON_ARRAY_T;
    l_expl      JSON_OBJECT_T;
    l_expl_clob CLOB;
    q           JSON_OBJECT_T;
    l_results   JSON_ARRAY_T := JSON_ARRAY_T();
    o           JSON_OBJECT_T;
    l_rep       JSON_OBJECT_T := JSON_OBJECT_T();
    l_obj       JSON_OBJECT_T := JSON_OBJECT_T();
    l_note      VARCHAR2(300);
  BEGIN
    -- 1. which report?
    IF l_report_id IS NULL THEN
      BEGIN
        SELECT id INTO l_report_id
          FROM (SELECT id FROM report_uploads
                 WHERE user_id = p_user_id AND class_level IN ('S3', 'S6', 'L5')
                   AND status <> 'rejected'
                 ORDER BY CASE WHEN status IN ('verified', 'approved') THEN 0 ELSE 1 END,
                          school_year DESC, term DESC, uploaded_at DESC)
         FETCH FIRST 1 ROW ONLY;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          pkg_util.fail(pkg_util.c_not_found,
            'Add an S3, S6 or L5 school report first (upload a PDF or type your marks).');
      END;
    END IF;

    BEGIN
      SELECT * INTO r FROM report_uploads WHERE id = l_report_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        pkg_util.fail(pkg_util.c_not_found, 'Report not found');
    END;
    IF r.user_id <> p_user_id THEN
      pkg_util.fail(pkg_util.c_forbidden, 'You can only use your own reports');
    END IF;
    IF r.status = 'rejected' THEN
      pkg_util.fail(pkg_util.c_conflict, 'This report was rejected by a reviewer and cannot be used');
    END IF;
    IF r.class_level = 'S3' THEN
      l_kind := 'pathway';
    ELSIF r.class_level IN ('S6', 'L5') THEN
      l_kind := 'programme';
    ELSE
      pkg_util.fail(pkg_util.c_validation,
        'Guidance uses an S3 report (pathways) or an S6 / L5 report (programmes)');
    END IF;
    IF r.status NOT IN ('verified', 'approved') THEN
      l_prov := 1;
    END IF;

    SELECT COUNT(*) INTO l_student_i FROM student_interests WHERE user_id = p_user_id;

    -- 2. score every candidate
    DELETE FROM recommendations WHERE user_id = p_user_id AND report_id = l_report_id AND kind = l_kind;

    FOR cand IN c_cand(l_kind, r.class_level) LOOP
      l_sum     := 0;
      l_sum_w   := 0;
      l_all_met := TRUE;
      l_text    := NULL;
      l_notes   := NULL;
      l_reqs    := JSON_ARRAY_T();

      FOR rq IN c_req(l_kind, cand.id) LOOP
        l_mark := subject_percent(l_report_id, rq.subject_name);
        l_prac := pkg_reports.practice_average(p_user_id, rq.subject_name);
        IF l_mark IS NULL THEN
          l_blend := 0;
          l_met   := 0;
        ELSE
          IF l_prac IS NULL THEN
            l_blend := l_mark;
          ELSE
            l_blend := c_w_school_mark * l_mark + (1 - c_w_school_mark) * l_prac;
          END IF;
          IF l_mark >= rq.min_mark THEN
            l_met := 1;
          ELSE
            l_met := 0;
          END IF;
        END IF;
        IF l_met = 0 THEN
          l_all_met := FALSE;
        END IF;
        l_sum   := l_sum + rq.weight * l_blend;
        l_sum_w := l_sum_w + rq.weight;

        q := JSON_OBJECT_T();
        pkg_util.put_str(q, 'subject', rq.subject_name);
        pkg_util.put_num(q, 'mark', l_mark);
        pkg_util.put_num(q, 'required', rq.min_mark);
        pkg_util.put_num(q, 'practiceAverage', l_prac);
        pkg_util.put_bool(q, 'met', l_met);
        l_reqs.append(q);

        IF l_mark IS NULL THEN
          l_text := SUBSTR(l_text || rq.subject_name || ': not on your report (needs ' || rq.min_mark || '%); ', 1, 1500);
        ELSE
          l_text := SUBSTR(l_text || rq.subject_name || ' ' || ROUND(l_mark) || '% (needs ' || rq.min_mark || '%); ', 1, 1500);
        END IF;
      END LOOP;

      IF l_sum_w = 0 THEN
        l_perf := 0;
      ELSE
        l_perf := ROUND(l_sum / l_sum_w, 2);
      END IF;

      -- programme minimum for the overall average
      IF cand.min_average > 0 AND NVL(r.computed_average, 0) < cand.min_average THEN
        l_all_met := FALSE;
        l_notes := 'Overall average ' || NVL(r.computed_average, 0) || '% is below the ' || cand.min_average || '% asked for.';
      END IF;

      -- interests
      l_total_i := 0;
      l_matched := 0;
      l_names   := JSON_ARRAY_T();
      FOR it IN c_int(l_kind, cand.id) LOOP
        l_total_i := l_total_i + 1;
        IF it.matched = 1 THEN
          l_matched := l_matched + 1;
          l_names.append(it.name);
        END IF;
      END LOOP;
      IF l_student_i = 0 THEN
        l_iscore := 50;
      ELSIF l_total_i = 0 THEN
        l_iscore := 0;
      ELSE
        l_iscore := ROUND(l_matched / l_total_i * 100, 2);
      END IF;

      l_score := ROUND(c_w_performance * l_perf + c_w_interest * l_iscore, 2);
      IF l_all_met THEN
        l_eligible := 1;
      ELSE
        l_eligible := 0;
      END IF;

      IF l_eligible = 1 THEN
        l_note := 'You meet every requirement. ';
      ELSE
        l_note := 'Not yet eligible: at least one requirement is not met. ';
      END IF;
      IF l_matched > 0 THEN
        l_note := l_note || 'It matches ' || l_matched || ' of your interests. ';
      END IF;

      l_expl := JSON_OBJECT_T();
      l_expl.put('requirements', l_reqs);
      l_expl.put('matchedInterests', l_names);
      pkg_util.put_num(l_expl, 'performance', l_perf);
      pkg_util.put_num(l_expl, 'interestScore', l_iscore);
      pkg_util.put_str(l_expl, 'summary', SUBSTR(l_note || NVL(l_notes, '') || ' ' || l_text, 1, 2000));
      l_expl_clob := l_expl.to_clob();

      INSERT INTO recommendations (user_id, report_id, kind, target_id, target_name, institution,
                                   score, eligible, provisional, explanation)
      VALUES (p_user_id, l_report_id, l_kind, cand.id, cand.name, cand.institution,
              l_score, l_eligible, l_prov, l_expl_clob);
    END LOOP;

    -- 3. top results, eligible first
    FOR x IN c_out(l_kind, l_report_id) LOOP
      o := JSON_OBJECT_T();
      pkg_util.put_str(o, 'targetId', x.target_id);
      pkg_util.put_str(o, 'name', x.target_name);
      pkg_util.put_str(o, 'institution', x.institution);
      pkg_util.put_num(o, 'score', x.score);
      pkg_util.put_bool(o, 'eligible', x.eligible);
      pkg_util.put_json(o, 'explanation', x.explanation, '{}');
      l_results.append(o);
    END LOOP;

    pkg_util.put_str(l_rep, '_id', r.id);
    pkg_util.put_str(l_rep, 'classLevel', r.class_level);
    pkg_util.put_num(l_rep, 'schoolYear', r.school_year);
    pkg_util.put_num(l_rep, 'term', r.term);
    pkg_util.put_str(l_rep, 'status', r.status);
    pkg_util.put_num(l_rep, 'average', r.computed_average);

    pkg_util.put_str(l_obj, 'kind', l_kind);
    pkg_util.put_bool(l_obj, 'provisional', l_prov);
    IF l_prov = 1 THEN
      pkg_util.put_str(l_obj, 'notice',
        'This report is still waiting for review, so the advice is provisional.');
    END IF;
    pkg_util.put_num(l_obj, 'interestsChosen', l_student_i);
    l_obj.put('report', l_rep);
    l_obj.put('results', l_results);
    p_result := l_obj.to_clob();
  END recommend;

END pkg_guidance;
/
