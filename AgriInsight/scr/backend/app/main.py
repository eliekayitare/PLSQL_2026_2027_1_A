"""AgriInsight Rwanda API (FastAPI).

Run:   uvicorn app.main:app --reload
Docs:  http://127.0.0.1:8000/docs   (interactive; use "Authorize" to log in)

The API connects to Oracle as AGRI_APP. For every request it acts for the
logged-in user (AGRI_SEC_PKG.SET_ACTOR), so the database applies that user's
role and records their name in the audit trail.
"""
from contextlib import asynccontextmanager
from typing import Optional

import oracledb
from fastapi import Depends, FastAPI, HTTPException, Request, status
from fastapi.responses import JSONResponse
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from pydantic import BaseModel, Field

from .db import AppDbError, Database, get_db, db as default_db
from .security import create_token, decode_token, hash_password, verify_password


@asynccontextmanager
async def lifespan(app: FastAPI):
    default_db.open()
    yield
    default_db.close()


app = FastAPI(title="AgriInsight Rwanda API", version="1.0", lifespan=lifespan)
oauth2 = OAuth2PasswordBearer(tokenUrl="/auth/token")

# ----------------------------------------------------------------- errors
STATUS_FOR_CODE = {
    20100: status.HTTP_401_UNAUTHORIZED,      # unknown or inactive user
    20101: status.HTTP_403_FORBIDDEN,         # access denied (role)
    20103: status.HTTP_409_CONFLICT,          # username / e-mail taken
    20201: status.HTTP_409_CONFLICT,          # duplicate record
    20105: status.HTTP_404_NOT_FOUND, 20208: status.HTTP_404_NOT_FOUND, 20209: status.HTTP_404_NOT_FOUND,
    20216: status.HTTP_404_NOT_FOUND, 20218: status.HTTP_404_NOT_FOUND, 20403: status.HTTP_404_NOT_FOUND,
}


@app.exception_handler(AppDbError)
async def db_error_handler(request: Request, exc: AppDbError):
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
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid or expired token",
                            headers={"WWW-Authenticate": "Bearer"})
    return CurrentUser(username=claims["sub"], role=claims.get("role", ""))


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
    return {"status": "ok", "database": "reachable"}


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


@app.get("/predictions/mine", tags=["predictions"])
def my_predictions(user: CurrentUser = Depends(current_user), database: Database = Depends(get_db)):
    return database.report(user.username, "AGRI_ML_PKG.MY_PREDICTIONS", [])
