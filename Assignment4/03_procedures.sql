Phase 3 tests 
-- ============================================================  
-- 3.1 default p_min_graded (= 1), then undo DECLARE     v_changed   NUMBER;     v_unchanged NUMBER; BEGIN 
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged); 
    DBMS_OUTPUT.PUT_LINE('Default (min 1 graded) : changed ' || v_changed 
                         || ', unchanged ' || v_unchanged); END; 
/ 
ROLLBACK; 
 
-- 3.1 named notation p_min_graded => 3, then undo DECLARE     v_changed   NUMBER;     v_unchanged NUMBER; BEGIN 
    pr_recalculate_all_gpas(p_min_graded => 3,                             p_changed    => v_changed,                             p_unchanged  => v_unchanged); 
    DBMS_OUTPUT.PUT_LINE('p_min_graded => 3      : changed ' || v_changed 
                         || ', unchanged ' || v_unchanged); END; 
/ 
ROLLBACK; 
 
-- 3.2 positional notation BEGIN 
    pr_course_report('Computer Science'); 
END; 
/ 
 
-- 3.2 named notation BEGIN 
    pr_course_report(p_department => 'English'); 
END; 
/ 
 
-- 3.2 no argument (all departments) BEGIN 
    pr_course_report; 
END; 
/ 
