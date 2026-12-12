-- ==========================================================
-- 11_more_products.sql : Extra demo products (safe to run again)
-- ==========================================================

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
SELECT 'Wireless mouse', 45.90, 20 FROM dual
WHERE NOT EXISTS (SELECT 1 FROM web_catalog WHERE product_name = 'Wireless mouse');

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
SELECT 'Compact keyboard', 99.90, 10 FROM dual
WHERE NOT EXISTS (SELECT 1 FROM web_catalog WHERE product_name = 'Compact keyboard');

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
SELECT 'USB-C charger', 39.90, 25 FROM dual
WHERE NOT EXISTS (SELECT 1 FROM web_catalog WHERE product_name = 'USB-C charger');

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
SELECT 'Notebook set', 24.90, 30 FROM dual
WHERE NOT EXISTS (SELECT 1 FROM web_catalog WHERE product_name = 'Notebook set');

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
SELECT 'Canvas backpack', 119.90, 7 FROM dual
WHERE NOT EXISTS (SELECT 1 FROM web_catalog WHERE product_name = 'Canvas backpack');

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
SELECT 'Insulated water bottle', 49.90, 15 FROM dual
WHERE NOT EXISTS (SELECT 1 FROM web_catalog WHERE product_name = 'Insulated water bottle');

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
SELECT 'Phone stand', 19.90, 18 FROM dual
WHERE NOT EXISTS (SELECT 1 FROM web_catalog WHERE product_name = 'Phone stand');

COMMIT;
