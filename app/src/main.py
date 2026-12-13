"""
catalogo-api: microservicio básico de catálogo de productos.

Expone una API REST (FastAPI) con:
  - CRUD de productos en memoria (/api/v1/productos)
  - Endpoints de salud para Kubernetes (/health/live y /health/ready)
  - Endpoint /info que muestra versión, entorno y pod que atiende la petición,
    útil para demostrar en el video que el despliegue automático cambió la versión.

Toda la configuración llega por variables de entorno (12-factor), que en
Kubernetes se inyectan desde el ConfigMap generado por el chart de Helm.
"""
import os
import socket
from datetime import datetime, timezone
from typing import Dict, List, Optional

from fastapi import FastAPI, HTTPException, status
from pydantic import BaseModel, Field

# --- Configuración desde variables de entorno ---------------------------------
APP_NAME = os.getenv("APP_NAME", "catalogo-api")
APP_VERSION = os.getenv("APP_VERSION", "dev")          # lo fija el pipeline (SHA del commit)
APP_ENV = os.getenv("APP_ENV", "local")                # dev / prod según values-<env>.yaml
WELCOME_MESSAGE = os.getenv("WELCOME_MESSAGE", "Bienvenido al catálogo")
STARTED_AT = datetime.now(timezone.utc).isoformat()

app = FastAPI(title=APP_NAME, version=APP_VERSION)


# --- Modelos ------------------------------------------------------------------
class ProductoIn(BaseModel):
    """Datos que envía el cliente para crear/actualizar un producto."""
    nombre: str = Field(..., min_length=1, max_length=100)
    precio: float = Field(..., ge=0)
    stock: int = Field(0, ge=0)


class Producto(ProductoIn):
    """Producto almacenado, con su identificador."""
    id: int


# --- "Base de datos" en memoria ----------------------------------------------
# Para un microservicio de demostración basta con un diccionario. Cada réplica
# tiene su propio estado; en un caso real se usaría una base de datos externa.
_productos: Dict[int, Producto] = {}
_siguiente_id = 1


def _reset_db() -> None:
    """Reinicia el almacenamiento (usado por las pruebas)."""
    global _siguiente_id
    _productos.clear()
    _siguiente_id = 1


# --- Endpoints informativos y de salud ---------------------------------------
@app.get("/")
def raiz():
    return {"mensaje": WELCOME_MESSAGE, "servicio": APP_NAME}


@app.get("/info")
def info():
    """Versión, entorno y pod: permite verificar qué versión está desplegada."""
    return {
        "servicio": APP_NAME,
        "version": APP_VERSION,
        "entorno": APP_ENV,
        "pod": socket.gethostname(),
        "iniciado": STARTED_AT,
    }


@app.get("/health/live")
def liveness():
    """Liveness probe: el proceso responde."""
    return {"status": "ok"}


@app.get("/health/ready")
def readiness():
    """Readiness probe: el servicio está listo para recibir tráfico."""
    return {"status": "ready"}


# --- CRUD de productos --------------------------------------------------------
@app.get("/api/v1/productos", response_model=List[Producto])
def listar_productos():
    return list(_productos.values())


@app.get("/api/v1/productos/{producto_id}", response_model=Producto)
def obtener_producto(producto_id: int):
    producto: Optional[Producto] = _productos.get(producto_id)
    if producto is None:
        raise HTTPException(status_code=404, detail="Producto no encontrado")
    return producto


@app.post("/api/v1/productos", response_model=Producto, status_code=status.HTTP_201_CREATED)
def crear_producto(datos: ProductoIn):
    global _siguiente_id
    producto = Producto(id=_siguiente_id, **datos.model_dump())
    _productos[producto.id] = producto
    _siguiente_id += 1
    return producto


@app.put("/api/v1/productos/{producto_id}", response_model=Producto)
def actualizar_producto(producto_id: int, datos: ProductoIn):
    if producto_id not in _productos:
        raise HTTPException(status_code=404, detail="Producto no encontrado")
    producto = Producto(id=producto_id, **datos.model_dump())
    _productos[producto_id] = producto
    return producto


@app.delete("/api/v1/productos/{producto_id}", status_code=status.HTTP_204_NO_CONTENT)
def eliminar_producto(producto_id: int):
    if _productos.pop(producto_id, None) is None:
        raise HTTPException(status_code=404, detail="Producto no encontrado")
