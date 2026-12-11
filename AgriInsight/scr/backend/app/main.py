"""AgriInsight Rwanda API (FastAPI).

Run:     python -m uvicorn app.main:app --reload
Website: http://127.0.0.1:8000/          (the AgriInsight dashboard)
Docs:    http://127.0.0.1:8000/docs      (interactive; use "Authorize" to log in)

The API connects to Oracle as AGRI_APP. For every request it acts for the
logged-in user (AGRI_SEC_PKG.SET_ACTOR), so the database applies that user's
role and records their name in the audit trail.
"""
import json
from contextlib import asynccontextmanager
from typing import Optional

import oracledb
from fastapi import Depends, FastAPI, HTTPException, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from . import chatbot
from .predictor import ModelNotReady, get_predictor
from .config import settings
from .db import AppDbError, Database, db as oracle_db
from .security import create_token, decode_token, hash_password, verify_password

if settings.demo_mode:
    from .demo_db import DemoDatabase
    active_db: Database = DemoDatabase()
else:
    active_db = oracle_db


def get_db() -> Database:
    return active_db


@asynccontextmanager
async def lifespan(app: FastAPI):
    active_db.open()
    yield
    active_db.close()


app = FastAPI(title="AgriInsight Rwanda API", version="1.1", lifespan=lifespan)
oauth2 = OAuth2PasswordBearer(tokenUrl="/auth/token")

# The website is served by this same server (below), so CORS is only needed when the
# pages are opened from another address, for example VS Code Live Server on port 5500.
app.add_middleware(CORSMiddleware, allow_origins=settings.cors_origins, allow_credentials=False,
                   allow_methods=["*"], allow_headers=["*"])

# ----------------------------------------------------------------- errors
STATUS_FOR_CODE = {
    20100: status.HTTP_401_UNAUTHORIZED,      # unknown or inactive user
    20101: status.HTTP_403_FORBIDDEN,         # access denied (role)
    20103: status.HTTP_409_CONFLICT,          # username / e-mail taken
    20201: status.HTTP_409_CONFLICT,          # duplicate record
    20105: status.HTTP_404_NOT_FOUND, 20208: status.HTTP_404_NOT_FOUND, 20209: status.HTTP_404_NOT_FOUND,
    20216: status.HTTP_404_NOT_FOUND, 20218: status.HTTP_404_NOT_FOUND, 20403: status.HTTP_404_NOT_FOUND,
    20405: status.HTTP_409_CONFLICT,          # no active model version
}


# Oracle could not be reached or refused the AGRI_APP login: a server problem, not the user's
CONNECTION_ERRORS = {
    28000: "The Oracle account AGRI_APP is locked. Unlock it as SYSTEM and check DB_PASSWORD in .env.",
    1017: "Oracle refused the AGRI_APP password. Check DB_PASSWORD in .env.",
    28001: "The AGRI_APP password has expired. Set a new one as SYSTEM.",
    12541: "Oracle is not listening on DB_DSN. Is the database running?",
    12514: "Oracle does not know the service in DB_DSN (expected XEPDB1).",
    0: "The database is not available.",
}


@app.exception_handler(AppDbError)
async def db_error_handler(request: Request, exc: AppDbError):
    if exc.code in CONNECTION_ERRORS:
        return JSONResponse(status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                            content={"detail": CONNECTION_ERRORS[exc.code], "oracle_error": exc.code})
    if exc.code in STATUS_FOR_CODE:
        code = STATUS_FOR_CODE[exc.code]
    elif 20000 <= exc.code <= 20999:
        code = status.HTTP_400_BAD_REQUEST     # business rule violated
    else:
        code = status.HTTP_500_INTERNAL_SERVER_ERROR
    return JSONResponse(status_code=code, content={"detail": exc.message, "oracle_error": exc.code})


# ----------------------------------------------------------------- current user
class CurrentUser(BaseModel):
    username: str
    role: str


def current_user(token: str = Depends(oauth2)) -> CurrentUser:
    try:
        claims = decode_token(token)
    except Exception:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Your session has expired. Log in again.",
                            headers={"WWW-Authenticate": "Bearer"})
    return CurrentUser(username=claims["sub"], role=claims.get("role", ""))


ROLE_LEVEL = {"GENERAL_USER": 1, "DATA_OFFICER": 2, "ADMINISTRATOR": 3}


