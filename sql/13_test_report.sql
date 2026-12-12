-- 13_test_report.sql
-- tests report package
SET SERVEROUTPUT ON
EXEC report_pkg.print_summary;
EXEC report_pkg.print_top_commodities(5);
EXEC report_pkg.print_yearly_trend('Import');
EXEC report_pkg.print_yearly_trend('Bad');