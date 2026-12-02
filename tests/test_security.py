# tests/test_security.py
import pytest
import yaml

def test_search_no_sql_injection(client):
    """B608 — une injection SQL ne doit renvoyer aucune tâche."""
    client.post("/tasks", json={"title": "tâche test"})
    resp = client.get("/tasks/search?q=' OR '1'='1")
    assert resp.status_code == 200
    assert resp.get_json() == []

def test_import_yaml_safe(client):
    """B506 — un payload YAML malveillant doit être refusé (400)."""
    payload = "!!python/object/apply:os.system ['id']"
    resp = client.post(
        "/tasks/import",
        data=payload,
        content_type="text/plain"
    )
    assert resp.status_code == 400

def test_no_debug_mode(client):
    """B104/debug — l'app ne doit pas tourner en mode debug."""
    with client.application.app_context():
        from flask import current_app
        assert not current_app.debug