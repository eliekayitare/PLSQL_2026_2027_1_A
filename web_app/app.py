import json
import os
import re
import urllib.request
from flask import Flask, jsonify, render_template, request
import oracledb

app = Flask(__name__, template_folder="pages")

DB_USER = os.getenv("AGRIHUB_DB_USER", "agrihub_rw")
DB_PASS = os.getenv("AGRIHUB_DB_PASS", "AgriHub2026")
DB_DSN  = os.getenv("AGRIHUB_DB_DSN", "localhost:1521/XEPDB1")

OLLAMA_BASE  = os.getenv("OLLAMA_BASE", "http://localhost:11434")
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "llama3.2:3b")


def get_connection():
    return oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN)


def query_all(sql, params=None):
    with get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params or {})
            cols = [d[0].lower() for d in cur.description]
            rows = []
            for r in cur.fetchall():
                item = {}
                for idx, val in enumerate(r):
                    item[cols[idx]] = val.isoformat() if hasattr(val, "isoformat") else val
                rows.append(item)
            return rows


def humanize_code(val):
    if val is None:
        return "normal"
    return str(val).replace("_", " ").strip().lower()


def clean_reply_text(text):
    text = text.replace("#", " ").replace("_", " ")
    text = re.sub(r"\s{2,}", " ", text).strip()
    return text


def ollama_is_up():
    try:
        with urllib.request.urlopen(f"{OLLAMA_BASE}/api/tags", timeout=1.0) as resp:
            return resp.status == 200
    except Exception:
        return False


def ask_ollama(user_question, oracle_context):
    if not ollama_is_up():
        return ""
    prompt = (
        "You are AgriHub Rwanda Assistant. Answer ONLY the exact question asked—do not add unrequested tips, "
        "extra topics, or background lectures. Write 1 to 3 clear, natural conversational sentences like a helpful human. "
        "Never use hashtags, underscores, bullet points, markdown headings, or raw database codes. "
        "Use only the facts provided below and express money in RWF.\n\n"
        f"FACTS:\n{oracle_context}\n\n"
        f"QUESTION: {user_question}\nDIRECT ANSWER:"
    )
    body = json.dumps({
        "model": ollama_model,
        "prompt": prompt,
        "stream": False,
        "keep_alive": "10m",
        "options": {
            "num_predict": 120,
            "temperature": 0.2
        }
    }).encode("utf-8")
    req = urllib.request.Request(
        f"{OLLAMA_BASE}/api/generate",
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST"
    )
    with urllib.request.urlopen(req, timeout=25) as resp:
        data = json.loads(resp.read().decode("utf-8"))
        return clean_reply_text(data.get("response", ""))


@app.route("/")
def index():
    return render_template("index.html")


