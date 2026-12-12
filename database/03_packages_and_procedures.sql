-- ============================================================
-- YOUTH EMPLOYMENT AND SKILLS GAP INTELLIGENCE SYSTEM
-- PACKAGES AND STORED PROCEDURES
-- ============================================================

-- IMPORTANT NOTES:
-- SKILLS_GAP_PKG calls GET_AVERAGE_SKILL_GAP, so create the function from 04_functions.sql before compiling this script. ASK_PROJECT_QUESTION reads AI_OCCUPATION_KNOWLEDGE, so create that view from 07_analysis_views.sql first. The question-answering procedure is keyword-based and database-backed; it is not a generative AI model.

-- Skill-gap procedure

CREATE OR REPLACE PROCEDURE CALCULATE_SKILL_GAPS (
    p_user_id NUMBER,
    p_occupation_id NUMBER
)
AS
BEGIN
    FOR r IN (
        SELECT
            s.skill_name,
            NVL(us.proficiency_level, 0) AS current_level,
            os.level_value AS required_level,
            GREATEST(
                os.level_value - NVL(us.proficiency_level, 0), 0
            ) AS skill_gap
        FROM OCCUPATION_SKILLS os
        JOIN SKILLS s ON s.skill_id = os.skill_id
        LEFT JOIN USER_SKILLS us
            ON us.skill_id = os.skill_id
           AND us.user_id = p_user_id
        WHERE os.occupation_id = p_occupation_id
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            r.skill_name || ' | Current: ' || r.current_level ||
            ' | Required: ' || r.required_level ||
            ' | Gap: ' || r.skill_gap
        );
    END LOOP;
END;
/

-- Skills-gap package specification and body

CREATE OR REPLACE PACKAGE SKILLS_GAP_PKG AS

    PROCEDURE CALCULATE_GAPS (
        p_user_id NUMBER,
        p_occupation_id NUMBER
    );

    FUNCTION AVERAGE_GAP (
        p_user_id NUMBER,
        p_occupation_id NUMBER
    ) RETURN NUMBER;

END SKILLS_GAP_PKG;
/

CREATE OR REPLACE PACKAGE BODY SKILLS_GAP_PKG AS

    PROCEDURE CALCULATE_GAPS (
        p_user_id NUMBER,
        p_occupation_id NUMBER
    )
    IS
    BEGIN
        CALCULATE_SKILL_GAPS(p_user_id, p_occupation_id);
    END CALCULATE_GAPS;

    FUNCTION AVERAGE_GAP (
        p_user_id NUMBER,
        p_occupation_id NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN GET_AVERAGE_SKILL_GAP(p_user_id, p_occupation_id);
    END AVERAGE_GAP;

END SKILLS_GAP_PKG;
/

-- Proficiency validation procedure

CREATE OR REPLACE PROCEDURE VALIDATE_PROFICIENCY (
    p_level NUMBER
)
AS
BEGIN
    IF p_level IS NULL OR p_level < 0 OR p_level > 7 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Invalid proficiency level. Enter a value from 0 to 7.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('Proficiency level is valid.');
END;
/

-- Database-backed, keyword-based question answering procedure

-- ==========================================
-- AI QUESTION-ANSWERING: QUESTION PROCESSOR
-- ==========================================

CREATE OR REPLACE PROCEDURE ASK_PROJECT_QUESTION (
    p_question VARCHAR2
)
AS
BEGIN
    IF UPPER(p_question) LIKE '%TOP SKILLS%' THEN

        DBMS_OUTPUT.PUT_LINE('Top 5 Essential Skills:');

        FOR r IN (
            SELECT skill_name, AVG(importance_value) AS importance
            FROM AI_OCCUPATION_KNOWLEDGE
            GROUP BY skill_name
            ORDER BY importance DESC
            FETCH FIRST 5 ROWS ONLY
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.skill_name || ' - Importance: ' ||
                ROUND(r.importance, 2)
            );
        END LOOP;

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Question not recognized. Try asking about TOP SKILLS.'
        );
    END IF;
END;
/
