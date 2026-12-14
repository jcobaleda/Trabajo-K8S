# Trabajo K8S — Microservicio `catalogo-api` con Docker, Helm, ArgoCD y CI/CD

Microservicio REST desplegable de forma independiente, empaquetado en un contenedor
Docker, descrito con un chart de Helm (valores por defecto + overrides por entorno),
desplegado en Kubernetes por **ArgoCD** siguiendo **GitOps**, y automatizado con un
pipeline de **GitHub Actions** que se dispara con cada commit en la rama `main`.

| Herramienta | Uso en el proyecto |
|---|---|
| **Docker** | Imagen multi-stage, usuario sin root, healthcheck (`app/Dockerfile`) |
| **Kubernetes** | Deployment, Service, ConfigMap, HPA, Ingress, ServiceAccount (clúster local con `kind`) |
| **Helm** | Chart `helm/catalogo-api` con `values.yaml` + `values-dev.yaml` / `values-prod.yaml` |
| **ArgoCD** | AppProject + 2 Applications (dev automática, prod manual) que leen el chart desde Git |
| **CI: GitHub Actions** | Pruebas → lint Helm → build/push imagen a GHCR → commit del nuevo tag (GitOps) |

---

## 1. Arquitectura

```mermaid
flowchart LR
    dev[Desarrollador] -- git push main --> gh[(Repositorio GitHub)]
    gh -- dispara --> ci[GitHub Actions]
    subgraph Pipeline CI/CD
      ci --> t[1. pytest]
      ci --> l[2. helm lint]
      t & l --> b[3. docker build & push]
      b --> u[4. yq: image.tag = sha-xxxxxxx<br/>commit a values-dev.yaml]
    end
    b -- imagen --> reg[(GHCR<br/>ghcr.io/usuario/catalogo-api)]
    u -- commit --> gh
    subgraph Clúster Kubernetes
      argo[ArgoCD] -- sync auto --> nsdev[ns catalogo-dev]
      argo -. sync manual .-> nsprod[ns catalogo-prod]
    end
    argo -- vigila rama main / helm/catalogo-api --> gh
    nsdev -- pull imagen --> reg
```

### Estilos y patrones arquitectónicos aplicados

| Patrón | Dónde se aplica | Beneficio |
|---|---|---|
| **Microservicios** | `catalogo-api` es autónomo, con su propio contenedor, chart y pipeline | Despliegue y escalado independientes |
| **GitOps (modelo *pull*)** | Git es la fuente de verdad; ArgoCD reconcilia el clúster con Git | Auditoría (cada despliegue = un commit), rollback con `git revert`, el CI no necesita credenciales del clúster |
| **Configuración externalizada (12-factor)** | Variables de entorno desde ConfigMap generado por Helm | Misma imagen para todos los entornos |
| **Imagen inmutable** | Tag `sha-<commit>` por build | Trazabilidad commit ↔ imagen ↔ despliegue |
| **Health Check API** | `/health/live` y `/health/ready` usados por las probes | Kubernetes reinicia/aisla pods con fallas |
| **Rolling update sin caída** | `maxUnavailable: 0`, `maxSurge: 1` | Despliegues sin interrupción |
| **Promoción por entornos** | dev con sync automático, prod con sync manual | Control antes de llegar a producción |

---

## 2. Estructura del repositorio

