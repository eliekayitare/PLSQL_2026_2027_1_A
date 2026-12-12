-- =====================================================================
-- Retail Sales and Inventory Control System
-- Script 06: table and column comments (the chatbot reads these to learn
-- what the data means). Run as RETAIL_APP in XEPDB1 .
-- =====================================================================

-- ---------- tables ----------
COMMENT ON TABLE country              IS 'Countries that customers buy from';
COMMENT ON TABLE category             IS 'Product categories (generated for this project from product descriptions)';
COMMENT ON TABLE supplier             IS 'Suppliers (generated for this project)';
COMMENT ON TABLE customer             IS 'Customers; customer_id 0 is the GUEST placeholder for sales with no customer id';
COMMENT ON TABLE product              IS 'One row per product (stock code) with current price and reorder level';
COMMENT ON TABLE stock_level          IS 'Current stock per product (generated for this project, updated by triggers)';
COMMENT ON TABLE invoice              IS 'One row per sales invoice (header)';
COMMENT ON TABLE invoice_line         IS 'One row per product on a sales invoice';
COMMENT ON TABLE return_item          IS 'Returned products; historical returns come from cancelled invoices in the dataset';
COMMENT ON TABLE purchase_order       IS 'Orders to suppliers; receiving an order adds stock';
COMMENT ON TABLE stock_movement       IS 'Ledger of stock changes since go-live (SALE, RETURN, DELIVERY, ADJUST); historical sales are not in it';
COMMENT ON TABLE reorder_alert        IS 'Alerts opened when stock falls below the reorder level';
COMMENT ON TABLE price_change_request IS 'Price changes above 20 percent waiting for or given manager approval';
COMMENT ON TABLE audit_log            IS 'Who changed what and when (old and new values)';
COMMENT ON TABLE rejected_rows        IS 'Rows of the source file rejected during loading, with the reason';
COMMENT ON TABLE load_report          IS 'One row per data load: rows read, loaded and rejected';

COMMENT ON COLUMN customer.is_guest             IS 'Y for the GUEST placeholder customer';
COMMENT ON COLUMN product.stock_code            IS 'Product code, for example 85123A';
COMMENT ON COLUMN product.unit_price            IS 'Current list price';
COMMENT ON COLUMN product.reorder_level         IS 'Reorder when stock falls below this quantity (10 percent of units sold, generated)';
COMMENT ON COLUMN stock_level.qty_on_hand       IS 'Units in stock now (generated for this project)';
COMMENT ON COLUMN invoice.invoice_date          IS 'Date and time of the sale';
COMMENT ON COLUMN invoice_line.line_total       IS 'quantity x unit_price: the sales value of the line';
COMMENT ON COLUMN return_item.data_source       IS 'HISTORICAL = from a cancelled invoice in the dataset, SYSTEM = recorded in the application';
COMMENT ON COLUMN return_item.status            IS 'PENDING (needs manager approval), APPROVED or REJECTED';
COMMENT ON COLUMN stock_movement.movement_type  IS 'SALE lowers stock; RETURN and DELIVERY raise it; ADJUST is a correction';
COMMENT ON COLUMN purchase_order.status         IS 'OPEN, RECEIVED or CANCELLED';
COMMENT ON COLUMN reorder_alert.status          IS 'OPEN while stock is below the reorder level, CLOSED when it recovers';
COMMENT ON COLUMN rejected_rows.reject_reason   IS 'Why the row was rejected, for example Duplicate row or Non-product code';

-- ---------- views (prefer these: they already hold the business logic) ----------
COMMENT ON TABLE v_product_stock      IS 'One row per product: current stock against reorder level; stock_status is LOW or OK';
COMMENT ON TABLE v_sales_detail       IS 'One row per sold product line, with country and category; no customer details';
COMMENT ON TABLE v_low_stock          IS 'Products whose stock is below the reorder level; shortfall = reorder_level - qty_on_hand';
COMMENT ON TABLE v_sales_by_month     IS 'Sales per month; month is text like 2011-11; December 2011 is incomplete (data ends 2011-12-09)';
COMMENT ON TABLE v_sales_by_weekday   IS 'Sales per day of the week; weekday_no 1 = Monday ... 7 = Sunday; there are no Saturday sales';
COMMENT ON TABLE v_top_products_month IS 'Top 10 products per month by sales value; month is text like 2011-11';
COMMENT ON TABLE v_revenue_by_country IS 'Sales per country with share of total in percent';
COMMENT ON TABLE v_top_customers      IS 'Top 20 registered customers by sales value (guest sales excluded)';
COMMENT ON TABLE v_return_rate        IS 'Return rate per product with at least 50 units sold; a few huge cancelled orders can inflate it, so check return_lines';
COMMENT ON TABLE v_slow_moving        IS 'Products with no sale in the 90 days before the end of the data (2011-12-09), or with no sales at all';
COMMENT ON TABLE v_sales_forecast     IS 'Monthly sales (ACTUAL) plus a straight-line trend and a 3-month FORECAST; ignores seasonality';
COMMENT ON TABLE v_stockout_forecast  IS 'Average daily sales over the last 90 days of the data, days of stock left and a suggested order for 30 days';

COMMENT ON COLUMN v_sales_by_month.revenue          IS 'Sales value of the month';
COMMENT ON COLUMN v_sales_by_month.complete_month   IS 'Y if the month is fully covered by the data, N otherwise';
COMMENT ON COLUMN v_sales_detail.guest_sale         IS 'Y if the sale has no customer id';
COMMENT ON COLUMN v_low_stock.shortfall             IS 'How many units below the reorder level';
COMMENT ON COLUMN v_return_rate.return_rate_pct     IS 'Returned units as a percent of sold units';
COMMENT ON COLUMN v_return_rate.return_lines        IS 'Number of return entries (1 or 2 means a single event, not a pattern)';
COMMENT ON COLUMN v_slow_moving.days_since_last_sale IS 'Days between the last sale and the end of the data; NULL if never sold in the period';
COMMENT ON COLUMN v_sales_forecast.kind             IS 'ACTUAL or FORECAST';
COMMENT ON COLUMN v_sales_forecast.trend_value      IS 'Straight-line trend value for the month';
COMMENT ON COLUMN v_sales_forecast.same_month_last_year IS 'Sales in the same month a year earlier, for comparison';
COMMENT ON COLUMN v_stockout_forecast.days_of_stock_left IS 'Current stock divided by average daily sales';
COMMENT ON COLUMN v_stockout_forecast.suggested_order_qty IS 'Units to order to cover 30 days of sales';

-- check: tables and views that now have a comment
SELECT table_type, COUNT(*) AS commented
FROM   user_tab_comments
WHERE  comments IS NOT NULL
GROUP  BY table_type;