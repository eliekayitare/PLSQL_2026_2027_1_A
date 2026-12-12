"""
Traffic Manager UI — Flask backend
Connects to Oracle 23ai Free (TM schema / TM_PRIMARY PDB) via thin oracledb driver.
Run:  python3 server.py
Opens: http://localhost:5050
"""
from flask import Flask, jsonify, request, send_from_directory
from flask_cors import CORS
import oracledb
import os, json, traceback, threading, time

app = Flask(__name__, static_folder="static", static_url_path="")
CORS(app)

DSN  = "localhost:1521/TM_PRIMARY"
USER = "TM"
PWD  = "ChangeMe_123"

# CDB root connection (for tm_ops.reconcile)
CDB_DSN  = "localhost:1521/FREE"
CDB_USER = "C##TM_OPS"
CDB_PWD  = "ChangeMe_123"


def query(sql, params=None, one=False):
    with oracledb.connect(user=USER, password=PWD, dsn=DSN) as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params or [])
            cols = [d[0].lower() for d in cur.description]
            rows = cur.fetchall()
            if one:
                return dict(zip(cols, rows[0])) if rows else {}
            return [dict(zip(cols, r)) for r in rows]


def exec_plsql(block, params=None):
    with oracledb.connect(user=USER, password=PWD, dsn=DSN) as conn:
        with conn.cursor() as cur:
            cur.execute(block, params or [])
            conn.commit()


# ── serve SPA ─────────────────────────────────────────────────────────────────
@app.route("/")
def index():
    return send_from_directory("static", "index.html")


# ── dashboard KPIs ────────────────────────────────────────────────────────────
@app.route("/api/stats")
def stats():
    rows = query("""
        SELECT 'requests'  AS k, COUNT(*) AS v FROM request_log UNION ALL
        SELECT 'trips',           COUNT(*) FROM trips_active    UNION ALL
        SELECT 'zones',           COUNT(*) FROM taxi_zone       UNION ALL
        SELECT 'buckets',         COUNT(*) FROM traffic_5min    UNION ALL
        SELECT 'runs',            COUNT(*) FROM run             UNION ALL
        SELECT 'decisions',       COUNT(*) FROM scaling_decision
    """)
    return jsonify({r["k"]: r["v"] for r in rows})


@app.route("/api/replicas")
def replicas():
    return jsonify(query("""
        SELECT pdb_name, status, workers,
               TO_CHAR(last_heartbeat,'HH24:MI:SS') AS heartbeat,
               TO_CHAR(down_since,'HH24:MI:SS')     AS down_since
        FROM   replica ORDER BY pdb_name
    """))


@app.route("/api/model_eval")
def model_eval():
    return jsonify(query("""
        SELECT algorithm, mae, rmse,
               TO_CHAR(eval_at,'YYYY-MM-DD HH24:MI:SS') AS eval_at
        FROM   model_eval ORDER BY mae
    """))


# ── runs ──────────────────────────────────────────────────────────────────────
@app.route("/api/runs")
def runs():
    return jsonify(query("""
        SELECT r.run_id, r.routing_mode, r.scaling_mode, r.speed,
               TO_CHAR(r.started_at,'HH24:MI:SS') AS started,
               TO_CHAR(r.ended_at,'HH24:MI:SS')   AS ended,
               COUNT(q.req_id)                     AS total_req,
               SUM(CASE WHEN q.status='DONE'   THEN 1 ELSE 0 END) AS done,
               SUM(CASE WHEN q.status='QUEUED' THEN 1 ELSE 0 END) AS queued,
               SUM(CASE WHEN q.status='FAILED' THEN 1 ELSE 0 END) AS failed,
               ROUND(AVG(CASE WHEN q.service_ms > 0 THEN q.service_ms END),1) AS avg_svc_ms
        FROM   run r
        LEFT   JOIN request_queue q ON q.run_id = r.run_id
        GROUP  BY r.run_id, r.routing_mode, r.scaling_mode, r.speed,
                  r.started_at, r.ended_at
        ORDER  BY r.run_id DESC
    """))