@app.route("/api/dashboard")
def dashboard_data():
    try:
        crop_summary = query_all("""
            SELECT province, district, crop_name_en, crop_name_rw,
                   harvest_entries, total_produced_kg, total_sold_kg,
                   total_stored_kg, total_loss_kg,
                   ROUND(avg_price_per_kg_rwf, 2) AS avg_price_per_kg_rwf,
                   ROUND(gross_sales_rwf, 2) AS gross_sales_rwf,
                   ROUND(avg_moisture_pct, 2) AS avg_moisture_pct,
                   high_moisture_lots
              FROM vw_crop_district_summary_rwf
             ORDER BY gross_sales_rwf DESC NULLS LAST
             FETCH FIRST 12 ROWS ONLY
        """)

        profits = query_all("""
            SELECT household_id, farmer_name, district, season_label,
                   ROUND(total_revenue_rwf, 2) AS total_revenue_rwf,
                   ROUND(total_expense_rwf, 2) AS total_expense_rwf,
                   ROUND(net_profit_rwf, 2) AS net_profit_rwf
              FROM vw_household_seasonal_profit_rwf
             ORDER BY net_profit_rwf DESC NULLS LAST
             FETCH FIRST 12 ROWS ONLY
        """)

        agronomy_risk = query_all("""
            SELECT plot_id, household_id, district, primary_crop_a,
                   latest_soil_ph, lime_applied, soil_status,
                   alert_severity, dry_spell_days, alert_message
              FROM (
                  SELECT r.plot_id, p.household_id, r.district, r.primary_crop_a,
                         r.latest_soil_ph, r.lime_applied, r.soil_status,
                         r.alert_severity, r.dry_spell_days, r.alert_message,
                         ROW_NUMBER() OVER (
                             PARTITION BY r.district
                             ORDER BY r.dry_spell_days DESC NULLS LAST, r.latest_soil_ph ASC NULLS LAST, r.plot_id
                         ) AS rn
                    FROM vw_plot_agronomy_climate_risk r
                    LEFT JOIN farm_plots p ON r.plot_id = p.plot_id
              )
             ORDER BY rn ASC, dry_spell_days DESC NULLS LAST, latest_soil_ph ASC NULLS LAST
             FETCH FIRST 15 ROWS ONLY
        """)

        irrigation = query_all("""
            SELECT plot_id, household_id, district, agro_zone, crop_name,
                   irrigation_practiced, irrigation_technique,
                   ROUND(rain_last_7d_mm, 1) AS rain_last_7d_mm,
                   ROUND(rain_last_14d_mm, 1) AS rain_last_14d_mm,
                   ROUND(et0_last_7d_mm, 1) AS et0_last_7d_mm,
                   ROUND(avg_max_temp_7d_c, 1) AS avg_max_temp_7d_c,
                   ROUND(water_deficit_7d_mm, 1) AS water_deficit_7d_mm,
                   predicted_action,
                   ROUND(recommended_water_mm, 1) AS recommended_water_mm
              FROM (
                  SELECT v.*,
                         ROW_NUMBER() OVER (
                             PARTITION BY v.district
                             ORDER BY v.recommended_water_mm DESC NULLS LAST, v.plot_id
                         ) AS rn
                    FROM vw_irrigation_forecast_advisory v
              )
             ORDER BY rn ASC, recommended_water_mm DESC NULLS LAST, district, plot_id
             FETCH FIRST 15 ROWS ONLY
        """)

        audit_logs = query_all("""
            SELECT log_id,
                   TO_CHAR(log_timestamp, 'YYYY-MM-DD HH24:MI:SS') AS log_timestamp,
                   actor_user_id, table_name, action_type, status,
                   SUBSTR(details, 1, 110) AS details
              FROM audit_log
             ORDER BY log_id DESC
             FETCH FIRST 12 ROWS ONLY
        """)

        kpis = query_all("""
            SELECT
                (SELECT COUNT(*) FROM farmers) AS total_farmers,
                (SELECT COUNT(*) FROM farm_plots) AS total_plots,
                (SELECT ROUND(NVL(SUM(net_profit_rwf), 0), 0) FROM vw_household_seasonal_profit_rwf) AS total_net_profit_rwf,
                (SELECT COUNT(*) FROM vw_plot_agronomy_climate_risk WHERE latest_soil_ph < 5.5 OR UPPER(NVL(soil_status, '')) LIKE '%ACID%') AS acidic_plots,
                (SELECT COUNT(*) FROM vw_irrigation_forecast_advisory WHERE UPPER(NVL(predicted_action, '')) LIKE '%IRRIGAT%') AS urgent_irrigation_plots,
                (SELECT COUNT(*) FROM audit_log WHERE UPPER(NVL(status, '')) = 'BLOCKED') AS blocked_violations
            FROM dual
        """)[0]

        # Build purely data-driven 7-day predictive forecast from live AGRIHUB_RW trends
        soil_map = {row["plot_id"]: row for row in agronomy_risk}
        base_plots = agronomy_risk if agronomy_risk else query_all("""
            SELECT p.plot_id, p.household_id, f.district, p.primary_crop_a,
                   6.0 AS latest_soil_ph, 'N' AS lime_applied, 0 AS dry_spell_days
              FROM farm_plots p
              LEFT JOIN farmers f ON p.household_id = f.household_id
             ORDER BY p.plot_id
             FETCH FIRST 15 ROWS ONLY
        """)
        source_rows = irrigation if irrigation else [
            {
                "plot_id": s.get("plot_id"),
                "district": s.get("district"),
                "crop_name": s.get("primary_crop_a") or "Crop",
                "rain_last_7d_mm": 4.0,
                "rain_last_14d_mm": 8.0,
                "et0_last_7d_mm": 24.0,
                "water_deficit_7d_mm": max(0.0, float(s.get("dry_spell_days") or 0) * 2.5)
            }
            for s in base_plots
        ]

        predictions = []
        for item in source_rows:
            pid = item["plot_id"]
            rain7 = float(item.get("rain_last_7d_mm") or 0)
            rain14 = float(item.get("rain_last_14d_mm") or rain7 * 2)
            # Blend recent 7-day rain (70%) and 14-day weekly average (30%) for next-7-day rain forecast
            expected_rain_7d = round((0.7 * rain7) + (0.3 * (rain14 / 2.0)), 1)

            et0_7 = float(item.get("et0_last_7d_mm") or 0)
            curr_def = float(item.get("water_deficit_7d_mm") or 0)
            if et0_7 <= 0:
                et0_7 = round(max(0.0, curr_def + rain7), 1)

            soil_info = soil_map.get(pid, {})
            ph = float(soil_info.get("latest_soil_ph") or 6.0)
            lime_done = str(soil_info.get("lime_applied") or "N").upper() in ("Y", "YES", "1", "TRUE")
            dry_days = int(soil_info.get("dry_spell_days") or 0)

            proj_deficit_next_7d = round(max(0.0, curr_def + et0_7 - expected_rain_7d), 1)
            proj_water_need_mm = round(proj_deficit_next_7d * 1.15, 1)

            if proj_deficit_next_7d >= 20 or dry_days >= 14 or (ph < 5.5 and not lime_done):
                risk_level = "HIGH"
            elif proj_deficit_next_7d >= 10 or dry_days >= 7 or ph < 5.8:
                risk_level = "MEDIUM"
            else:
                risk_level = "LOW"

            predictions.append({
                "plot_id": pid,
                "district": item.get("district"),
                "crop_name": item.get("crop_name"),
                "expected_rain_7d_mm": expected_rain_7d,
                "et0_next_7d_mm": et0_7,
                "proj_deficit_next_7d_mm": proj_deficit_next_7d,
                "proj_water_need_mm": proj_water_need_mm,
                "soil_ph": ph,
                "lime_applied": "Yes" if lime_done else "No",
                "risk_level": risk_level
            })

        # Load real smallholder households with their exact plots, soil pH, irrigation, and RWF profit
        farmer_profiles = query_all("""
            SELECT f.household_id,
                   COALESCE(pr.farmer_name, 'Household ' || f.household_id) AS farmer_name,
                   f.district,
                   NVL(ROUND(pr.net_profit_rwf, 0), 0) AS net_profit_rwf
              FROM farmers f
              LEFT JOIN vw_household_seasonal_profit_rwf pr ON f.household_id = pr.household_id
             WHERE EXISTS (SELECT 1 FROM farm_plots p WHERE p.household_id = f.household_id)
             ORDER BY NVL(pr.net_profit_rwf, 0) DESC, f.household_id
             FETCH FIRST 12 ROWS ONLY
        """)

        hh_ids = [fp["household_id"] for fp in farmer_profiles]
        farmer_plots_map = {hid: [] for hid in hh_ids}
        if hh_ids:
            in_clause = ",".join(str(int(h)) for h in hh_ids)
            hh_rows = query_all(f"""
                SELECT p.plot_id, p.household_id, f.district,
                       COALESCE(i.crop_name, p.primary_crop_a, 'Crop') AS crop_name,
                       ROUND(NVL(i.rain_last_7d_mm, 4.0), 1) AS rain_last_7d_mm,
                       ROUND(NVL(i.rain_last_14d_mm, 8.0), 1) AS rain_last_14d_mm,
                       ROUND(NVL(i.et0_last_7d_mm, 24.0), 1) AS et0_last_7d_mm,
                       ROUND(NVL(i.water_deficit_7d_mm, 0.0), 1) AS water_deficit_7d_mm,
                       ROUND(NVL(i.recommended_water_mm, 0.0), 1) AS recommended_water_mm,
                       NVL(r.latest_soil_ph, 6.0) AS latest_soil_ph,
                       NVL(r.lime_applied, 'N') AS lime_applied,
                       NVL(r.dry_spell_days, 0) AS dry_spell_days
                  FROM farm_plots p
                  JOIN farmers f ON p.household_id = f.household_id
                  LEFT JOIN vw_irrigation_forecast_advisory i ON p.plot_id = i.plot_id
                  LEFT JOIN vw_plot_agronomy_climate_risk r ON p.plot_id = r.plot_id
                 WHERE p.household_id IN ({in_clause})
                 ORDER BY p.household_id, p.plot_id
            """)
            for item in hh_rows:
                rain7 = float(item.get("rain_last_7d_mm") or 0)
                rain14 = float(item.get("rain_last_14d_mm") or rain7 * 2)
                expected_rain_7d = round((0.7 * rain7) + (0.3 * (rain14 / 2.0)), 1)
                et0_7 = float(item.get("et0_last_7d_mm") or 0)
                curr_def = float(item.get("water_deficit_7d_mm") or 0)
                if et0_7 <= 0:
                    et0_7 = round(max(0.0, curr_def + rain7), 1)
                ph = float(item.get("latest_soil_ph") or 6.0)
                lime_done = str(item.get("lime_applied") or "N").upper() in ("Y", "YES", "1", "TRUE")
                dry_days = int(item.get("dry_spell_days") or 0)
                proj_deficit_next_7d = round(max(0.0, curr_def + et0_7 - expected_rain_7d), 1)
                proj_water_need_mm = round(proj_deficit_next_7d * 1.15, 1)
                if proj_deficit_next_7d >= 20 or dry_days >= 14 or (ph < 5.5 and not lime_done):
                    risk_level = "HIGH"
                elif proj_deficit_next_7d >= 10 or dry_days >= 7 or ph < 5.8:
                    risk_level = "MEDIUM"
                else:
                    risk_level = "LOW"
                farmer_plots_map[item["household_id"]].append({
                    "plot_id": item["plot_id"],
                    "household_id": item["household_id"],
                    "district": item.get("district"),
                    "crop_name": item.get("crop_name"),
                    "rain_last_7d_mm": rain7,
                    "et0_last_7d_mm": et0_7,
                    "recommended_water_mm": float(item.get("recommended_water_mm") or proj_water_need_mm),
                    "expected_rain_7d_mm": expected_rain_7d,
                    "et0_next_7d_mm": et0_7,
                    "proj_deficit_next_7d_mm": proj_deficit_next_7d,
                    "proj_water_need_mm": proj_water_need_mm,
                    "soil_ph": ph,
                    "lime_applied": "Yes" if lime_done else "No",
                    "risk_level": risk_level
                })

        for fp in farmer_profiles:
            fp["plots"] = farmer_plots_map.get(fp["household_id"], [])

        # District profiles for Agronomist triage view
        district_profiles = query_all("""
            SELECT f.district,
                   COUNT(DISTINCT f.household_id) AS district_farmers,
                   COUNT(DISTINCT p.plot_id) AS district_plots,
                   NVL(ROUND(SUM(pr.net_profit_rwf), 0), 0) AS district_profit_rwf
              FROM farmers f
              LEFT JOIN farm_plots p ON f.household_id = p.household_id
              LEFT JOIN (
                  SELECT household_id, SUM(net_profit_rwf) AS net_profit_rwf
                    FROM vw_household_seasonal_profit_rwf
                   GROUP BY household_id
              ) pr ON f.household_id = pr.household_id
             WHERE f.district IS NOT NULL
             GROUP BY f.district
             ORDER BY f.district
        """)

        dist_rows = query_all("""
            SELECT p.plot_id, p.household_id, f.district,
                   COALESCE(i.crop_name, p.primary_crop_a, 'Crop') AS crop_name,
                   ROUND(NVL(i.rain_last_7d_mm, 4.0), 1) AS rain_last_7d_mm,
                   ROUND(NVL(i.rain_last_14d_mm, 8.0), 1) AS rain_last_14d_mm,
                   ROUND(NVL(i.et0_last_7d_mm, 24.0), 1) AS et0_last_7d_mm,
                   ROUND(NVL(i.water_deficit_7d_mm, 0.0), 1) AS water_deficit_7d_mm,
                   ROUND(NVL(i.recommended_water_mm, 0.0), 1) AS recommended_water_mm,
                   NVL(r.latest_soil_ph, 6.0) AS latest_soil_ph,
                   NVL(r.lime_applied, 'N') AS lime_applied,
                   NVL(r.dry_spell_days, 0) AS dry_spell_days
              FROM farm_plots p
              JOIN farmers f ON p.household_id = f.household_id
              LEFT JOIN vw_irrigation_forecast_advisory i ON p.plot_id = i.plot_id
              LEFT JOIN vw_plot_agronomy_climate_risk r ON p.plot_id = r.plot_id
             WHERE f.district IS NOT NULL
             ORDER BY f.district, NVL(i.recommended_water_mm, 0) DESC, NVL(r.latest_soil_ph, 6.0) ASC, p.plot_id
        """)

        dist_plots_map = {d["district"]: [] for d in district_profiles}
        for item in dist_rows:
            dname = item["district"]
            if dname not in dist_plots_map:
                continue
            rain7 = float(item.get("rain_last_7d_mm") or 0)
            rain14 = float(item.get("rain_last_14d_mm") or rain7 * 2)
            expected_rain_7d = round((0.7 * rain7) + (0.3 * (rain14 / 2.0)), 1)
            et0_7 = float(item.get("et0_last_7d_mm") or 0)
            curr_def = float(item.get("water_deficit_7d_mm") or 0)
            if et0_7 <= 0:
                et0_7 = round(max(0.0, curr_def + rain7), 1)
            ph = float(item.get("latest_soil_ph") or 6.0)
            lime_done = str(item.get("lime_applied") or "N").upper() in ("Y", "YES", "1", "TRUE")
            dry_days = int(item.get("dry_spell_days") or 0)
            proj_deficit_next_7d = round(max(0.0, curr_def + et0_7 - expected_rain_7d), 1)
            proj_water_need_mm = round(proj_deficit_next_7d * 1.15, 1)
            if proj_deficit_next_7d >= 20 or dry_days >= 14 or (ph < 5.5 and not lime_done):
                risk_level = "HIGH"
            elif proj_deficit_next_7d >= 10 or dry_days >= 7 or ph < 5.8:
                risk_level = "MEDIUM"
            else:
                risk_level = "LOW"
            dist_plots_map[dname].append({
                "plot_id": item["plot_id"],
                "household_id": item["household_id"],
                "district": dname,
                "crop_name": item.get("crop_name"),
                "rain_last_7d_mm": rain7,
                "et0_last_7d_mm": et0_7,
                "recommended_water_mm": float(item.get("recommended_water_mm") or proj_water_need_mm),
                "expected_rain_7d_mm": expected_rain_7d,
                "et0_next_7d_mm": et0_7,
                "proj_deficit_next_7d_mm": proj_deficit_next_7d,
                "proj_water_need_mm": proj_water_need_mm,
                "soil_ph": ph,
                "lime_applied": "Yes" if lime_done else "No",
                "risk_level": risk_level
            })

        rank_map = {"HIGH": 0, "MEDIUM": 1, "LOW": 2}
        for dp in district_profiles:
            dplots = sorted(
                dist_plots_map.get(dp["district"], []),
                key=lambda x: (rank_map.get(x["risk_level"], 9), -x["proj_water_need_mm"], x["soil_ph"])
            )
            dp["plots"] = dplots
            dp["acidic_count"] = sum(1 for x in dplots if x["soil_ph"] < 5.5)
            dp["irrigation_count"] = sum(1 for x in dplots if x["proj_water_need_mm"] > 0)

        return jsonify({
            "ok": True,
            "kpis": kpis,
            "crop_summary": crop_summary,
            "profits": profits,
            "agronomy_risk": agronomy_risk,
            "irrigation": irrigation,
            "predictions": predictions,
            "audit_logs": audit_logs,
            "farmer_profiles": farmer_profiles,
            "district_profiles": district_profiles
        })
    except Exception as exc:
        return jsonify({"ok": False, "error": str(exc)}), 500