```
.
├── app/                         # Microservicio (Python + FastAPI)
│   ├── src/main.py              # API: CRUD de productos, /info, /health
│   ├── tests/test_main.py       # Pruebas unitarias (pytest)
│   ├── requirements*.txt
│   ├── Dockerfile               # Multi-stage, non-root, healthcheck
│   └── docker-compose.yml       # Ejecución local sin Kubernetes
├── helm/catalogo-api/           # Chart de Helm
│   ├── Chart.yaml
│   ├── values.yaml              # Valores por defecto
│   ├── values-dev.yaml          # Overrides DEV (lo actualiza el pipeline)
│   ├── values-prod.yaml         # Overrides PROD (HPA, ingress, más recursos)
│   └── templates/               # deployment, service, configmap, hpa, ingress, sa, tests
├── argocd/
│   ├── project.yaml             # AppProject "catalogo"
│   ├── application-dev.yaml     # App DEV (sync automático, prune, selfHeal)
│   ├── application-prod.yaml    # App PROD (sync manual)
│   └── repo-secret.example.yaml # Solo si el repo es privado
├── .github/workflows/ci-cd.yaml # Pipeline CI/CD
├── scripts/                     # Automatización del entorno local
│   ├── 00-configurar-usuario.sh
│   ├── 01-crear-cluster.sh
│   ├── 01b-instalar-addons.sh
│   ├── 02-instalar-argocd.sh
│   └── 03-probar-servicio.sh
└── docs/EVIDENCIAS.md           # Evidencias de todo el proceso (salidas reales, pipeline, ArgoCD)
```

---

## 3. El microservicio