@app.route("/api/runs/<int:run_id>")
def run_detail(run_id):
    info = query("""
        SELECT r.run_id, r.routing_mode, r.scaling_mode, r.speed,
               TO_CHAR(r.window_from,'DD-MON-YY HH24:MI') AS win_from,
               TO_CHAR(r.window_to,  'DD-MON-YY HH24:MI') AS win_to,
               TO_CHAR(r.started_at,'YYYY-MM-DD HH24:MI:SS') AS started,
               TO_CHAR(r.ended_at,'YYYY-MM-DD HH24:MI:SS')   AS ended,
               COUNT(q.req_id)   AS total_req,
               SUM(CASE WHEN q.status='DONE'   THEN 1 ELSE 0 END) AS done,
               SUM(CASE WHEN q.status='QUEUED' THEN 1 ELSE 0 END) AS queued,
               SUM(CASE WHEN q.status='FAILED' THEN 1 ELSE 0 END) AS failed,
               ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY q.wait_ms),0) AS p50_ms,
               ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY q.wait_ms),0) AS p95_ms,
               ROUND(AVG(CASE WHEN q.service_ms > 0 THEN q.service_ms END),2) AS avg_svc_ms
        FROM   run r
        LEFT   JOIN request_queue q ON q.run_id = r.run_id
        WHERE  r.run_id = :1
        GROUP  BY r.run_id, r.routing_mode, r.scaling_mode, r.speed,
                  r.window_from, r.window_to, r.started_at, r.ended_at
    """, [run_id], one=True)
    decisions = query("""
        SELECT TO_CHAR(decided_at,'HH24:MI:SS') AS ts,
               current_replicas, desired_replicas,
               ROUND(predicted_rpm,1) AS predicted_rpm, reason, scaling_mode
        FROM   scaling_decision WHERE run_id = :1 ORDER BY decided_at
    """, [run_id])
    replica_load = query("""
        SELECT rp.pdb_name,
               COUNT(q.req_id)  AS requests,
               ROUND(AVG(CASE WHEN q.service_ms>0 THEN q.service_ms END),1) AS avg_ms
        FROM   replica rp
               LEFT JOIN request_queue q ON rp.replica_id = q.replica_id
                                        AND q.run_id = :1 AND q.status = 'DONE'
        WHERE  rp.status = 'ACTIVE' OR q.req_id IS NOT NULL
        GROUP  BY rp.pdb_name
        ORDER  BY rp.pdb_name
    """, [run_id])
    return jsonify({"info": info, "decisions": decisions, "replica_load": replica_load})


def _reconciler_daemon():
    """Call sys.tm_ops.reconcile() every 20s indefinitely (replaces Oracle scheduler job)."""
    while True:
        time.sleep(20)
        try:
            with oracledb.connect(user=CDB_USER, password=CDB_PWD, dsn=CDB_DSN) as conn:
                with conn.cursor() as cur:
                    cur.execute("BEGIN sys.tm_ops.reconcile; END;")
                    conn.commit()
        except Exception:
            pass


def _scaler_thread(run_id):
    """Call tm_ai.decide() immediately, then every 15s while a non-STATIC run is active."""
    for i in range(40):  # max 10 minutes
        time.sleep(1 if i == 0 else 15)
        try:
            with oracledb.connect(user=USER, password=PWD, dsn=DSN) as conn:
                with conn.cursor() as cur:
                    cur.execute("SELECT ended_at FROM run WHERE run_id=:1", [run_id])
                    row = cur.fetchone()
                    if not row or row[0] is not None:
                        return  # run ended
                with conn.cursor() as cur:
                    cur.execute("BEGIN tm_ai.decide(:1); END;", [run_id])
                    conn.commit()
        except Exception:
            return


