import os
import socket
from pathlib import Path

from fastapi import FastAPI
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field

from iban import validate_iban
from loan import simulate_loan

app = FastAPI(title="Banking Utilities")

STATIC_DIR = Path(__file__).parent / "static"


class IbanRequest(BaseModel):
    iban: str = Field(max_length=80)


class LoanRequest(BaseModel):
    amount: float = Field(ge=1, le=1_000_000)
    annual_rate: float = Field(ge=0, le=100)
    months: int = Field(ge=1, le=360)


@app.get("/")
def home():
    return FileResponse(STATIC_DIR / "index.html")


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/ready")
def ready():
    return {"status": "ready"}


@app.get("/api/info")
def info():
    return {
        "hostname": socket.gethostname(),
        "version": os.getenv("APP_VERSION", "dev")
    }


@app.post("/api/iban/validate")
def iban_validation(request: IbanRequest):
    return {"valid": validate_iban(request.iban)}


@app.post("/api/loan/simulate")
def loan_simulation(request: LoanRequest):
    return simulate_loan(
        request.amount,
        request.annual_rate,
        request.months
    )