API REST de catálogo de productos (almacenamiento en memoria, suficiente para la demo).

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/` | Mensaje de bienvenida (configurable por entorno) |
| GET | `/info` | Versión desplegada, entorno y nombre del pod |
| GET | `/health/live` · `/health/ready` | Probes de Kubernetes |
| GET/POST | `/api/v1/productos` | Listar / crear |
| GET/PUT/DELETE | `/api/v1/productos/{id}` | Consultar / actualizar / eliminar |
| GET | `/docs` | Swagger UI generado por FastAPI |

Variables de entorno: `APP_ENV`, `APP_VERSION`, `WELCOME_MESSAGE`, `PORT`.

**Probarlo localmente**

```bash
cd app && docker compose up --build
```

```bash
curl http://localhost:8080/info
```

---

## 4. Puesta en marcha paso a paso

### Requisitos
Docker, `kubectl`, `kind` (o minikube / Docker Desktop), `helm`, cuenta de GitHub.

```bash
brew install kind helm
```

### 4.1 Crear el repositorio y adaptar los manifiestos
1. Cree un repositorio en GitHub llamado `k8s-catalogo` y suba este código a la rama `main`.
2. Reemplace el marcador `usuario-github` por su usuario:

```bash
./scripts/00-configurar-usuario.sh SU_USUARIO
```

3. En GitHub: **Settings → Actions → General → Workflow permissions → Read and write permissions** (para que el pipeline pueda hacer commit del nuevo tag).
4. Haga commit y push. El primer pipeline publicará la imagen en GHCR.
5. En **GitHub → Packages → catalogo-api → Package settings**, cambie la visibilidad a **Public**
   (o cree un `imagePullSecret` y declárelo en `imagePullSecrets` de `values.yaml`).

### 4.2 Crear el clúster Kubernetes

```bash
./scripts/01-crear-cluster.sh
```

Instale los complementos que usa el entorno prod (controlador de Ingress y metrics-server para el HPA):

```bash
./scripts/01b-instalar-addons.sh
```

### 4.3 Desplegar ArgoCD y registrar las aplicaciones

```bash
./scripts/02-instalar-argocd.sh
```

El script instala ArgoCD, aplica `argocd/project.yaml` y las dos `Application`.
Si el repositorio es privado, cree antes `argocd/repo-secret.yaml` a partir del ejemplo.

Abrir la UI (usuario `admin`, contraseña impresa por el script):

```bash
kubectl -n argocd port-forward svc/argocd-server 8443:443
```

### 4.4 Verificar el despliegue

```bash
./scripts/03-probar-servicio.sh catalogo-dev
```

### 4.5 Demostrar el despliegue automático
1. Cambie algo en `app/` (por ejemplo, el texto de `raiz()` en `main.py`) y haga `git push` a `main`.
2. En **GitHub → Actions** se ejecutan: pruebas → lint → build/push → actualización de `values-dev.yaml`.
3. ArgoCD detecta el commit `deploy(dev): catalogo-api sha-xxxxxxx` (sondea cada ~3 min; botón **Refresh** para hacerlo al instante) y hace un rolling update.
4. `curl localhost:8080/info` muestra la nueva `version`.

### 4.6 Promoción a producción
Copie el tag de `values-dev.yaml` a `values-prod.yaml` (idealmente mediante un Pull Request), haga merge y pulse **Sync** en `catalogo-api-prod`.

---

## 5. Helm: valores por defecto y overrides

`values.yaml` define valores seguros por defecto; cada entorno sobreescribe solo lo que cambia:

| Parámetro | `values.yaml` | `values-dev.yaml` | `values-prod.yaml` |
|---|---|---|---|
| `replicaCount` | 1 | 1 | 2 (HPA 2–6) |
| `config.APP_ENV` | default | dev | prod |
| `service.type` | ClusterIP | NodePort | ClusterIP + Ingress |
| `resources.limits.memory` | 256Mi | 128Mi | 512Mi |
| `image.tag` | appVersion | **lo actualiza el pipeline** | promoción manual |

Uso directo con Helm (sin ArgoCD), útil para pruebas:

```bash
helm upgrade --install catalogo-api helm/catalogo-api -f helm/catalogo-api/values-dev.yaml -n catalogo-dev --create-namespace
```

```bash
helm test catalogo-api -n catalogo-dev
```

Override puntual desde línea de comandos: `--set replicaCount=3`.

Detalles del chart:
- `checksum/config` reinicia los pods cuando cambia el ConfigMap.
- `securityContext`: sin root, sin escalada de privilegios, rootfs de solo lectura.
- `templates/tests/test-connection.yaml`: prueba de conectividad con `helm test`.

---

## 6. Pipeline CI/CD (`.github/workflows/ci-cd.yaml`)

| Job | Disparador | Qué hace |
|---|---|---|
| `test` | push y PR | `pytest` del microservicio |
| `helm-lint` | push y PR | `helm lint` y `helm template` con valores dev y prod |
| `build-push` | push a `main` | Construye la imagen y la publica como `:sha-xxxxxxx` y `:latest` en GHCR |
| `update-manifests` | tras `build-push` | Escribe el nuevo tag en `values-dev.yaml` con `yq` y hace commit `[skip ci]` |

El pipeline solo escribe en Git y en el registro; **el despliegue lo hace ArgoCD**.
Por eso no se guardan credenciales del clúster en GitHub.

---

## 7. Solución de problemas

| Síntoma | Causa / solución |
|---|---|
| Pod en `ImagePullBackOff` | El paquete de GHCR es privado → hágalo público o configure `imagePullSecrets` |
| `no match for platform in manifest` | La imagen no tiene la arquitectura del nodo (p. ej. Mac Apple Silicon = arm64). El pipeline construye `linux/amd64,linux/arm64` con QEMU + Buildx |
| `update-manifests` falla con 403 | Active *Read and write permissions* para Actions |
| ArgoCD `Unknown` / repo no accesible | Repo privado sin `repo-secret.yaml`, o URL mal escrita |
| ArgoCD no despliega inmediatamente | Pulse **Refresh**; por defecto consulta Git cada ~3 minutos |
| HPA en `<unknown>` | Falta `metrics-server` en el clúster (solo afecta a prod) → `./scripts/01b-instalar-addons.sh` |
| App prod en *Progressing* indefinidamente | El Ingress no tiene ADDRESS porque no hay controlador de Ingress → `./scripts/01b-instalar-addons.sh` |

---

## 8. Rollback
Como el estado deseado vive en Git, revertir es revertir el commit:

```bash
git revert <commit-deploy> && git push
```

ArgoCD vuelve a la versión anterior automáticamente. También se puede usar **History and Rollback** en la UI de ArgoCD.