@app.route("/api/runs/start", methods=["POST"])
def start_run():
    d = request.json
    try:
        busy = query("""
            SELECT COUNT(*) AS n FROM replica
            WHERE  status IN ('PROVISIONING','DRAINING')
               OR (status = 'ACTIVE' AND pdb_name <> 'TM_REP1')
        """, one=True)
        if busy.get("n", 0) > 0:
            exec_plsql("""
                INSERT INTO scaling_decision
                  (run_id, decided_at, current_replicas, desired_replicas, reason)
                VALUES (NULL, SYSTIMESTAMP,
                  (SELECT COUNT(*) FROM replica WHERE status='ACTIVE'),
                  1, 'Return to baseline before new run')
            """)
            return jsonify({"error": "BASELINE: System is still scaling back to 1 server. Please try again shortly."}), 409
        with oracledb.connect(user=USER, password=PWD, dsn=DSN) as conn:
            with conn.cursor() as cur:
                out = cur.var(oracledb.NUMBER)
                cur.execute("""
                    BEGIN
                      :out := tm_run.start_run(:routing, :scaling,
                        TO_TIMESTAMP(:wfrom, 'YYYY-MM-DD HH24:MI:SS'),
                        TO_TIMESTAMP(:wto,   'YYYY-MM-DD HH24:MI:SS'),
                        :speed);
                    END;
                """, {
                    "out":     out,
                    "routing": d["routing"],
                    "scaling": d["scaling"],
                    "wfrom":   d["window_from"],
                    "wto":     d["window_to"],
                    "speed":   min(int(d.get("speed", 100)), 999),
                })
                conn.commit()
                run_id = int(out.getvalue())
        if d.get("scaling", "STATIC") == "STATIC":
            # Insert desired=1 so TM_RECONCILE scales back to baseline before run
            with oracledb.connect(user=USER, password=PWD, dsn=DSN) as conn:
                with conn.cursor() as cur:
                    cur.execute("""
                        INSERT INTO scaling_decision
                          (run_id, decided_at, current_replicas, desired_replicas, reason)
                        VALUES (NULL, SYSTIMESTAMP,
                          (SELECT COUNT(*) FROM replica WHERE status='ACTIVE'),
                          1, 'STATIC run: reset to 1 replica')
                    """)
                    conn.commit()
        else:
            threading.Thread(target=_scaler_thread, args=(run_id,), daemon=True).start()
        return jsonify({"run_id": run_id})
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/runs/<int:run_id>/stop", methods=["POST"])
def stop_run(run_id):
    try:
        exec_plsql("BEGIN tm_run.force_stop_run(:1); END;", [run_id])
        return jsonify({"ok": True})
    except Exception as e:
        return jsonify({"error": str(e)}), 500


@app.route("/api/reset", methods=["POST"])
def reset_system():
    """Stop all active runs (cleaning up QUEUED rows) and force scale to 1 replica."""
    try:
        with oracledb.connect(user=USER, password=PWD, dsn=DSN) as conn:
            with conn.cursor() as cur:
                # Stop every active run — stop_run now also FAILs QUEUED rows
                cur.execute("""
                    BEGIN
                      -- Force-stop active runs and any run still draining
                      FOR r IN (
                        SELECT DISTINCT run_id FROM (
                          SELECT run_id FROM run WHERE ended_at IS NULL
                          UNION
                          SELECT run_id FROM request_queue
                          WHERE status IN ('QUEUED','RUNNING')
                        )
                      ) LOOP
                        tm_run.force_stop_run(r.run_id);
                      END LOOP;
                    END;
                """)
                # Belt-and-suspenders: fail orphaned rows from already-ended runs
                cur.execute("""
                    UPDATE request_queue SET status = 'FAILED'
                    WHERE  status IN ('QUEUED','RUNNING')
                    AND    run_id IN (SELECT run_id FROM run WHERE ended_at IS NOT NULL)
                """)
                conn.commit()
        # Insert desired_replicas=1 so TM_RECONCILE scales back to baseline
        with oracledb.connect(user=USER, password=PWD, dsn=DSN) as conn:
            with conn.cursor() as cur:
                cur.execute("""
                    INSERT INTO scaling_decision
                      (run_id, decided_at, current_replicas, desired_replicas, reason)
                    VALUES (NULL, SYSTIMESTAMP,
                      (SELECT COUNT(*) FROM replica WHERE status='ACTIVE'),
                      1, 'Manual reset: scale to 1 replica')
                """)
                conn.commit()
        return jsonify({"ok": True})
    except Exception as e:
        return jsonify({"error": str(e)}), 500


