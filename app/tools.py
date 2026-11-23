"""
tools.py - the functions Gemini is allowed to call.

  Data tools     read ONLY the views (fixed queries for the main questions, plus one free SELECT tool).
  Action tools   never change anything: they PREPARE a PL/SQL call to ACTIONS_PKG. It runs only after
                 the signed-in person clicks Confirm, and the PL/SQL business rules decide if it is allowed.

Every query that runs is recorded with its exact SQL, so it can be shown under the answer.
"""
import itertools
import re

import oracledb

import db

ALLOWED_VIEWS = {
    'v_product_names', 'v_trade_detail', 'v_yearly_trade', 'v_export_concentration',
    'v_import_replacement', 'v_import_suppliers', 'v_product_imports_by_year',
    'v_trade_by_continent', 'v_import_predictions', 'v_app_users', 'v_alert_thresholds',
    'v_alerts', 'v_priority_products', 'v_watchlists', 'v_change_history', 'dual'}
FORBIDDEN = re.compile(r'\b(insert|update|delete|merge|drop|alter|create|grant|revoke|truncate|'
                       r'begin|declare|execute|exec|commit|rollback|call|lock)\b', re.I)
LABEL_COLUMNS = ('product_name', 'supplier', 'partner_name', 'region')
ROWS_FOR_AI = 50        # the AI sees at most this many rows; the page shows up to db.MAX_ROWS
_ids = itertools.count(1)


def make_chart(cols, rows, chart_cols=None):
    """Chooses a simple chart for a result, or None. US$ columns are shown in millions.
    chart_cols picks which columns to draw; otherwise the first US$ (or %) columns are used."""
    if len(rows) < 2:
        return None
    usd = [c for c in (chart_cols or cols) if c.endswith('_usd') and isinstance(rows[0].get(c), (int, float))]
    pct = [c for c in (chart_cols or cols) if c.endswith('_pct') and isinstance(rows[0].get(c), (int, float))]
    measures, unit = (usd, 'US$ millions') if usd else (pct, '%')
    if not measures:
        return None

    def series(c):
        return [None if r[c] is None else (round(r[c] / 1e6, 1) if unit == 'US$ millions' else r[c])
                for r in rows]

    nice = lambda c: (c.replace('_usd', '').replace('_pct', ' %').replace('reexports', 're-exports')
                      .replace('_', ' ').capitalize())
    if 'trade_year' in cols and len(rows) >= 3:              # a trend over years -> line chart
        return {'type': 'line', 'unit': unit, 'labels': [r['trade_year'] for r in rows],
                'datasets': [{'label': nice(c), 'data': series(c)} for c in measures[:4]]}
    label = next((c for c in LABEL_COLUMNS if c in cols), None)
    if label and len(rows) <= 15:                            # a ranked list -> bar chart
        return {'type': 'bar', 'unit': unit,
                'labels': [str(r[label])[:40] for r in rows],
                'datasets': [{'label': nice(c), 'data': series(c)} for c in measures[:2]]}
    return None