def require_role(user: CurrentUser, minimum: str) -> None:
    """Early check for endpoints that read a view directly. The packages check again in Oracle."""
    if ROLE_LEVEL.get(user.role, 0) < ROLE_LEVEL[minimum]:
        raise HTTPException(status.HTTP_403_FORBIDDEN, f"This needs the role {minimum}")


# ----------------------------------------------------------------- request bodies
class RegisterIn(BaseModel):
    username: str = Field(min_length=3, max_length=60)
    full_name: str = Field(min_length=2, max_length=150)
    email: Optional[str] = None
    password: str = Field(min_length=8)


class NewUserIn(RegisterIn):
    role: str = "GENERAL_USER"


class RoleIn(BaseModel):
    role: str


class ActiveIn(BaseModel):
    active: bool


class PasswordIn(BaseModel):
    password: str = Field(min_length=8)


class FarmerIn(BaseModel):
    full_name: str
    sex: str = Field(pattern="^[MF]$")
    district_id: int
    phone: Optional[str] = None
    age: Optional[int] = None


# ----------------------------------------------------------------- health and auth
@app.get("/health", tags=["system"])
def health(database: Database = Depends(get_db)):
    database.query(None, "SELECT 1 AS ok FROM dual")
    return {"status": "ok", "database": "reachable", "demo": settings.demo_mode}


@app.post("/auth/register", status_code=201, tags=["auth"])
def register(body: RegisterIn, database: Database = Depends(get_db)):
    """Self-registration. Every new account starts as GENERAL_USER."""
    (user_id,) = database.proc_with_out(
        None, "AGRI_SEC_PKG.REGISTER_USER",
        [body.username, body.full_name, body.email, hash_password(body.password)], [oracledb.DB_TYPE_NUMBER])
    return {"user_id": user_id, "username": body.username.lower(), "role": "GENERAL_USER"}


@app.post("/auth/token", tags=["auth"])
def login(form: OAuth2PasswordRequestForm = Depends(), database: Database = Depends(get_db)):
    """Log in with username and password (form fields). Returns a bearer token."""
    found = database.report(None, "AGRI_SEC_PKG.GET_LOGIN_INFO", [form.username])
    user = found[0] if found else None
    if not user or user["is_active"] != "Y" or not verify_password(form.password, user["password_hash"]):
        if user:
            database.proc(None, "AGRI_SEC_PKG.RECORD_LOGIN", [form.username, "N"])
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Wrong username or password, or account inactive")
    database.proc(None, "AGRI_SEC_PKG.RECORD_LOGIN", [form.username, "Y"])
    return {"access_token": create_token(user["username"], user["role_code"]), "token_type": "bearer",
            "role": user["role_code"], "full_name": user["full_name"]}