# ── analytics ─────────────────────────────────────────────────────────────────
@app.route("/api/traffic/hourly")
def traffic_hourly():
    return jsonify(query("""
        SELECT EXTRACT(HOUR FROM bucket_ts) AS hour_of_day,
               ROUND(AVG(req_count),1)      AS avg_req
        FROM   traffic_5min
        WHERE  CAST(bucket_ts AS DATE) BETWEEN DATE '1995-08-04' AND DATE '1995-08-31'
          AND  is_gap = 0
        GROUP  BY EXTRACT(HOUR FROM bucket_ts)
        ORDER  BY hour_of_day
    """))


@app.route("/api/zones/top")
def zones_top():
    limit = int(request.args.get("n", 15))
    return jsonify(query("""
        SELECT * FROM (
            SELECT zone_name, borough, trip_count, ROUND(avg_fare,2) AS avg_fare
            FROM   v_zone_stats
            WHERE  trip_count > 0
            ORDER  BY trip_count DESC
        ) WHERE ROWNUM <= :1
    """, [limit]))


@app.route("/api/revenue/borough")
def revenue_borough():
    return jsonify(query("""
        SELECT z.borough,
               COUNT(t.trip_id)        AS trips,
               ROUND(SUM(t.total),0)   AS revenue,
               ROUND(AVG(t.fare),2)    AS avg_fare
        FROM   trips_active t JOIN taxi_zone z ON z.zone_id = t.pu_zone
        GROUP  BY z.borough
        ORDER  BY revenue DESC
    """))


@app.route("/api/errors/hourly")
def errors_hourly():
    return jsonify(query("""
        SELECT EXTRACT(HOUR FROM req_ts) AS hour_of_day,
               COUNT(*) AS total,
               SUM(CASE WHEN status >= 400 THEN 1 ELSE 0 END) AS errors,
               ROUND(SUM(CASE WHEN status >= 400 THEN 1 ELSE 0 END)*100.0/COUNT(*),2) AS error_pct
        FROM   request_log
        GROUP  BY EXTRACT(HOUR FROM req_ts)
        ORDER  BY hour_of_day
    """))


@app.route("/api/latency/compare")
def latency_compare():
    return jsonify(query("""
        SELECT run_id, routing_mode, scaling_mode,
               total_req,
               ROUND(p50_ms/1000,1) AS p50_sec,
               ROUND(p95_ms/1000,1) AS p95_sec,
               over_500ms
        FROM   v_report_latency ORDER BY run_id
    """))


# ── system ────────────────────────────────────────────────────────────────────
@app.route("/api/jobs")
def jobs():
    return jsonify(query("""
        SELECT job_name, state, run_count,
               TO_CHAR(last_start_date,'HH24:MI:SS') AS last_run
        FROM   user_scheduler_jobs
        WHERE  job_name NOT LIKE 'TM_REPLAY%'
        ORDER  BY job_name
    """))


@app.route("/api/events")
def events():
    return jsonify(query("""
        SELECT source, message, log_level,
               TO_CHAR(logged_at,'HH24:MI:SS') AS ts
        FROM   event_log
        ORDER  BY logged_at DESC
        FETCH  FIRST 50 ROWS ONLY
    """))


@app.route("/api/predict")
def predict():
    rows = query("""
        SELECT
          ROUND(tm_ai.predict_rpm(SYSTIMESTAMP + INTERVAL '15' MINUTE),1) AS rpm_15,
          ROUND(tm_ai.predict_rpm(SYSTIMESTAMP + INTERVAL '30' MINUTE),1) AS rpm_30,
          ROUND(tm_ai.predict_rpm(SYSTIMESTAMP + INTERVAL '60' MINUTE),1) AS rpm_60,
          tm_ai.desired_replicas(
            tm_ai.predict_rpm(SYSTIMESTAMP + INTERVAL '15' MINUTE))       AS replicas
        FROM DUAL
    """, one=True)
    return jsonify(rows)


