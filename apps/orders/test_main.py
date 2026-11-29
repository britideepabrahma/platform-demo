from fastapi.testclient import TestClient
from main import app

client = TestClient(app)

def test_health():
    r = client.get("/healthz")
    assert r.status_code == 200
    assert r.json() == {"ok": True}

def test_create_order():
    r = client.post("/orders")
    assert r.status_code == 200
    assert r.json()["status"] == "created"