@app.get("/me", tags=["auth"])
def me(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    info = database.query(user.username,
                          "SELECT AGRI_SEC_PKG.CURRENT_ACTOR AS username, AGRI_SEC_PKG.ACTOR_ROLE AS role FROM dual")
    return info[0]


@app.put("/me/password", status_code=204, tags=["auth"])
def change_my_password(body: PasswordIn, user: CurrentUser = Depends(current_user),
                       database: Database = Depends(get_db)):
    database.proc(user.username, "AGRI_SEC_PKG.SET_PASSWORD_HASH", [user.username, hash_password(body.password)])


# ----------------------------------------------------------------- administration (ADMINISTRATOR)
@app.post("/admin/users", status_code=201, tags=["admin"])
def create_user(body: NewUserIn, user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    (user_id,) = database.proc_with_out(
        user.username, "AGRI_SEC_PKG.CREATE_USER",
        [body.username, body.full_name, body.email, hash_password(body.password), body.role.upper()],
        [oracledb.DB_TYPE_NUMBER])
    return {"user_id": user_id, "username": body.username.lower(), "role": body.role.upper()}


@app.put("/admin/users/{username}/role", status_code=204, tags=["admin"])
def change_role(username: str, body: RoleIn, user: CurrentUser = Depends(current_user),
                database: Database = Depends(get_db)):
    database.proc(user.username, "AGRI_SEC_PKG.CHANGE_ROLE", [username, body.role.upper()])


@app.put("/admin/users/{username}/active", status_code=204, tags=["admin"])
def set_active(username: str, body: ActiveIn, user: CurrentUser = Depends(current_user),
               database: Database = Depends(get_db)):
    database.proc(user.username, "AGRI_SEC_PKG.SET_ACTIVE", [username, "Y" if body.active else "N"])


@app.put("/admin/users/{username}/password", status_code=204, tags=["admin"])
def reset_password(username: str, body: PasswordIn, user: CurrentUser = Depends(current_user),
                   database: Database = Depends(get_db)):
    database.proc(user.username, "AGRI_SEC_PKG.SET_PASSWORD_HASH", [username, hash_password(body.password)])


# ----------------------------------------------------------------- reference data (any logged-in user)
@app.get("/ref/crops", tags=["reference"])
def crops(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.query(user.username, "SELECT CROP_ID, CROP_NAME FROM CROP WHERE IS_ACTIVE = 'Y' ORDER BY CROP_NAME")


@app.get("/ref/districts", tags=["reference"])
def districts(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.query(user.username,
                          "SELECT d.DISTRICT_ID, d.DISTRICT_NAME, p.PROVINCE_NAME FROM DISTRICT d "
                          "JOIN PROVINCE p ON p.PROVINCE_ID = d.PROVINCE_ID ORDER BY d.DISTRICT_ID")


@app.get("/ref/seasons", tags=["reference"])
def seasons(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.query(user.username,
                          "SELECT SEASON_ID, SEASON_CODE, SEASON_NAME, START_DATE, END_DATE FROM AGRI_SEASON "
                          "ORDER BY START_DATE")


# ----------------------------------------------------------------- reports: the proposal's questions
@app.get("/reports/top-districts", tags=["reports"], summary="Q1 districts ranked by yield")
def top_districts(crop_id: int, season: str, top_n: int = 10,
                  user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.TOP_DISTRICTS_BY_YIELD", [crop_id, season, top_n])


@app.get("/reports/production-change", tags=["reports"], summary="Q2 production change between seasons")
def production_change(season_from: str, season_to: str, crop_id: Optional[int] = None,
                      user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.PRODUCTION_CHANGE", [season_from, season_to, crop_id])


@app.get("/reports/average-yield", tags=["reports"], summary="Q3 average yield of a crop")
def average_yield(crop_id: int, season: Optional[str] = None,
                  user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.AVERAGE_YIELD", [crop_id, season])


@app.get("/reports/area-vs-harvest", tags=["reports"], summary="Q4 area and harvest by district")
def area_vs_harvest(crop_id: Optional[int] = None, season: Optional[str] = None,
                    user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.AREA_VS_HARVEST", [crop_id, season])


@app.get("/reports/practice-effect", tags=["reports"], summary="Q5 yield by fertilizer / irrigation")
def practice_effect(crop_id: int, season: Optional[str] = None,
                    user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.PRACTICE_EFFECT", [crop_id, season])


@app.get("/reports/trend", tags=["reports"], summary="Q6 production by season")
def trend(crop_id: Optional[int] = None,
          user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.PRODUCTION_TREND", [crop_id])


@app.get("/reports/yield-context", tags=["reports"], summary="Q7 context for a yield estimate")
def yield_context(crop_id: int, district_id: int,
                  user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.YIELD_CONTEXT", [crop_id, district_id])


@app.get("/audit/{table_name}/{record_id}", tags=["reports"], summary="Q8 who changed a record")
def audit_trail(table_name: str, record_id: int,
                user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.AUDIT_TRAIL", [table_name, record_id])


@app.get("/production", tags=["records"], summary="Search production records")
def search_production(district_id: Optional[int] = None, crop_id: Optional[int] = None,
                      season: Optional[str] = None, limit: int = 100,
                      user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_REPORT_PKG.SEARCH_PRODUCTION",
                           [district_id, crop_id, season, min(limit, 1000)])


# ----------------------------------------------------------------- data entry (DATA_OFFICER)
@app.post("/farmers", status_code=201, tags=["records"])
def register_farmer(body: FarmerIn, user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    farmer_id, farmer_code = database.proc_with_out(
        user.username, "AGRI_DATA_PKG.REGISTER_FARMER",
        [body.full_name, body.sex, body.district_id, body.phone, body.age],
        [oracledb.DB_TYPE_NUMBER, str])
    return {"farmer_id": farmer_id, "farmer_code": farmer_code}


# ----------------------------------------------------------------- yield predictions (rules 16 to 18)
class PredictIn(BaseModel):
    """What a farmer or officer knows before harvest. No harvest or yield value is accepted (rule 17)."""
    crop_id: int
    district_id: int
    season_letter: str = Field(pattern="^[ABC]$")
    area_ha: float = Field(gt=0, le=100, description="Area of the crop in hectares")
    seed_type_code: Optional[int] = Field(default=None, ge=1, le=3, description="1 traditional, 2 improved, 3 both")
    inorganic_fertilizer: bool = False
    organic_fertilizer: bool = False
    pesticide: bool = False
    irrigated: bool = False
    area_share_pct: Optional[float] = Field(default=None, gt=0, le=100, description="Share of the plot under this crop")
    anti_erosion: Optional[bool] = None
    mechanisation: Optional[bool] = None


def _model_or_409():
    try:
        return get_predictor()
    except ModelNotReady as e:
        raise HTTPException(status.HTTP_409_CONFLICT, str(e))


def _estimate(body: PredictIn) -> dict:
    predictor = get_predictor()
    try:
        out = predictor.predict(body.model_dump())
    except ModelNotReady as e:
        raise HTTPException(status.HTTP_409_CONFLICT, str(e))
    except ValueError as e:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, str(e))
    out["area_ha"] = body.area_ha
    out["predicted_production_kg"] = round(out["predicted_yield_kg_ha"] * body.area_ha, 1)
    out["production_range_kg"] = [round(out["low_kg_ha"] * body.area_ha, 1), round(out["high_kg_ha"] * body.area_ha, 1)]
    return out


@app.get("/predictions/model", tags=["predictions"], summary="The active yield model: version, scores, crops")
def prediction_model(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    try:
        info = get_predictor().info()
    except ModelNotReady as e:
        return {"ready": False, "message": str(e)}
    active_id = database.scalar(user.username, "AGRI_ML_PKG.ACTIVE_MODEL_ID", [])
    in_sync = info.get("demo") or (info.get("model_id") is not None and info["model_id"] == active_id)
    return {"ready": bool(in_sync), "active_model_id_in_oracle": active_id, **info,
            "message": None if in_sync else
            "The model file and Oracle disagree on the active version. An administrator can fix this in Data Management."}


@app.post("/predictions/estimate", tags=["predictions"], summary="Estimate only, not saved (for what-if comparisons)")
def prediction_estimate(body: PredictIn, user: CurrentUser = Depends(current_user)):
    return _estimate(body)


@app.post("/predictions", tags=["predictions"], status_code=201,
          summary="Estimate the yield and save the prediction with its model version (rules 16, 18)")
def prediction_create(body: PredictIn, user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    out = _estimate(body)
    active_id = database.scalar(user.username, "AGRI_ML_PKG.ACTIVE_MODEL_ID", [])
    if out.get("model_id") is None or out["model_id"] != active_id:
        raise HTTPException(status.HTTP_409_CONFLICT,
                            "The model file is not the active version in Oracle. Ask an administrator to activate it.")
    yn = lambda v: None if v is None else ("Y" if v else "N")  # noqa: E731
    record = {"inputs": body.model_dump(),
              "range_kg_ha": {"low": out["low_kg_ha"], "high": out["high_kg_ha"]}, "coverage": out["coverage"]}
    input_json = json.dumps(record)
    assert "YIELD" not in input_json.upper() and "HARVEST" not in input_json.upper()   # rule 17, checked again in Oracle
    (prediction_id,) = database.proc_with_out(
        user.username, "AGRI_ML_PKG.RECORD_PREDICTION",
        [body.crop_id, body.district_id, body.season_letter, body.area_ha, body.seed_type_code,
         yn(body.inorganic_fertilizer), yn(body.organic_fertilizer), yn(body.pesticide), yn(body.irrigated),
         out["predicted_yield_kg_ha"], input_json, out["model_id"]],
        [oracledb.DB_TYPE_NUMBER])
    return {"prediction_id": prediction_id, **out}


@app.get("/predictions/mine", tags=["predictions"], summary="Your own saved predictions, newest first")
def my_predictions(limit: int = 50, user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_DASH_PKG.PREDICTION_HISTORY", [limit])


@app.get("/models", tags=["predictions"], summary="Registered model versions and their test scores")
def model_versions(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    rows = database.report(user.username, "AGRI_DASH_PKG.MODEL_VERSIONS", [])
    predictor = get_predictor()
    for r in rows:
        r["file_on_server"] = bool(predictor.file_for(r.get("artifact_path"))) or getattr(predictor, "crops", None) is not None
    return rows


@app.put("/admin/models/{model_id}/activate", tags=["admin"], summary="Make a registered version the active model (ADMINISTRATOR)")
def activate_model(model_id: int, user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    require_role(user, "ADMINISTRATOR")
    rows = database.report(user.username, "AGRI_DASH_PKG.MODEL_VERSIONS", [])
    row = next((r for r in rows if r["model_id"] == model_id), None)
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, f"Model {model_id} is not registered")
    predictor = get_predictor()
    demo = getattr(predictor, "crops", None) is not None
    file = predictor.file_for(row.get("artifact_path"))
    if file is None and not demo:
        raise HTTPException(status.HTTP_409_CONFLICT,
                            f"The file for {row['version_label']} is not in notebooks/models on this server.")
    database.proc(user.username, "AGRI_ML_PKG.ACTIVATE_MODEL", [model_id])
    if file is not None and not demo:
        predictor.set_active(file, model_id, row["version_label"])
    return {"active_model_id": model_id, "version": row["version_label"]}


# ----------------------------------------------------------------- dashboard (any logged-in user)
@app.get("/ref/roles", tags=["reference"])
def roles(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.query(user.username,
                          "SELECT ROLE_CODE, ROLE_NAME, ROLE_LEVEL, DESCRIPTION FROM APP_ROLE ORDER BY ROLE_LEVEL")


@app.get("/dashboard/kpis", tags=["dashboard"], summary="Headline numbers for a season")
def dashboard_kpis(season: Optional[str] = None,
                   user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    found = database.report(user.username, "AGRI_DASH_PKG.KPIS", [season])
    return found[0] if found else {}


@app.get("/dashboard/indicators", tags=["dashboard"], summary="Share of plots using key practices")
def dashboard_indicators(season: Optional[str] = None,
                         user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_DASH_PKG.INDICATORS", [season])


@app.get("/dashboard/top-crops", tags=["dashboard"], summary="Crops ranked by production")
def dashboard_top_crops(season: Optional[str] = None, top_n: int = 10,
                        user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_DASH_PKG.TOP_CROPS", [season, top_n])


@app.get("/dashboard/crop-trend", tags=["dashboard"], summary="Production per season of the biggest crops")
def dashboard_crop_trend(top_n: int = 3,
                         user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_DASH_PKG.CROP_TREND", [top_n])


@app.get("/dashboard/district-map", tags=["dashboard"], summary="Production per district (all 30)")
def dashboard_district_map(season: Optional[str] = None, crop_id: Optional[int] = None,
                           user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_DASH_PKG.DISTRICT_MAP", [season, crop_id])


# ----------------------------------------------------------------- data management
@app.get("/dq/summary", tags=["data management"], summary="Open data-quality findings (DATA_OFFICER)")
def dq_summary(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    require_role(user, "DATA_OFFICER")
    return database.report(user.username, "AGRI_DASH_PKG.DQ_SUMMARY", [])


@app.get("/loads", tags=["data management"], summary="Dataset loads from staging (DATA_OFFICER)")
def load_history(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    require_role(user, "DATA_OFFICER")
    return database.report(user.username, "AGRI_DASH_PKG.LOAD_HISTORY", [])


@app.get("/admin/users", tags=["admin"], summary="List application users (ADMINISTRATOR)")
def list_users(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    require_role(user, "ADMINISTRATOR")
    return database.report(user.username, "AGRI_DASH_PKG.LIST_USERS", [])


# ----------------------------------------------------------------- ChartBot
class ChatTurn(BaseModel):
    role: str
    content: str = Field(max_length=4000)


class ChatIn(BaseModel):
    message: str = Field(min_length=1, max_length=500)
    history: list[ChatTurn] = Field(default_factory=list, max_length=20)


@app.post("/chat", tags=["chartbot"], summary="Ask ChartBot a question; returns text, a chart and a table")
def chat(body: ChatIn, user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return chatbot.answer(database, user.username, body.message.strip(),
                          [t.model_dump() for t in body.history])


@app.get("/chat/status", tags=["chartbot"], summary="Is Ollama configured and reachable?")
def chat_status(user: CurrentUser = Depends(current_user)):
    return chatbot.ollama_status()


# ----------------------------------------------------------------- the website
if settings.frontend_dir.is_dir():
    app.mount("/ui", StaticFiles(directory=settings.frontend_dir, html=True), name="ui")

    @app.get("/", include_in_schema=False)
    def home():
        return RedirectResponse("/ui/")
