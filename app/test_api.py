import os

import pytest

os.environ["DATABASE_URL"] = "sqlite:///./test.db"

from fastapi.testclient import TestClient
from main import app

client = TestClient(app)


def test_health():
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_create_and_list_note():
    r = client.post("/notes", json={"title": "hello", "body": "world"})
    assert r.status_code == 201
    assert r.json()["title"] == "hello"

    r = client.get("/notes")
    assert any(n["title"] == "hello" for n in r.json())


@pytest.mark.parametrize(
    "payload",
    [
        {"title": "x" * 201},
        {"title": "ok", "body": "x" * 5001},
        {"title": "a\x00b"},
    ],
)
def test_rejects_input_the_database_cannot_store(payload):
    assert client.post("/notes", json=payload).status_code == 422


def test_accepts_input_at_the_limit():
    r = client.post("/notes", json={"title": "x" * 200, "body": "y" * 5000})
    assert r.status_code == 201