@app.route("/api/scaling_decisions")
def scaling_decisions():
    return jsonify(query("""
        SELECT sd.run_id, r.scaling_mode,
               TO_CHAR(sd.decided_at,'HH24:MI:SS') AS ts,
               sd.current_replicas, sd.desired_replicas,
               ROUND(sd.predicted_rpm,1) AS predicted_rpm,
               sd.reason
        FROM   scaling_decision sd JOIN run r ON r.run_id = sd.run_id
        ORDER  BY sd.decided_at DESC
    """))


@app.route("/api/load_report")
def load_report():
    rows = query("""
        SELECT 'NASA Request Log'   AS source, COUNT(*) AS loaded,
               TO_CHAR(MIN(req_ts),'YYYY-MM-DD') AS first_dt,
               TO_CHAR(MAX(req_ts),'YYYY-MM-DD') AS last_dt
        FROM   request_log
        UNION ALL
        SELECT 'NYC Taxi Trips', COUNT(*),
               TO_CHAR(MIN(pickup_ts),'YYYY-MM-DD'),
               TO_CHAR(MAX(pickup_ts),'YYYY-MM-DD')
        FROM   trips_active
        UNION ALL
        SELECT 'Taxi Zones', COUNT(*), NULL, NULL FROM taxi_zone
        UNION ALL
        SELECT 'Traffic 5-min Buckets', COUNT(*),
               TO_CHAR(MIN(bucket_ts),'YYYY-MM-DD'),
               TO_CHAR(MAX(bucket_ts),'YYYY-MM-DD')
        FROM   traffic_5min
    """)
    try:
        rejected = query("""
            SELECT source_table, reason, COUNT(*) AS cnt
            FROM   load_rejection
            GROUP  BY source_table, reason
            ORDER  BY cnt DESC
            FETCH  FIRST 10 ROWS ONLY
        """)
    except Exception:
        rejected = []
    return jsonify({"loaded": rows, "rejected": rejected})


OLLAMA_URL   = os.environ.get("OLLAMA_URL", "http://localhost:11434/api/chat")
OLLAMA_MODEL = os.environ.get("OLLAMA_MODEL", "llama3.2:latest")

ASSISTANT_INSTRUCTIONS = """You are the built-in assistant of the "AI-Powered Web Traffic Management System",
an Oracle 23ai PL/SQL project. It replays real NASA 1995 web-server traffic as database queries over NYC taxi-trip
data, routes each request to replica databases (Oracle PDBs TM_REP1..TM_REP4), and uses an Oracle Machine Learning
GLM model to predict load and automatically add or remove replicas (min 1, max 4).
Experiments ("runs") are either FIXED (STATIC scaling, 1 server the whole time) or AI-ASSISTED (AI scaling).

RULES:
1. Only answer questions about this system: its runs, replicas, scaling decisions, AI model, datasets,
   configuration, PL/SQL design and architecture. For anything else reply exactly:
   "I can only answer questions about the Traffic Management System and its data."
2. Use ONLY the facts in the DATABASE CONTEXT below. Never invent numbers, run IDs or events.
   If the context does not contain the answer, say so and suggest what the user can check in the dashboard.
3. When a run ID is mentioned, describe that run from its context: strategy, timing, requests done/failed,
   wait times, servers used and the AI scaling decisions it made.
4. "servers_that_served_requests" is how many servers actually handled work; "max_servers_ai_requested" is
   only what the AI asked for (new replicas take time to provision). Keep these two facts distinct.
5. Wait times are in milliseconds in the context; present them in seconds when over 1000 ms.
6. Be concise: short paragraphs or bullet points, plain language."""


def _fmt_rows(rows):
    return "\n".join("  " + ", ".join(f"{k}={v}" for k, v in r.items()) for r in rows) or "  (none)"


