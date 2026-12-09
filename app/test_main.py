from fastapi.testclient import TestClient
from main import app

client = TestClient(app)


def test_health_endpoint():
    response = client.get("/healthz")
    assert response.status_code == 200
    assert response.json()["status"] == "HEALTHY"


def test_info_endpoint():
    response = client.get("/api/info")
    assert response.status_code == 200
    assert response.json()["service"] == "aws-devsecops-fastapi"