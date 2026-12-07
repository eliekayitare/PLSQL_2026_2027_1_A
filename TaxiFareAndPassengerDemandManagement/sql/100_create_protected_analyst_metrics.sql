-- Protected access to the existing dashboard metrics.

CREATE OR REPLACE PACKAGE pkg_analyst_metrics
AUTHID DEFINER
AS
    FUNCTION get_total_revenue
        RETURN NUMBER;

    FUNCTION get_average_fare
        RETURN NUMBER;

    FUNCTION get_average_distance
        RETURN NUMBER;
END pkg_analyst_metrics;
/

SHOW ERRORS PACKAGE pkg_analyst_metrics


CREATE OR REPLACE PACKAGE BODY pkg_analyst_metrics
AS
    FUNCTION get_total_revenue
        RETURN NUMBER
    IS
    BEGIN
        prc_require_session_role('ANALYST');
        RETURN pkg_taxi_analytics.get_total_revenue();
    END get_total_revenue;


    FUNCTION get_average_fare
        RETURN NUMBER
    IS
    BEGIN
        prc_require_session_role('ANALYST');
        RETURN pkg_taxi_analytics.get_average_fare();
    END get_average_fare;


    FUNCTION get_average_distance
        RETURN NUMBER
    IS
    BEGIN
        prc_require_session_role('ANALYST');
        RETURN pkg_taxi_analytics.get_average_distance();
    END get_average_distance;
END pkg_analyst_metrics;
/

SHOW ERRORS PACKAGE BODY pkg_analyst_metrics