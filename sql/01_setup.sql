-- purpose: to let oracle read the csv(file) from local disk(C:) named trade_data

CREATE OR REPLACE DIRECTORY trade_dir AS 'C:\trade_data';

GRANT READ, WRITE ON DIRECTORY trade_dir TO trade_app;


