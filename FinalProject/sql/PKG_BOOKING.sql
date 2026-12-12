--------------------------------------------------------
--  DDL for Package PKG_BOOKING
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "STUDENT_SUPPORT"."PKG_BOOKING" AS
  PROCEDURE create_slot(p_actor NUMBER, p_start TIMESTAMP, p_end TIMESTAMP,
                        p_slot_id OUT NUMBER);
  PROCEDURE book_appointment(p_actor NUMBER, p_slot_id NUMBER, p_service_id NUMBER,
                             p_notes VARCHAR2, p_appointment_id OUT NUMBER);
  PROCEDURE cancel_appointment(p_actor NUMBER, p_appointment_id NUMBER, p_reason VARCHAR2);
  PROCEDURE mark_appointment(p_actor NUMBER, p_appointment_id NUMBER, p_status VARCHAR2);
END pkg_booking;
