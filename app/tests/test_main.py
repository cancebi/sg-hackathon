from fastapi.testclient import TestClient
from main import app

client = TestClient(app)


def test_home():
    assert client.get("/").status_code == 200


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_info():
    response = client.get("/api/info")
    assert response.status_code == 200
    assert "version" in response.json()
    assert "hostname" in response.json()


def test_valid_iban():
    response = client.post("/api/iban/validate", json={
        "iban": "DE89 3704 0044 0532 0130 00"
    })

    assert response.status_code == 200
    assert response.json()["valid"] is True


def test_loan():
    response = client.post("/api/loan/simulate", json={
        "amount": 10000,
        "annual_rate": 5,
        "months": 60
    })

    assert response.status_code == 200
    assert response.json()["monthly_payment"] == 188.71


def test_invalid_loan():
    response = client.post("/api/loan/simulate", json={
        "amount": -1000,
        "annual_rate": 5,
        "months": 60
    })

    assert response.status_code == 422