def _build_context(question):
    import re
    parts = []
    totals = query("""
        SELECT (SELECT COUNT(*) FROM request_log)  AS nasa_requests,
               (SELECT COUNT(*) FROM trips_active) AS taxi_trips,
               (SELECT COUNT(*) FROM taxi_zone)    AS zones,
               (SELECT COUNT(*) FROM run)          AS total_runs
        FROM DUAL""", one=True)
    parts.append("SYSTEM TOTALS:\n" + _fmt_rows([totals]))
    parts.append("CONFIGURATION:\n" + _fmt_rows(query(
        "SELECT name, num_value AS value FROM config WHERE num_value IS NOT NULL ORDER BY name")))
    parts.append("REPLICAS NOW:\n" + _fmt_rows(query(
        "SELECT pdb_name, status FROM replica ORDER BY pdb_name")))
    parts.append("AI MODEL EVALUATION (lower MAE is better):\n" + _fmt_rows(query(
        "SELECT algorithm, ROUND(mae,2) AS mae, ROUND(rmse,2) AS rmse FROM model_eval ORDER BY mae")))

    run_sql = """
        SELECT r.run_id,
               CASE r.scaling_mode WHEN 'STATIC' THEN 'FIXED' WHEN 'AI' THEN 'AI-ASSISTED' ELSE r.scaling_mode END AS strategy,
               r.routing_mode AS routing, r.speed,
               TO_CHAR(r.window_from,'YYYY-MM-DD HH24:MI') AS replay_from,
               TO_CHAR(r.window_to,'YYYY-MM-DD HH24:MI')   AS replay_to,
               TO_CHAR(r.started_at,'YYYY-MM-DD HH24:MI:SS') AS started,
               NVL(TO_CHAR(r.ended_at,'YYYY-MM-DD HH24:MI:SS'),'still running') AS ended,
               COUNT(q.req_id) AS total_requests,
               SUM(CASE WHEN q.status='DONE'   THEN 1 ELSE 0 END) AS done,
               SUM(CASE WHEN q.status='FAILED' THEN 1 ELSE 0 END) AS failed,
               SUM(CASE WHEN q.status IN ('QUEUED','RUNNING') THEN 1 ELSE 0 END) AS pending,
               ROUND(PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY q.wait_ms)) AS p50_wait_ms,
               ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY q.wait_ms)) AS p95_wait_ms,
               ROUND(AVG(CASE WHEN q.service_ms>0 THEN q.service_ms END)) AS avg_service_ms,
               COUNT(DISTINCT CASE WHEN q.status='DONE' THEN q.replica_id END) AS servers_that_served_requests,
               (SELECT MAX(desired_replicas) FROM scaling_decision sd WHERE sd.run_id=r.run_id) AS max_servers_ai_requested,
               (SELECT COUNT(*) FROM scaling_decision sd WHERE sd.run_id=r.run_id) AS scaling_decisions
        FROM   run r LEFT JOIN request_queue q ON q.run_id = r.run_id
        {where}
        GROUP  BY r.run_id, r.scaling_mode, r.routing_mode, r.speed, r.window_from, r.window_to, r.started_at, r.ended_at
        ORDER  BY r.run_id DESC"""
    recent = query("SELECT * FROM (" + run_sql.format(where="") + ") WHERE ROWNUM <= 8")
    parts.append("MOST RECENT RUNS (newest first):\n" + _fmt_rows(recent))

    ids = sorted({int(n) for n in re.findall(r"\b(\d{1,6})\b", question)})
    for rid in ids[:3]:
        info = query(run_sql.format(where="WHERE r.run_id = :1"), [rid])
        if not info:
            continue
        dec = query("""
            SELECT TO_CHAR(decided_at,'HH24:MI:SS') AS at, current_replicas AS from_servers,
                   desired_replicas AS to_servers, ROUND(predicted_rpm,1) AS predicted_req_per_min, reason
            FROM scaling_decision WHERE run_id = :1 ORDER BY decided_at""", [rid])
        load = query("""
            SELECT rp.pdb_name AS server, COUNT(*) AS requests_served,
                   ROUND(AVG(CASE WHEN q.service_ms>0 THEN q.service_ms END)) AS avg_service_ms
            FROM request_queue q JOIN replica rp ON rp.replica_id = q.replica_id
            WHERE q.run_id = :1 AND q.status='DONE' GROUP BY rp.pdb_name ORDER BY rp.pdb_name""", [rid])
        i0 = info[0]
        served = ", ".join(r["server"] for r in load) or "none"
        summary = (f"  SUMMARY: Run {rid} was a {i0['strategy']} run. {i0['done']} of {i0['total_requests']} requests "
                   f"completed, {i0['failed']} failed. It actually used {len(load)} server(s) to process requests "
                   f"({served}). The AI requested up to {i0['max_servers_ai_requested'] or 1} server(s); "
                   f"replicas requested late in the run may not have finished provisioning in time.\n")
        parts.append(f"DETAILS FOR RUN {rid}:\n" + summary + _fmt_rows(info)
                     + f"\n  Scaling decisions during run {rid}:\n" + _fmt_rows(dec)
                     + f"\n  Load per server in run {rid}:\n" + _fmt_rows(load))
    return "\n\n".join(parts)


