

EXEC PKG_ACADEMIC_RULES.SUBMIT_MARK(157931, 2085, -500);
EXEC PKG_ACADEMIC_RULES.SUBMIT_MARK(157931, 2085, 90);
EXEC PKG_ACADEMIC_RULES.SUBMIT_MARK(151419, 2191, 95);
 script output:
 
ORA-20015: Result already exists for this student and exam (Rule R5).
ORA-06512: at "LILIANE_PROJECT_28838.PKG_ACADEMIC_RULES", line 72
ORA-06512: at line 1

Mark 95 requires lecturer approval (Rule R6).
Result saved. Status: PENDING_REVIEW.


PL/SQL procedure successfully completed.


STUDENT_ID    EXAM_ID      MARKS REVIEW_STATUS       
---------- ---------- ---------- --------------------
    151419       2191         95 PENDING_REVIEW      