class Toolbox:
    """The tools for one signed-in person. results and actions are filled during one chat turn."""

    def __init__(self, username, role_name):
        self.username, self.role_name = username, role_name
        self.results = []      # every query of this turn: title, sql, columns, rows, chart
        self.actions = {}      # prepared (not yet confirmed) PL/SQL calls, by id

    # ------------------------------------------------------------------ helpers
    def _query(self, title, sql, binds=None, chart_cols=None):
        try:
            cols, rows, shown_sql = db.select(sql, binds)
        except oracledb.DatabaseError as e:
            msg = str(e).splitlines()[0]
            self.results.append({'title': title, 'sql': db.runnable_sql(sql, binds or {}),
                                 'error': msg, 'columns': [], 'rows': [], 'chart': None})
            return {'error': msg}
        self.results.append({'title': title, 'sql': shown_sql, 'columns': cols, 'rows': rows,
                             'chart': make_chart(cols, rows, chart_cols)})
        reply = {'row_count': len(rows), 'rows': rows[:ROWS_FOR_AI]}
        if len(rows) > ROWS_FOR_AI:
            reply['note'] = f'Only the first {ROWS_FOR_AI} rows are shown to you.'
        return reply

    def _prepare(self, procedure, args, summary, out_name=None):
        def literal(a):
            if isinstance(a, str):
                return "'" + a.replace("'", "''") + "'"
            return str(int(a)) if isinstance(a, float) and a.is_integer() else str(a)
        args = [int(a) if isinstance(a, float) and a.is_integer() else a for a in args]
        shown = ', '.join(literal(a) for a in args)
        if out_name:
            shown += f', :{out_name}'
        action_id = next(_ids)
        self.actions[action_id] = {'id': action_id, 'procedure': procedure, 'args': args,
                                   'out': bool(out_name), 'summary': summary,
                                   'plsql': f'BEGIN actions_pkg.{procedure}({shown}); END;'}
        return {'status': 'prepared, NOT done yet',
                'tell_the_user': 'Nothing has changed yet. Click Confirm below to run it.'}

    # ------------------------------------------------------------------ the tools Gemini sees
    def functions(self):
        tb = self

        def find_product(name_or_code: str) -> dict:
            """Finds 4-digit HS product codes by part of a product name (e.g. 'coffee', 'rice') or by code.
            Use this first whenever the user names a product instead of giving its code."""
            return tb._query('Product search',
                "SELECT hs_code, product_name FROM v_product_names "
                "WHERE hs_code = :txt OR UPPER(product_name) LIKE '%' || UPPER(:txt) || '%' "
                "ORDER BY hs_code FETCH FIRST 15 ROWS ONLY", {'txt': name_or_code.strip()})

        def get_yearly_trade(start_year: int = 2014, end_year: int = 2025) -> dict:
            """Rwanda's total exports, re-exports, imports and trade balances (US$) per year, 2014-2025.
            Exports never include re-exports. Two balances: with re-exports, and exports only."""
            return tb._query('Yearly trade',
                "SELECT * FROM v_yearly_trade WHERE trade_year BETWEEN :start_year AND :end_year "
                "ORDER BY trade_year", {'start_year': start_year, 'end_year': end_year},
                chart_cols=['exports_usd', 'imports_usd', 'balance_exports_only_usd'])

        def get_export_concentration(start_year: int = 2014, end_year: int = 2025) -> dict:
            """How dependent exports are on a few products and buyer countries, per year: share of the
            top 5 products and top 5 partners (%), HHI index (above 2,500 = concentrated, 1,500-2,500 =
            moderate, below 1,500 = diversified), and the top product and top partner."""
            return tb._query('Export concentration',
                "SELECT trade_year, exports_usd, top5_products_pct, hhi_products, products_level, "
                "top_product_code, top_product_name, top_product_pct, top5_partners_pct, hhi_partners, "
                "partners_level, top_partner_name, top_partner_pct FROM v_export_concentration "
                "WHERE trade_year BETWEEN :start_year AND :end_year ORDER BY trade_year",
                {'start_year': start_year, 'end_year': end_year},
                chart_cols=['top5_products_pct', 'top5_partners_pct'])

        def get_top_products_or_partners(flow_code: str = 'X', start_year: int = 2025, end_year: int = 2025,
                                         by: str = 'product', top_n: int = 10) -> dict:
            """The biggest products or partner countries for one flow, with % share, summed over the years
            start_year to end_year (use the same year twice for one year; 2014 to 2025 for 'over the years').
            flow_code: 'X' exports, 'M' imports, 'RX' re-exports. by: 'product' or 'partner'."""
            flow, n = flow_code.upper(), max(1, min(top_n, 50))
            group = ('partner_name, partner_continent' if by.lower().startswith('partner')
                     else 'hs_code, product_name')
            years = str(start_year) if start_year == end_year else f'{start_year}-{end_year}'
            return tb._query(f'Top {by}s ({flow}, {years})',
                f"SELECT {group}, ROUND(SUM(trade_value_usd)) AS value_usd, "
                f"ROUND(RATIO_TO_REPORT(SUM(trade_value_usd)) OVER () * 100, 1) AS share_pct "
                f"FROM v_trade_detail WHERE flow_code = :flow AND trade_year BETWEEN :start_year AND :end_year "
                f"GROUP BY {group} ORDER BY value_usd DESC FETCH FIRST :top_n ROWS ONLY",
                {'flow': flow, 'start_year': start_year, 'end_year': end_year, 'top_n': n})

        def get_product_history(hs_code: str) -> dict:
            """Exports, re-exports and imports (US$) of one 4-digit product for every year 2014-2025."""
            return tb._query(f'History of product {hs_code}',
                "SELECT trade_year, product_name, "
                "ROUND(SUM(CASE WHEN flow_code = 'X' THEN trade_value_usd ELSE 0 END)) AS exports_usd, "
                "ROUND(SUM(CASE WHEN flow_code = 'RX' THEN trade_value_usd ELSE 0 END)) AS reexports_usd, "
                "ROUND(SUM(CASE WHEN flow_code = 'M' THEN trade_value_usd ELSE 0 END)) AS imports_usd "
                "FROM v_trade_detail WHERE hs_code = :hs_code "
                "GROUP BY trade_year, product_name ORDER BY trade_year", {'hs_code': hs_code.strip()},
                chart_cols=['exports_usd', 'imports_usd'])

        def get_import_replacement(year: int = 2025, top_n: int = 10) -> dict:
            """Products Rwanda imports that it also exports (import-replacement candidates) in one year,
            largest imports first. imports_to_exports above 1 means more is bought than sold."""
            return tb._query(f'Imported and also exported ({year})',
                "SELECT hs_code, product_name, imports_usd, exports_usd, imports_to_exports "
                "FROM v_import_replacement WHERE trade_year = :year "
                "ORDER BY imports_usd DESC FETCH FIRST :top_n ROWS ONLY",
                {'year': year, 'top_n': max(1, min(top_n, 50))})

        def get_import_suppliers(hs_code: str, year: int = 2025, top_n: int = 10) -> dict:
            """Countries that supply one product to Rwanda in one year, with US$ and % share.
            Only covers products Rwanda also exports."""
            return tb._query(f'Suppliers of {hs_code} ({year})',
                "SELECT supplier, supplier_continent, imports_usd, share_pct FROM v_import_suppliers "
                "WHERE hs_code = :hs_code AND trade_year = :year "
                "ORDER BY imports_usd DESC FETCH FIRST :top_n ROWS ONLY",
                {'hs_code': hs_code.strip(), 'year': year, 'top_n': max(1, min(top_n, 50))})

        def get_import_growth(start_year: int = 2020, end_year: int = 2024, top_n: int = 10,
                              only_products_rwanda_exports: bool = True, sort_by: str = 'usd') -> dict:
            """Products whose imports grew the most between two years. sort_by 'usd' (US$ change) or
            'pct' (% growth). By default only products Rwanda also exports."""
            only = "AND a.rwanda_exports_it = 'Y' " if only_products_rwanda_exports else ''
            order = 'growth_pct' if sort_by.lower().startswith('p') else 'change_usd'
            return tb._query(f'Import growth {start_year}-{end_year}',
                "SELECT a.hs_code, a.product_name, a.imports_usd AS imports_start_usd, "
                "b.imports_usd AS imports_end_usd, b.imports_usd - a.imports_usd AS change_usd, "
                "ROUND((b.imports_usd - a.imports_usd) / NULLIF(a.imports_usd, 0) * 100, 1) AS growth_pct "
                "FROM v_product_imports_by_year a JOIN v_product_imports_by_year b "
                "ON b.hs_code = a.hs_code AND b.trade_year = :end_year "
                f"WHERE a.trade_year = :start_year AND a.imports_usd > 0 {only}"
                f"ORDER BY {order} DESC NULLS LAST FETCH FIRST :top_n ROWS ONLY",
                {'start_year': start_year, 'end_year': end_year, 'top_n': max(1, min(top_n, 50))})

        def get_africa_share(flow_code: str = 'X', start_year: int = 2014, end_year: int = 2025) -> dict:
            """Trade with African countries compared with the rest of the world, per year (US$ and the
            % of the flow going to Africa). flow_code: 'X' exports, 'M' imports, 'RX' re-exports."""
            return tb._query(f'Africa vs rest of the world ({flow_code.upper()})',
                "SELECT trade_year, "
                "SUM(CASE WHEN region = 'Africa' THEN value_usd ELSE 0 END) AS africa_usd, "
                "SUM(CASE WHEN region <> 'Africa' THEN value_usd ELSE 0 END) AS rest_of_world_usd, "
                "SUM(CASE WHEN region = 'Africa' THEN share_of_flow_pct ELSE 0 END) AS africa_share_pct "
                "FROM v_trade_by_continent WHERE flow_code = :flow "
                "AND trade_year BETWEEN :start_year AND :end_year GROUP BY trade_year ORDER BY trade_year",
                {'flow': flow_code.upper(), 'start_year': start_year, 'end_year': end_year},
                chart_cols=['africa_share_pct'])

        def get_import_predictions(hs_code: str = '', only_highlighted: bool = False,
                                   only_warnings: bool = False, top_n: int = 10) -> dict:
            """2026 import predictions per product (made in PL/SQL by PREDICT_PKG with two methods:
            linear trend and average growth; the one with the smaller 2023-2025 test error is used).
            warning = 'Y' means more than 10% above 2025. highlighted = the 10 main products
            (largest 2025 imports, gold and petroleum oils left out)."""
            where = ["1 = 1"]
            binds = {'top_n': max(1, min(top_n, 50))}
            if hs_code.strip():
                where.append("hs_code = :hs_code")
                binds['hs_code'] = hs_code.strip()
            if only_highlighted:
                where.append("highlighted = 'Y'")
            if only_warnings:
                where.append("warning = 'Y'")
            return tb._query('Import predictions for 2026',
                "SELECT hs_code, product_name, last_actual_usd AS imports_2025_usd, "
                "predicted_usd AS predicted_2026_usd, change_pct, warning, best_method, "
                "linear_trend_usd, linear_trend_error_pct, avg_growth_usd, avg_growth_error_pct, "
                "COUNT(*) OVER () AS total_matching "
                f"FROM v_import_predictions WHERE {' AND '.join(where)} "
                "ORDER BY last_actual_usd DESC FETCH FIRST :top_n ROWS ONLY", binds,
                chart_cols=['imports_2025_usd', 'predicted_2026_usd'])

        def get_app_records(kind: str, top_n: int = 20) -> dict:
            """Records of the website itself. kind: 'thresholds', 'alerts', 'priorities', 'my_watchlist'
            (the signed-in user's products with their 2026 warnings), 'all_watchlists', 'users',
            or 'history' (who did what, newest first)."""
            n = max(1, min(top_n, 100))
            queries = {
                'thresholds': ("SELECT threshold_id, set_by, growth_pct, start_year, end_year, alert_count, "
                               "created_at FROM v_alert_thresholds ORDER BY threshold_id", {}),
                'alerts': ("SELECT threshold_id, hs_code, product_name, alert_type, start_year, end_year, "
                           "start_value_usd, end_value_usd, growth_pct, is_priority FROM v_alerts "
                           "ORDER BY end_value_usd - start_value_usd DESC FETCH FIRST :top_n ROWS ONLY",
                           {'top_n': n}),
                'priorities': ("SELECT hs_code, product_name, marked_by, decision_note, marked_at "
                               "FROM v_priority_products ORDER BY marked_at", {}),
                'my_watchlist': ("SELECT hs_code, product_name, imports_2025_usd, predicted_2026_usd, "
                                 "change_pct, warning FROM v_watchlists WHERE username = :username "
                                 "ORDER BY hs_code", {'username': tb.username}),
                'all_watchlists': ("SELECT username, hs_code, product_name, imports_2025_usd, "
                                   "predicted_2026_usd, change_pct, warning FROM v_watchlists "
                                   "ORDER BY username, hs_code", {}),
                'users': ("SELECT username, full_name, role_name, is_active FROM v_app_users "
                          "ORDER BY username", {}),
                'history': ("SELECT history_id, done_by, table_name, action, record_key, "
                            "NVL(new_value, old_value) AS details, changed_at FROM v_change_history "
                            "ORDER BY history_id DESC FETCH FIRST :top_n ROWS ONLY", {'top_n': n}),
            }
            key = kind.lower().strip()
            if key not in queries:
                return {'error': f'Unknown kind. Use one of: {", ".join(queries)}'}
            sql, binds = queries[key]
            return tb._query(f'Website records: {key}', sql, binds)

        def run_select_on_views(sql: str) -> dict:
            """Only for questions the other tools cannot answer. Runs ONE Oracle SELECT that you write,
            reading only these views: v_trade_detail (trade_year, flow_code, flow_name, partner_name,
            partner_continent, hs_code, product_name, hs_chapter, trade_value_usd, net_weight_kg, quantity,
            quantity_unit), v_yearly_trade, v_export_concentration, v_import_replacement, v_import_suppliers,
            v_product_imports_by_year, v_trade_by_continent, v_import_predictions, v_product_names,
            v_app_users, v_alert_thresholds, v_alerts, v_priority_products, v_watchlists, v_change_history.
            Use Oracle syntax (FETCH FIRST n ROWS ONLY, not LIMIT). flow_code: X, M or RX."""
            text = sql.strip().rstrip(';').strip()
            problem = None
            if ';' in text:
                problem = 'Only one statement is allowed.'
            elif not re.match(r'^(select|with)\b', text, re.I):
                problem = 'Only SELECT (or WITH ... SELECT) is allowed.'
            elif FORBIDDEN.search(text):
                problem = 'Only reading is allowed: the query contains a forbidden word.'
            else:
                ctes = {c.lower() for c in re.findall(r'(?:\bwith|,)\s*([a-z_]\w*)\s+as\s*\(', text, re.I)}
                used = {o.lower().split('.')[-1]
                        for o in re.findall(r'\b(?:from|join)\s+([a-z_][\w$#.]*)', text, re.I)}
                bad = used - ALLOWED_VIEWS - ctes
                if bad:
                    problem = f'Only the listed views can be read, not: {", ".join(sorted(bad))}.'
            if problem:
                tb.results.append({'title': 'Refused query', 'sql': text + ';', 'error': problem,
                                   'columns': [], 'rows': [], 'chart': None})
                return {'error': problem}
            return tb._query('Custom query on the views', text)

        # ---------------- action tools: they only PREPARE a PL/SQL call
        def prepare_set_threshold(growth_pct: float, start_year: int, end_year: int) -> dict:
            """Prepares a new alert threshold for the signed-in user: flag products Rwanda exports whose
            imports grew more than growth_pct % from start_year to end_year."""
            return tb._prepare('set_threshold', [tb.username, growth_pct, start_year, end_year],
                               f'Save a {growth_pct}% import-growth threshold for {start_year}-{end_year}',
                               out_name='threshold_id')

        def prepare_remove_threshold(threshold_id: int) -> dict:
            """Prepares removing one of the signed-in user's thresholds (its alerts are removed with it)."""
            return tb._prepare('remove_threshold', [tb.username, threshold_id],
                               f'Remove threshold {threshold_id} and its alerts')

        def prepare_mark_priority(hs_code: str, decision_note: str) -> dict:
            """Prepares marking a product (4-digit HS code) as a priority, with a decision note."""
            return tb._prepare('mark_priority', [tb.username, hs_code.strip(), decision_note],
                               f'Mark product {hs_code} as a priority')

        def prepare_remove_priority(hs_code: str) -> dict:
            """Prepares removing a product from the priority list."""
            return tb._prepare('remove_priority', [tb.username, hs_code.strip()],
                               f'Remove product {hs_code} from the priorities')

        def prepare_add_to_watchlist(hs_code: str) -> dict:
            """Prepares adding a product (4-digit HS code) to the signed-in user's watchlist."""
            return tb._prepare('add_to_watchlist', [tb.username, hs_code.strip()],
                               f'Add product {hs_code} to your watchlist')

        def prepare_remove_from_watchlist(hs_code: str) -> dict:
            """Prepares removing a product from the signed-in user's watchlist."""
            return tb._prepare('remove_from_watchlist', [tb.username, hs_code.strip()],
                               f'Remove product {hs_code} from your watchlist')

        def prepare_create_user(new_username: str, full_name: str, role_name: str) -> dict:
            """Prepares creating a user account. role_name: DATABASE_MANAGER, POLICYMAKER or
            LOCAL_MANUFACTURER."""
            return tb._prepare('create_user', [tb.username, new_username.strip().lower(), full_name,
                                               role_name.strip().upper()],
                               f'Create user {new_username} ({role_name})')

        def prepare_set_user_active(target_username: str, active: bool) -> dict:
            """Prepares activating (active=true) or deactivating (active=false) a user account."""
            flag = 'Y' if active else 'N'
            return tb._prepare('set_user_active', [tb.username, target_username.strip().lower(), flag],
                               f'{"Activate" if active else "Deactivate"} user {target_username}')

        return [find_product, get_yearly_trade, get_export_concentration, get_top_products_or_partners,
                get_product_history, get_import_replacement, get_import_suppliers, get_import_growth,
                get_africa_share, get_import_predictions, get_app_records, run_select_on_views,
                prepare_set_threshold, prepare_remove_threshold, prepare_mark_priority,
                prepare_remove_priority, prepare_add_to_watchlist, prepare_remove_from_watchlist,
                prepare_create_user, prepare_set_user_active]

    # ------------------------------------------------------------------ after the user clicks Confirm
    def confirm(self, action_id):
        """Runs a prepared action through ACTIONS_PKG. The PL/SQL rules decide; errors are shown as they are."""
        action = self.actions.pop(action_id, None)
        if action is None:
            return {'ok': False, 'message': 'This action was already done or cancelled.'}
        try:
            out = db.call_action(action['procedure'], action['args'], action['out'])
        except oracledb.DatabaseError as e:
            return {'ok': False, 'plsql': action['plsql'], 'message': str(e).splitlines()[0]}
        message = f"Done: {action['summary']}."
        if action['procedure'] == 'set_threshold':
            _, rows, _ = db.select("SELECT alert_count FROM v_alert_thresholds WHERE threshold_id = :id",
                                   {'id': out})
            message += f" Threshold {out} created {rows[0]['alert_count']} alerts."
        return {'ok': True, 'plsql': action['plsql'], 'message': message}

    def cancel(self, action_id):
        self.actions.pop(action_id, None)
