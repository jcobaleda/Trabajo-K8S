# =============================================================================
# Dockerfile multi-stage para catalogo-api
#   Etapa 1 (builder): instala dependencias en un virtualenv aislado.
#   Etapa 2 (runtime): imagen mínima, sin herramientas de compilación,
#                      ejecutándose con un usuario sin privilegios.
# =============================================================================

# ---------- Etapa 1: construcción de dependencias ----------
FROM python:3.12-slim AS builder

WORKDIR /build
ENV PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1

# Se copian primero los requirements para aprovechar la caché de capas:
# si el código cambia pero las dependencias no, esta capa se reutiliza.
COPY requirements.txt .
RUN python -m venv /opt/venv \
 && /opt/venv/bin/pip install -r requirements.txt

# ---------- Etapa 2: imagen final de ejecución ----------
FROM python:3.12-slim AS runtime

# Versión inyectada por el pipeline (SHA del commit) -> visible en /info
ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION} \
    PATH="/opt/venv/bin:$PATH" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8080

# Usuario sin privilegios (UID fijo para que coincida con securityContext en K8s)
RUN groupadd --gid 10001 app && useradd --uid 10001 --gid app --no-create-home app

WORKDIR /app
COPY --from=builder /opt/venv /opt/venv
COPY src/ ./src/

USER 10001
EXPOSE 8080

# Healthcheck de Docker (en Kubernetes se usan las probes del Deployment)
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request,os; urllib.request.urlopen(f'http://127.0.0.1:{os.environ[\"PORT\"]}/health/live')" || exit 1

LABEL org.opencontainers.image.title="catalogo-api" \
      org.opencontainers.image.description="Microservicio de catálogo de productos (FastAPI)"

CMD ["sh", "-c", "uvicorn src.main:app --host 0.0.0.0 --port ${PORT}"]
