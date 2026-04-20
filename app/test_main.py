import pytest
from main import app

@pytest.fixture
def client():
    app.config["TESTING"] = True
    with app.test_client() as client:
        yield client

def test_home(client):
    resp = client.get("/")
    assert resp.status_code == 200
    data = resp.get_json()
    assert data["status"] == "ok"

def test_health(client):
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.get_json()["healthy"] is True

def test_info(client):
    resp = client.get("/info")
    assert resp.status_code == 200
    data = resp.get_json()
    assert "version" in data
    assert "environment" in data
