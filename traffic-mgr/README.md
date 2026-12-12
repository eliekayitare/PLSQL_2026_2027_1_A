# AI-Powered Web Traffic Management System
INSY 8311 PL/SQL Final Project · David Iyera (28055)

## What it does
Replays real NASA web-server traffic (1995) as database queries against real NYC taxi-trip data. Each request is routed to a replica database (an Oracle PDB). An in-database **Oracle Machine Learning (GLM)** model predicts upcoming load, and the system **automatically adds or removes replica PDBs** (1 to 4) to match it. A web dashboard lets you run experiments and watch the scaling live.

**Two experiments (both use the same traffic: 7 Aug 1995, 06:00–09:00, ~5,500 requests, at 80× speed ≈ 2¼ min):**
| Scenario | Routing | Scaling | Servers |
|---|---|---|---|
| Fixed | Round Robin | Static | 1 the whole run |
| AI-Assisted | Least Loaded | AI predictive | starts at 1, scales up and down automatically (max 4) |

## Solution in one picture
```
NASA log ─► TM_RUN.replay_loop ─► REQUEST_QUEUE ─► TM_ROUTER workers ─► replica PDBs (TM_REP1..4)
                                                                            ▲
TRAFFIC_5MIN ─► TM_AI (OML GLM) ─► SCALING_DECISION ─► TM_OPS.reconcile ────┘ clone / drop PDB
                                     (TRG_SCALING_GUARD)    (CDB root job, every 20 s)
```
All business logic (routing, scaling, access control, auditing) lives in PL/SQL packages and triggers. The Flask UI only calls them.
Access is **single-admin**: one account, `TM` (ADMIN), registered in `app_user`; every package entry point calls `check_access()`.

## First-time setup
**Needs:** Docker (4 CPU, 6 GB RAM), Python 3, `pip install duckdb requests oracledb flask flask-cors`, and [Ollama](https://ollama.com) with `ollama pull llama3.2` (for Ask AI)

```bash
cd traffic-mgr
bash docker/run.sh                 # 1. start Oracle 23ai Free (container tm-oracle)
python scripts/prep_data.py        # 2. download + clean datasets into ./data (mounted in the container)
```
3. Run the SQL scripts in order (SQLcl / SQL Developer / `sqlplus`):

| Script | Connect to | As |
|---|---|---|
| `00_root_setup.sql` | `localhost:1521/FREE` | SYS |
| `01_tables` → `02_config_seed` → `03_util` → `10_tm_data` → `11_tm_router` → `12_tm_ai` → `13_tm_run` → `20_triggers` → `30_jobs` | `localhost:1521/TM_PRIMARY` | TM |
| `40_root_tm_ops.sql` | `localhost:1521/FREE` | SYS |

4. Load data and train the model (as TM in TM_PRIMARY):
```sql
EXEC tm_data.load_all;
EXEC tm_data.build_traffic_buckets;
EXEC tm_ai.train_model; EXEC tm_ai.evaluate;
```
5. Start Ollama (`ollama serve`), then the dashboard: `bash ui/start.sh` and open **http://localhost:5050**.

## Using it
**Runs** → click a scenario card → **▶ Start Run**. Only one run is allowed at a time. Each run starts from 1 server; if replicas are still running from the last run, Start waits until the system has scaled back to 1. Status goes **RUNNING → PROCESSING → DONE**. **Stop** or **⟳ Reset System** cancels a run and returns the system to 1 server.

**Ask AI** (sidebar) is a chat with the local `llama3.2` model. Every question is sent with fixed instructions (answer only about this system, use only database facts) plus live database context. Mention a run ID, e.g. *"explain run 224"*, and that run's full details and scaling decisions are included.

## Codebase
```
traffic-mgr/
├── docker/run.sh          Oracle container
├── scripts/prep_data.py   dataset download & cleaning
├── sql/
│   ├── 00_root_setup      users, PDB, grants (CDB root)
│   ├── 01–03              tables, config, utilities (tm_param, tm_log, check_access)
│   ├── 10_tm_data         load / clean / bucket / archive
│   ├── 11_tm_router       routing, workers, failover
│   ├── 12_tm_ai           OML GLM train, evaluate, predict, decide
│   ├── 13_tm_run          runs, replay, stop/force-stop, report
│   ├── 20_triggers        timing, audit, scaling guard, config guard
│   ├── 30_jobs            scheduler jobs (workers, scaler, health)
│   ├── 40_root_tm_ops     clone/drop replica PDBs + reconcile job
│   └── 90_demo / 99_reset
└── ui/                    Flask API (server.py) + dashboard (static/index.html)
```

## Datasets
- NASA Kennedy Space Center HTTP logs, Jul–Aug 1995: https://ita.ee.lbl.gov/html/contrib/NASA-HTTP.html
- NYC TLC Yellow Taxi trip records: https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page
- NYC Taxi Zone lookup: https://d37ci6vzurychx.cloudfront.net/misc/taxi_zone_lookup.csv
