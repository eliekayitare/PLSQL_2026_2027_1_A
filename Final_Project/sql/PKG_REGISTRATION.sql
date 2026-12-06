-- =======================================================
-- RSHMS REGISTRATION PACKAGE SPECFICATION
-- =======================================================

CREATE OR REPLACE PACKAGE PKG_REGISTRATION AS

    -- Registers a new staff member after verifying administrator access.
    PROCEDURE PR_REGISTER_STAFF(
        p_admin_id IN NUMBER,
        p_name IN VARCHAR2,
        p_email IN VARCHAR2,
        p_password IN VARCHAR2,
        p_role IN VARCHAR2,
        p_message OUT VARCHAR2
    );
    --

    --Register a new casualty

    --check if collision
    FUNCTION FN_CHECK_COLLISION(P_ID NUMBER,
        P_COLLISION_INDEX VARCHAR2) RETURN VARCHAR2;

    -- check casulaty exixtence
    FUNCTION FN_CHECK_CASUALTY(
        P_ID NUMBER,
        P_COLLISION_INDEX VARCHAR2,
        P_CASUALTY_REF NUMBER,
        P_VEHICLE_REF NUMBER) RETURN VARCHAR2;
    
    PROCEDURE PR_REGISTER_CASUALTY(
        P_ID NUMBER,
        P_COLLISION_INDEX IN VARCHAR2,
        P_CASUALTY_REF IN NUMBER,
        P_VEHICLE_REF IN NUMBER,
        P_CLASS IN NUMBER,
        P_SEVERITY IN NUMBER,
        P_SEX IN NUMBER,
        P_AGE IN NUMBER,
        P_PED_LOCATION IN NUMBER,
        P_PED_MOVEMENT IN NUMBER,
        P_ROAD_WORK IN NUMBER,
        P_MESSAGE OUT VARCHAR2
    );
    

   

END PKG_REGISTRATION;
/

-- =======================================================
-- RSHMS REGISTRATION PACKAGE BODY SPECFICATION
-- =======================================================

CREATE OR REPLACE PACKAGE BODY PKG_REGISTRATION AS

-- Registers a new staff member after verifying administrator access.
    PROCEDURE PR_REGISTER_STAFF(
        p_admin_id IN NUMBER,
        
        p_name IN VARCHAR2,
        p_email IN VARCHAR2,
        p_password IN VARCHAR2,
        p_role IN VARCHAR2,
        p_message OUT VARCHAR2
    ) AS
        v_message VARCHAR2(100);
    
    BEGIN
        v_message := PKG_USER_MANAGEMENT.FN_IS_ACTIVE_ADMIN(p_admin_id);

        IF v_message = 'OK' THEN
            
            INSERT INTO users(full_name, email, password, role)
            VALUES(p_name, p_email, p_password, p_role);

            p_message := 'New staff saved successfully!';

        ELSE
            p_message := v_message;
        END IF;
    END PR_REGISTER_STAFF;


    --Register new casulaty
    FUNCTION FN_CHECK_COLLISION(
        P_ID NUMBER,
        P_COLLISION_INDEX VARCHAR2) RETURN VARCHAR2 AS
        V_COUNT NUMBER;
        V_MESSAGE VARCHAR(200);
        BEGIN
        V_MESSAGE :=PKG_USER_MANAGEMENT.FN_IS_ACTIVE_ANALYST(P_ID);
        
        IF V_MESSAGE = 'OK' THEN
            SELECT COUNT(*) INTO V_COUNT FROM COLLISIONS WHERE COLLISION_INDEX = P_COLLISION_INDEX;

            IF V_COUNT > 0 THEN 
                RETURN 'OK';
            ELSE
                RETURN 'Collision does not exist';
            END IF;
        ELSE
            RETURN V_MESSAGE;
        END IF;
        END FN_CHECK_COLLISION;
    
    --check casualty existence
    FUNCTION  FN_CHECK_CASUALTY(
        P_ID NUMBER,
        P_COLLISION_INDEX VARCHAR2,
        P_CASUALTY_REF NUMBER,
        P_VEHICLE_REF NUMBER ) RETURN VARCHAR2 AS

        V_COUNT NUMBER;
        V_COUNT_FROM_VEHICLES NUMBER;
        V_MESSAGE VARCHAR(50);

        BEGIN

        V_MESSAGE := FN_CHECK_COLLISION(P_ID, P_COLLISION_INDEX);
        IF V_MESSAGE = 'OK' THEN
            SELECT COUNT(*) INTO V_COUNT FROM CASUALTIES WHERE COLLISION_INDEX = P_COLLISION_INDEX AND CASUALTY_REFERENCE=P_CASUALTY_REF;
            IF V_COUNT > 0 THEN 
                RETURN 'Casualty with that reference already exist!';
            ELSE
            SELECT COUNT(*) INTO V_COUNT_FROM_VEHICLES from VEHICLES WHERE COLLISION_INDEX = P_COLLISION_INDEX AND VEHICLE_REFERENCE = P_VEHICLE_REF;
                IF V_COUNT_FROM_VEHICLEs > 0 THEN
                    RETURN 'OK';
                ELSE
                    RETURN 'Vehicle reference does not belong to that collision';
                END IF;
            END IF;
            
            
        ELSE
            RETURN V_MESSAGE;
        END IF;
        END FN_CHECK_CASUALTY;
    
    --procedure to register 
    PROCEDURE PR_REGISTER_CASUALTY(
        P_ID IN NUMBER,
        P_COLLISION_INDEX IN VARCHAR2,
        P_CASUALTY_REF IN NUMBER,
        P_VEHICLE_REF IN NUMBER,
        P_CLASS IN NUMBER,
        P_SEVERITY IN NUMBER,
        P_SEX IN NUMBER,
        P_AGE IN NUMBER,
        P_PED_LOCATION IN NUMBER,
        P_PED_MOVEMENT IN NUMBER,
        P_ROAD_WORK IN NUMBER,
        P_MESSAGE OUT VARCHAR2
       
    ) AS
        V_MESSAGE VARCHAR2(250);
    BEGIN
         
        V_MESSAGE :=FN_CHECK_CASUALTY(P_ID,P_COLLISION_INDEX,P_CASUALTY_REF,P_VEHICLE_REF);
        IF V_MESSAGE = 'OK' THEN
           
            INSERT INTO CASUALTIES VALUES(
                P_COLLISION_INDEX,
                P_CASUALTY_REF ,
                P_VEHICLE_REF ,
                P_CLASS,
                P_SEX,
                P_AGE,
                P_SEVERITY,
                P_PED_LOCATION ,
                P_PED_MOVEMENT ,
                P_ROAD_WORK
            );
            V_MESSAGE :='Casualty saved successfuly!';
            P_MESSAGE :=V_MESSAGE;
        ELSE
            P_MESSAGE :=V_MESSAGE;
        END IF;
        

    END PR_REGISTER_CASUALTY;


END PKG_REGISTRATION;
/