@app.route("/api/evaluate-dry-spell", methods=["POST"])
def evaluate_dry_spell():
    try:
        with get_connection() as conn:
            with conn.cursor() as cur:
                alerts_created = cur.var(int)
                cur.execute("""
                    DECLARE
                        v_ref_date DATE;
                    BEGIN
                        SELECT MAX(obs_date) INTO v_ref_date FROM weather_observations;
                        agrihub_climate_pkg.pr_evaluate_dry_spell(
                            p_ref_date         => NVL(v_ref_date, TRUNC(SYSDATE)),
                            p_window_days      => 14,
                            p_dry_threshold_mm => 2.0,
                            p_alerts_created   => :alerts_created
                        );
                        COMMIT;
                    END;
                """, {"alerts_created": alerts_created})
                return jsonify({"ok": True, "alerts_created": alerts_created.getvalue()})
    except Exception as exc:
        return jsonify({"ok": False, "error": str(exc)}), 500


@app.route("/api/chat", methods=["POST"])
def api_chat():
    ollama_url = globals().get("OLLAMA_URL") or os.environ.get("OLLAMA_URL", "http://localhost:11434")
    ollama_model = globals().get("OLLAMA_MODEL") or os.environ.get("OLLAMA_MODEL", "llama3.2:3b")
    payload = request.get_json(silent=True) or {}
    user_msg = (payload.get("message") or "").strip()
    history = payload.get("history") or []
    active_hh = payload.get("household_id")
    active_district = (payload.get("district") or "").strip()
    if not user_msg:
        return jsonify({"ok": False, "reply": "Please type a question."}), 400

    kpis = {}
    plots_context = []
    profits_context = []

    try:
        kpis = query_one("""
            SELECT (SELECT COUNT(*) FROM farmers) AS farmers,
                   (SELECT COUNT(*) FROM farm_plots) AS plots,
                   (SELECT NVL(ROUND(SUM(net_profit_rwf), 0), 0) FROM vw_household_seasonal_profit_rwf) AS total_profit_rwf,
                   (SELECT COUNT(*) FROM vw_plot_agronomy_climate_risk WHERE latest_soil_ph < 5.5) AS acidic_plots,
                   (SELECT COUNT(*) FROM vw_irrigation_forecast_advisory WHERE recommended_water_mm > 0) AS irrigation_plots
              FROM dual
        """) or {}

        if active_hh:
            plots_context = query_all("""
                SELECT p.plot_id, f.district, p.primary_crop_a,
                       r.latest_soil_ph, r.dry_spell_days,
                       i.rain_last_7d_mm, i.recommended_water_mm
                  FROM farm_plots p
                  LEFT JOIN farmers f ON p.household_id = f.household_id
                  LEFT JOIN vw_plot_agronomy_climate_risk r ON p.plot_id = r.plot_id
                  LEFT JOIN vw_irrigation_forecast_advisory i ON p.plot_id = i.plot_id
                 WHERE p.household_id = :hh
                 ORDER BY p.plot_id
            """, {"hh": int(active_hh)})
            profits_context = query_all("""
                SELECT household_id, district, net_profit_rwf
                  FROM vw_household_seasonal_profit_rwf
                 WHERE household_id = :hh
            """, {"hh": int(active_hh)})
        elif active_district:
            plots_context = query_all("""
                SELECT p.plot_id, f.district, p.primary_crop_a,
                       r.latest_soil_ph, r.dry_spell_days,
                       i.rain_last_7d_mm, i.recommended_water_mm
                  FROM farm_plots p
                  JOIN farmers f ON p.household_id = f.household_id
                  LEFT JOIN vw_plot_agronomy_climate_risk r ON p.plot_id = r.plot_id
                  LEFT JOIN vw_irrigation_forecast_advisory i ON p.plot_id = i.plot_id
                 WHERE UPPER(f.district) = UPPER(:dist)
                 ORDER BY NVL(i.recommended_water_mm, 0) DESC, NVL(r.latest_soil_ph, 6.0) ASC
                 FETCH FIRST 5 ROWS ONLY
            """, {"dist": active_district})
            profits_context = query_all("""
                SELECT household_id, farmer_name, district, net_profit_rwf
                  FROM vw_household_seasonal_profit_rwf
                 WHERE UPPER(district) = UPPER(:dist)
                 ORDER BY net_profit_rwf DESC NULLS LAST
                 FETCH FIRST 3 ROWS ONLY
            """, {"dist": active_district})
        else:
            plots_context = query_all("""
                SELECT p.plot_id, f.district, p.primary_crop_a,
                       r.latest_soil_ph, r.dry_spell_days,
                       i.rain_last_7d_mm, i.recommended_water_mm
                  FROM farm_plots p
                  LEFT JOIN farmers f ON p.household_id = f.household_id
                  LEFT JOIN vw_plot_agronomy_climate_risk r ON p.plot_id = r.plot_id
                  LEFT JOIN vw_irrigation_forecast_advisory i ON p.plot_id = i.plot_id
                 ORDER BY p.plot_id
                 FETCH FIRST 3 ROWS ONLY
            """)

        profits_context = query_all("""
            SELECT household_id, district, net_profit_rwf
              FROM vw_household_seasonal_profit_rwf
             ORDER BY net_profit_rwf DESC NULLS LAST
             FETCH FIRST 3 ROWS ONLY
        """)
    except Exception as db_exc:
        print("Chat DB context warning:", db_exc)

    system_prompt = (
        "You are the AgriHub Rwanda AI Agronomist supporting Rwandan smallholder farmers, extension officers, "
        "and administrators. Reply naturally, warmly, and concisely in plain text with no markdown asterisks or hashtags. "
        "Always express currency in RWF. "
        "STRICT SCOPE: You ONLY handle Rwandan agriculture and AgriHub Rwanda farm operations (farm plots, soil pH "
        "and liming, irrigation needs, rainfall and ET0 trends, grain moisture, dry spells, and household farm profits in RWF). "
        "If the user greets you, greet them naturally and ask how you can assist with their farm plots today. "
        "If the user asks about anything outside agriculture or AgriHub Rwanda (such as sports, celebrities, politics, "
        "coding, or general trivia), do NOT answer the unrelated question and do NOT dump database numbers—respond in "
        "one or two polite, natural sentences explaining that you were not designed for that topic, and clearly state "
        "what you are built to do: helping Rwandan farmers and extension teams monitor plot soil pH, irrigation schedules, "
        "dry-spell risks, harvest moisture, and seasonal farm profits in RWF.\n"
        f"KPIs: {json.dumps(kpis, default=str)}\n"
        f"Plots: {json.dumps(plots_context, default=str)}\n"
        f"Top Profits (RWF): {json.dumps(profits_context, default=str)}"
    )

    messages = [{"role": "system", "content": system_prompt}]
    for turn in history[-2:]:
        role = turn.get("role")
        content = (turn.get("content") or "").strip()
        if role in ("user", "assistant") and content:
            messages.append({"role": role, "content": content[:200]})
    messages.append({"role": "user", "content": user_msg})

    try:
        import urllib.request
        req_body = json.dumps({
            "model": ollama_model,
            "messages": messages,
            "stream": False,
            "keep_alive": "1h",
            "options": {"temperature": 0.4, "num_predict": 140}
        }).encode("utf-8")
        req = urllib.request.Request(
            f"{ollama_url}/api/chat",
            data=req_body,
            headers={"Content-Type": "application/json"},
            method="POST"
        )
        with urllib.request.urlopen(req, timeout=60) as r:
            resp_json = json.loads(r.read().decode("utf-8"))
        reply = (resp_json.get("message", {}).get("content") or "").strip()
        if not reply:
            reply = "I am ready to help with your AgriHub Rwanda plots."
        return jsonify({"ok": True, "reply": reply, "engine": f"Ollama ({ollama_model})"})
    except Exception as exc:
        return jsonify({
            "ok": False,
            "reply": f"Ollama ({ollama_model}) did not respond in time: {exc}",
            "engine": "Ollama error"
        }), 504

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
