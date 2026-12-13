"""Pruebas unitarias del microservicio. Se ejecutan en la etapa CI del pipeline."""
import pytest
from fastapi.testclient import TestClient

from src import main

client = TestClient(main.app)


@pytest.fixture(autouse=True)
def limpiar_db():
    # Cada prueba arranca con el almacenamiento vacío
    main._reset_db()
    yield


def test_health():
    assert client.get("/health/live").json() == {"status": "ok"}
    assert client.get("/health/ready").json() == {"status": "ready"}


def test_info_expone_version_y_entorno():
    data = client.get("/info").json()
    assert {"servicio", "version", "entorno", "pod"} <= data.keys()


def test_crud_completo():
    # Crear
    r = client.post("/api/v1/productos", json={"nombre": "Teclado", "precio": 120.5, "stock": 3})
    assert r.status_code == 201
    pid = r.json()["id"]

    # Leer
    assert client.get(f"/api/v1/productos/{pid}").json()["nombre"] == "Teclado"
    assert len(client.get("/api/v1/productos").json()) == 1

    # Actualizar
    r = client.put(f"/api/v1/productos/{pid}", json={"nombre": "Teclado RGB", "precio": 150, "stock": 1})
    assert r.json()["nombre"] == "Teclado RGB"

    # Eliminar
    assert client.delete(f"/api/v1/productos/{pid}").status_code == 204
    assert client.get(f"/api/v1/productos/{pid}").status_code == 404


def test_validacion_precio_negativo():
    r = client.post("/api/v1/productos", json={"nombre": "X", "precio": -1})
    assert r.status_code == 422