@app.route("/api/ask", methods=["POST"])
def ask():
    import requests as http
    body = request.json or {}
    question = str(body.get("question", "")).strip()[:1000]
    if not question:
        return jsonify({"error": "No question provided"}), 400
    history = [m for m in body.get("history", [])[-6:]
               if m.get("role") in ("user", "assistant") and isinstance(m.get("content"), str)]
    try:
        context = _build_context(question)
    except Exception as e:
        return jsonify({"answer": f"Could not read the database: {str(e)[:150]}", "source": "error"})
    messages = ([{"role": "system", "content": ASSISTANT_INSTRUCTIONS + "\n\nDATABASE CONTEXT (live):\n" + context}]
                + [{"role": m["role"], "content": m["content"][:2000]} for m in history]
                + [{"role": "user", "content": question}])
    try:
        r = http.post(OLLAMA_URL, json={"model": OLLAMA_MODEL, "messages": messages, "stream": False, "keep_alive": "30m",
                                        "options": {"temperature": 0.2}}, timeout=180)
        r.raise_for_status()
        return jsonify({"answer": r.json()["message"]["content"].strip(), "source": OLLAMA_MODEL})
    except Exception as e:
        return jsonify({"answer": "The local AI model (Ollama) is not reachable. Start it with `ollama serve` "
                                  f"and make sure `{OLLAMA_MODEL}` is pulled. [{str(e)[:120]}]",
                        "source": "offline"})


@app.route("/api/config")
def config_values():
    try:
        rows = query("""
            SELECT name, num_value, str_value, description
            FROM   config
            WHERE  name IN ('CAPACITY_RPM','MAX_REPLICAS','HEADROOM',
                            'SCALE_DOWN_PATIENCE','MIN_REPLICAS','REPLAY_SPEED')
            ORDER  BY name
        """)
        return jsonify(rows)
    except Exception as e:
        return jsonify({"error": str(e)}), 500

@app.route("/api/config/update", methods=["POST"])
def update_config():
    d = request.json
    name = str(d.get("name",""))
    val  = float(d.get("value", 0))
    allowed = {"CAPACITY_RPM","MAX_REPLICAS","HEADROOM","SCALE_DOWN_PATIENCE","MIN_REPLICAS"}
    if name not in allowed:
        return jsonify({"error": "Config key not editable via UI."}), 400
    try:
        exec_plsql("UPDATE config SET num_value=:1 WHERE name=:2", [val, name])
        return jsonify({"ok": True, "name": name, "value": val})
    except Exception as e:
        return jsonify({"error": str(e)}), 500


if __name__ == "__main__":
    print("Traffic Manager UI → http://localhost:5050")
    app.run(host="0.0.0.0", port=5050, debug=False)
