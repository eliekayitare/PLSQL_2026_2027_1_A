-- ============================================================
-- YOUTH EMPLOYMENT AND SKILLS GAP INTELLIGENCE SYSTEM
-- VALIDATION AND AUDIT TRIGGERS
-- ============================================================

-- IMPORTANT NOTES:
-- Contains the four triggers present in the submitted source: one proficiency-validation trigger and three audit triggers for USER_SKILLS, APP_USERS and OCCUPATION_SKILLS.

CREATE OR REPLACE TRIGGER TRG_VALIDATE_USER_SKILL
BEFORE INSERT OR UPDATE ON USER_SKILLS
FOR EACH ROW
BEGIN
    IF :NEW.PROFICIENCY_LEVEL IS NULL
       OR :NEW.PROFICIENCY_LEVEL < 0
       OR :NEW.PROFICIENCY_LEVEL > 7 THEN

        RAISE_APPLICATION_ERROR(
            -20002,
            'Proficiency must be between 0 and 7.'
        );
    END IF;
END;
/

CREATE OR REPLACE TRIGGER TRG_AUDIT_USER_SKILLS
AFTER INSERT OR UPDATE OR DELETE ON USER_SKILLS
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO AUDIT_LOGS (
            user_id, action_type, table_name, record_id, action_details
        )
        VALUES (
            :NEW.USER_ID, 'INSERT', 'USER_SKILLS',
            :NEW.USER_SKILL_ID, 'New user skill added'
        );

    ELSIF UPDATING THEN
        INSERT INTO AUDIT_LOGS (
            user_id, action_type, table_name, record_id, action_details
        )
        VALUES (
            :NEW.USER_ID, 'UPDATE', 'USER_SKILLS',
            :NEW.USER_SKILL_ID, 'User skill updated'
        );

    ELSIF DELETING THEN
        INSERT INTO AUDIT_LOGS (
            user_id, action_type, table_name, record_id, action_details
        )
        VALUES (
            :OLD.USER_ID, 'DELETE', 'USER_SKILLS',
            :OLD.USER_SKILL_ID, 'User skill deleted'
        );
    END IF;
END;
/

CREATE OR REPLACE TRIGGER TRG_AUDIT_APP_USERS
AFTER INSERT OR UPDATE OR DELETE ON APP_USERS
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO AUDIT_LOGS
        (user_id, action_type, table_name, record_id, action_details)
        VALUES
        (:NEW.USER_ID, 'INSERT', 'APP_USERS',
         :NEW.USER_ID, 'New user account created');

    ELSIF UPDATING THEN
        INSERT INTO AUDIT_LOGS
        (user_id, action_type, table_name, record_id, action_details)
        VALUES
        (:NEW.USER_ID, 'UPDATE', 'APP_USERS',
         :NEW.USER_ID, 'User account updated');

    ELSIF DELETING THEN
        INSERT INTO AUDIT_LOGS
        (user_id, action_type, table_name, record_id, action_details)
        VALUES
        (:OLD.USER_ID, 'DELETE', 'APP_USERS',
         :OLD.USER_ID, 'User account deleted');
    END IF;
END;
/

CREATE OR REPLACE TRIGGER TRG_AUDIT_OCCUPATION_SKILLS
AFTER INSERT OR UPDATE OR DELETE ON OCCUPATION_SKILLS
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO AUDIT_LOGS
        (action_type, table_name, record_id, action_details)
        VALUES
        ('INSERT', 'OCCUPATION_SKILLS',
         :NEW.OCCUPATION_SKILL_ID, 'Occupation skill added');

    ELSIF UPDATING THEN
        INSERT INTO AUDIT_LOGS
        (action_type, table_name, record_id, action_details)
        VALUES
        ('UPDATE', 'OCCUPATION_SKILLS',
         :NEW.OCCUPATION_SKILL_ID, 'Occupation skill updated');

    ELSIF DELETING THEN
        INSERT INTO AUDIT_LOGS
        (action_type, table_name, record_id, action_details)
        VALUES
        ('DELETE', 'OCCUPATION_SKILLS',
         :OLD.OCCUPATION_SKILL_ID, 'Occupation skill deleted');
    END IF;
END;
/
