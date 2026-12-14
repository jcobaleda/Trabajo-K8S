# Evidencias del proceso — Trabajo K8S

**Autor:** Jonathan Cobaleda Cabrera
**Repositorio:** https://github.com/jcobaleda/Trabajo-K8S
**Fecha:** 13 y 14 de diciembre de 2026
**Video de la presentación:** `Actividad kubernetes.mov` (12 min 40 s), entregado aparte porque pesa 137 MB y GitHub no admite archivos de más de 100 MB. Ver la [sección 12](#12-video-de-la-presentación).

Este documento reúne las evidencias reales de cada etapa del trabajo: construcción del microservicio, contenedor Docker, chart de Helm, despliegue en Kubernetes con ArgoCD y automatización con GitHub Actions. Incluye también los problemas que aparecieron y cómo se resolvieron.

Todas las salidas son reales, obtenidas del clúster local y de la API pública de GitHub.

---

## Índice

1. [Entorno utilizado](#1-entorno-utilizado)
2. [Microservicio y pruebas unitarias](#2-microservicio-y-pruebas-unitarias)
3. [Contenedor Docker](#3-contenedor-docker)
4. [Chart de Helm](#4-chart-de-helm)
5. [Clúster Kubernetes y complementos](#5-clúster-kubernetes-y-complementos)
6. [ArgoCD](#6-argocd)
7. [Pipeline CI/CD (GitHub Actions)](#7-pipeline-cicd-github-actions)
8. [Despliegue automático: de un commit a Kubernetes](#8-despliegue-automático-de-un-commit-a-kubernetes)
9. [Promoción a producción](#9-promoción-a-producción)
10. [Problemas encontrados y soluciones](#10-problemas-encontrados-y-soluciones)
11. [Cumplimiento de la rúbrica](#11-cumplimiento-de-la-rúbrica)
12. [Video de la presentación](#12-video-de-la-presentación)

---

## 1. Entorno utilizado

| Componente | Versión / detalle |
|---|---|
| Equipo | macOS con Apple Silicon (arquitectura `arm64`) |
| Docker | 29.9.3 |
| Clúster Kubernetes | `kind`, nodo `catalogo-control-plane`, Kubernetes v1.37.0 |
| kubectl | v1.36.1 |
| Helm | 3.x |
| ArgoCD | v3.6.6 (manifiestos oficiales `stable`) |
| CI/CD | GitHub Actions |
| Registro de imágenes | GitHub Container Registry (`ghcr.io/jcobaleda/catalogo-api`) |
| Microservicio | Python 3.12 + FastAPI |

```text
$ kubectl get nodes
NAME                     STATUS   ROLES           AGE     VERSION
catalogo-control-plane   Ready    control-plane   3h14m   v1.37.0
```

---

## 2. Microservicio y pruebas unitarias

`catalogo-api` es una API REST de catálogo de productos (`app/src/main.py`):

| Endpoint | Función |
|---|---|
| `GET /` | Mensaje de bienvenida (configurable por entorno) |
| `GET /info` | Versión desplegada, entorno y pod que responde |
| `GET /health/live`, `GET /health/ready` | Probes de Kubernetes |
| `GET/POST /api/v1/productos` | Listar y crear productos |
| `GET/PUT/DELETE /api/v1/productos/{id}` | Consultar, actualizar y eliminar |

**Documentación interactiva (Swagger UI) del servicio desplegado en Kubernetes.** La etiqueta junto al título es la versión de la imagen en ejecución en ese momento (`sha-b9d3bac`):

![Swagger UI de catalogo-api](img/03-swagger-microservicio.png)

**Pruebas unitarias** (`app/tests/test_main.py`), ejecutadas localmente y en cada ejecución del pipeline:

```text
$ pytest -v
tests/test_main.py::test_health PASSED                                   [ 25%]
tests/test_main.py::test_info_expone_version_y_entorno PASSED            [ 50%]
tests/test_main.py::test_crud_completo PASSED                            [ 75%]
tests/test_main.py::test_validacion_precio_negativo PASSED               [100%]
============================== 4 passed ===============================
```

---

## 3. Contenedor Docker

`app/Dockerfile` aplica:

- **Construcción multi-etapa:** la etapa `builder` instala dependencias y la etapa `runtime` solo copia el entorno virtual y el código.
- **Usuario sin privilegios** (UID 10001).
- **Healthcheck** contra `/health/live`.
- **Versión por argumento de construcción** (`APP_VERSION`), que el pipeline rellena con el SHA del commit.

**Prueba local del contenedor** (sistema de archivos de solo lectura):

```text
$ docker run -d -p 18080:8080 --read-only --tmpfs /tmp catalogo-api:test
$ curl localhost:18080/info
{"servicio":"catalogo-api","version":"test-local","entorno":"docker",...}
$ curl -X POST localhost:18080/api/v1/productos -d '{"nombre":"Monitor","precio":10}'
{"nombre":"Monitor","precio":10.0,"stock":0,"id":1}
$ docker exec catalogo-test id
uid=10001(app) gid=10001(app) groups=10001(app)
```

**Imagen multi-arquitectura publicada por el pipeline:**

```text
$ docker buildx imagetools inspect ghcr.io/jcobaleda/catalogo-api:sha-10463bd
Name:      ghcr.io/jcobaleda/catalogo-api:sha-10463bd
  Platform:    linux/amd64
  Platform:    linux/arm64
```

---

## 4. Chart de Helm

Ubicación: `helm/catalogo-api/`

**Plantillas:** Deployment, Service, ConfigMap, ServiceAccount, HorizontalPodAutoscaler, Ingress, NOTES.txt y una prueba de conexión (`helm test`).

**Valores por defecto y overrides por entorno:**

| Parámetro | `values.yaml` (defecto) | `values-dev.yaml` | `values-prod.yaml` |
|---|---|---|---|
| Réplicas | 1 | 1 | 2 (HPA 2–6) |
| `APP_ENV` | default | dev | prod |
| Service | ClusterIP | NodePort | ClusterIP + Ingress |
| Límite de memoria | 256Mi | 128Mi | 512Mi |
| Autoescalado | no | no | sí, 60 % de CPU |
| `image.tag` | appVersion | **lo actualiza el pipeline** | promoción manual |

**Validación del chart:**

```text
$ helm lint helm/catalogo-api -f helm/catalogo-api/values-dev.yaml
1 chart(s) linted, 0 chart(s) failed
$ helm lint helm/catalogo-api -f helm/catalogo-api/values-prod.yaml
1 chart(s) linted, 0 chart(s) failed

$ helm template catalogo-api helm/catalogo-api -f helm/catalogo-api/values-prod.yaml | grep -E "^kind:|APP_ENV"
kind: ServiceAccount
kind: ConfigMap
  APP_ENV: "prod"
kind: Service
kind: Deployment
kind: HorizontalPodAutoscaler
kind: Ingress
kind: Pod
```

Además, los manifiestos generados se validaron contra el esquema oficial de Kubernetes con `kubeconform`: **7 recursos válidos, 0 inválidos**.

---

## 5. Clúster Kubernetes y complementos

El entorno local se crea con estos scripts:

| Script | Qué hace |
|---|---|
| `scripts/00-configurar-usuario.sh jcobaleda Trabajo-K8S` | Ajusta las URL del repositorio y de la imagen |
| `scripts/01-crear-cluster.sh` | Crea el clúster `kind` |
| `scripts/01b-instalar-addons.sh` | Instala ingress-nginx y metrics-server |
| `scripts/02-instalar-argocd.sh` | Instala ArgoCD y registra el proyecto y las aplicaciones |
| `scripts/03-probar-servicio.sh [ns]` | Prueba el servicio desplegado |

**Complementos funcionando:**

```text
$ kubectl get ingressclass
NAME    CONTROLLER             PARAMETERS   AGE
nginx   k8s.io/ingress-nginx   <none>       65m

$ kubectl top pods -n catalogo-prod
NAME                            CPU(cores)   MEMORY(bytes)
catalogo-api-79d67785d9-j8rr7   4m           39Mi
catalogo-api-79d67785d9-q7whn   6m           40Mi
```

---

## 6. ArgoCD

**Componentes de ArgoCD en el clúster:**

```text
$ kubectl -n argocd get pods
NAME                                                READY   STATUS    RESTARTS
argocd-application-controller-0                     1/1     Running   0
argocd-applicationset-controller-7b9b84cbc9-kzz7j   1/1     Running   0
argocd-dex-server-65878d4f9d-b6cct                  1/1     Running   1
argocd-notifications-controller-74b746664f-qqk6q    1/1     Running   0
argocd-redis-8474ffdcc4-kwrtr                       1/1     Running   0
argocd-repo-server-5cd4659976-r9wxd                 1/1     Running   0
argocd-server-7cff76bf-qkm4b                        1/1     Running   0
```

**Configuración (carpeta `argocd/`):**

| Recurso | Detalle |
|---|---|
| `AppProject catalogo` | Solo permite el repo `github.com/jcobaleda/Trabajo-K8S` y los namespaces `catalogo-dev` y `catalogo-prod` |
| `Application catalogo-api-dev` | Fuente: rama `main`, ruta `helm/catalogo-api`, valores `values.yaml` + `values-dev.yaml`. Sincronización **automática** con `prune` y `selfHeal` |
| `Application catalogo-api-prod` | Mismo chart con `values.yaml` + `values-prod.yaml`. Sincronización **manual** |

**Estado final de las aplicaciones:**

```text
$ kubectl -n argocd get applications
NAME                SYNC STATUS   HEALTH STATUS
catalogo-api-dev    Synced        Healthy
catalogo-api-prod   Synced        Healthy
```

![ArgoCD: dev y prod Healthy + Synced](img/04-argocd-dev-prod-healthy.png)

**Árbol de recursos de `catalogo-api-prod`** generado por el chart: ConfigMap, Service, ServiceAccount, Deployment, HPA, Ingress, los ReplicaSets de la revisión 1 y 2, y los 2 pods, todo en *Healthy*:

![Árbol de recursos de prod en ArgoCD](img/11-argocd-prod-arbol-healthy.png)

**Historial de despliegues registrado por ArgoCD** (cada revisión es un commit de Git):

| App | # | Fecha (UTC) | Commit desplegado |
|---|---|---|---|
| dev | 0 | 2026-12-14 00:59 | `a7c36fb` |
| dev | 1 | 2026-12-14 01:06 | `eec5c81` deploy(dev) sha-41b4cbc |
| dev | 2 | 2026-12-14 01:24 | `d2b5eb5` deploy(dev) sha-1761153 |
| dev | 3 | 2026-12-14 01:37 | `5fbe6bc` deploy(dev) sha-b9d3bac |
| dev | 4 | 2026-12-14 02:09 | `ec0e72b` deploy(dev) sha-10463bd |
| prod | 0 | 2026-12-14 01:07 | `eec5c81` |
| prod | 1 | 2026-12-14 02:11 | `1118503` promoción de sha-10463bd |

---

## 7. Pipeline CI/CD (GitHub Actions)

Archivo: `.github/workflows/ci-cd.yaml`. Se dispara con cada **push a la rama `main`** que cambie `app/**`, `helm/**` o el propio workflow. En los Pull Requests solo ejecuta pruebas y validaciones.

| # | Job | Función |
|---|---|---|
| 1 | Pruebas unitarias | `pytest` |
| 2 | Validar chart Helm | `helm lint` + `helm template` para dev y prod |
| 3 | Construir y publicar imagen | Buildx + QEMU para `linux/amd64` y `linux/arm64`; push a GHCR como `sha-<commit>` y `latest` |
| 4 | Actualizar values-dev.yaml (GitOps) | Escribe el nuevo tag con `yq` y hace commit `deploy(dev): … [skip ci]` |

**Historial de ejecuciones** (API pública de GitHub):

| Fecha (UTC) | Commit | Mensaje | Resultado |
|---|---|---|---|
| 2026-12-13 22:51 | `bbd2480` | feature(sistema): se monta sistema completo, primer commit | ✅ success |
| 2026-12-13 22:54 | `ff02151` | fix(pipeline): Ajustes de pipeline con gitaccion | ✅ success |
| 2026-12-14 01:03 | `41b4cbc` | fix(pipeline): ajuste a los pipeline | ✅ success |
| 2026-12-14 01:19 | `1761153` | Merge branch 'main' | ✅ success |
| 2026-12-14 01:31 | `b9d3bac` | Merge branch 'main' | ✅ success |
| 2026-12-14 02:06 | `8d6991e` | feat: Campo novedad | ❌ failure (pruebas) |
| 2026-12-14 02:07 | `10463bd` | fix: correcion de pruebas | ✅ success |
| 2026-12-14 02:11 | `1118503` | Merge branch 'main' (paso a producción) | ✅ success |

Enlaces: https://github.com/jcobaleda/Trabajo-K8S/actions

![Historial de ejecuciones en GitHub Actions](img/05-actions-historial.png)

**Ejecución fallida = el pipeline protege el despliegue.** El commit `8d6991e` rompió una prueba, y el pipeline se detuvo sin construir ni desplegar nada:

| Job | Resultado |
|---|---|
| Validar chart Helm | ✅ success |
| Pruebas unitarias | ❌ failure (paso fallido: *Ejecutar pytest*) |
| Construir y publicar imagen | ⏭ skipped |
| Actualizar values-dev.yaml (GitOps) | ⏭ skipped |

![Ejecución #6 fallida: pruebas en rojo, construcción y despliegue omitidos](img/06-pipeline-fallido-pruebas.png)

El log del paso *Ejecutar pytest* muestra la causa: un error de sintaxis en `app/src/main.py` (faltaba una coma antes de `"Novedad"`), detectado al cargar el módulo en las pruebas:

![Log de pytest con el error de sintaxis](img/09-log-pytest-fallido.png)

**Ejecución corregida** (`10463bd`, de principio a fin en unos 65 segundos):

| Job | Resultado | Inicio → fin (UTC) |
|---|---|---|
| Pruebas unitarias | ✅ | 02:07:51 → 02:08:02 |
| Validar chart Helm | ✅ | 02:07:52 → 02:07:59 |
| Construir y publicar imagen | ✅ | 02:08:04 → 02:08:45 |
| Actualizar values-dev.yaml (GitOps) | ✅ | 02:08:47 → 02:08:53 |

![Ejecución #7 exitosa: los 4 jobs en verde y resumen del build de Docker](img/08-pipeline-exitoso.png)

**Commits automáticos hechos por el pipeline** (bot `github-actions[bot]`):

```text
ec0e72b deploy(dev): catalogo-api sha-10463bd [skip ci]
5fbe6bc deploy(dev): catalogo-api sha-b9d3bac [skip ci]
d2b5eb5 deploy(dev): catalogo-api sha-1761153 [skip ci]
eec5c81 deploy(dev): catalogo-api sha-41b4cbc [skip ci]
```

---

## 8. Despliegue automático: de un commit a Kubernetes

Esta sección sigue el cambio "campo novedad" de principio a fin.

| Hora (UTC) | Evento | Evidencia |
|---|---|---|
| 02:06:46 | Push de `8d6991e` *feat: Campo novedad* | Ejecución en Actions |
| 02:06:59 | Fallan las pruebas → no se despliega | Jobs 3 y 4 en *skipped* |
| 02:07:49 | Push de `10463bd` *fix: correcion de pruebas* | Ejecución en Actions |
| 02:08:45 | Imagen `ghcr.io/jcobaleda/catalogo-api:sha-10463bd` publicada | Manifiesto amd64 + arm64 |
| 02:08:53 | El bot hace commit de `ec0e72b` con `tag: "sha-10463bd"` | Historial de Git |
| 02:09:12 | ArgoCD sincroniza `catalogo-api-dev` con `ec0e72b` | Historial de ArgoCD, revisión 4 |
| 02:09:37 | El pod nuevo arranca en `catalogo-dev` | Campo `iniciado` de `/info` |

**ArgoCD aplicando el cambio** (captura del video, 02:09 UTC): `catalogo-api-dev` está *Synced* con el nuevo commit y *Progressing* mientras el pod nuevo reemplaza al anterior. Prod aparece *OutOfSync* porque espera la promoción manual:

![ArgoCD sincronizando dev automáticamente](img/10-argocd-dev-sincronizando.png)

**Resultado en el entorno dev:**

```text
$ kubectl -n catalogo-dev get deploy,rs,pods
NAME                           READY   UP-TO-DATE   AVAILABLE
deployment.apps/catalogo-api   1/1     1            1

NAME                                      DESIRED   CURRENT   READY
replicaset.apps/catalogo-api-544bd96fc9   0         0         0
replicaset.apps/catalogo-api-55b4f8c5b6   0         0         0
replicaset.apps/catalogo-api-649bffb69c   0         0         0
replicaset.apps/catalogo-api-6c7fd868db   0         0         0
replicaset.apps/catalogo-api-7687479774   1         1         1     <- versión actual

NAME                                READY   STATUS    RESTARTS
pod/catalogo-api-7687479774-2qtd6   1/1     Running   0
```

Los 5 ReplicaSets corresponden a las 5 versiones desplegadas automáticamente. Los anteriores quedan en 0 réplicas y permiten hacer rollback.

```text
$ curl localhost:8080/info
{"servicio":"catalogo-api","version":"sha-10463bd","entorno":"dev",
 "pod":"catalogo-api-7687479774-2qtd6","iniciado":"2026-12-14T02:09:37"}

$ curl localhost:8080/
{"mensaje":"Catálogo - entorno de DESARROLLO","servicio":"catalogo-api",
 "Novedad":"Despliegue con GITOPS"}
```

![curl a dev con la nueva versión y el campo Novedad](img/07-curl-dev-nueva-version.png)

La `version` coincide con el commit `10463bd`, y el campo `Novedad` agregado en el código ya está en el clúster, **sin ningún comando manual de despliegue**.

---

## 9. Promoción a producción

Se copió el mismo tag probado en dev (`sha-10463bd`) a `values-prod.yaml` (commit *Paso a produccion*, `cfa21c0`) y se aprobó la sincronización manual en ArgoCD (revisión 1 de prod, 02:11:47 UTC).

```text
$ kubectl -n catalogo-prod get deploy,pods,svc,hpa,ingress
NAME                           READY   UP-TO-DATE   AVAILABLE
deployment.apps/catalogo-api   2/2     2            2

NAME                                READY   STATUS    RESTARTS
pod/catalogo-api-79d67785d9-j8rr7   1/1     Running   0
pod/catalogo-api-79d67785d9-q7whn   1/1     Running   0

NAME                   TYPE        CLUSTER-IP     PORT(S)
service/catalogo-api   ClusterIP   10.96.110.23   80/TCP

NAME                                               REFERENCE                 TARGETS       MINPODS   MAXPODS   REPLICAS
horizontalpodautoscaler.autoscaling/catalogo-api   Deployment/catalogo-api   cpu: 6%/60%   2         6         2

NAME                                     CLASS   HOSTS                 ADDRESS     PORTS
ingress.networking.k8s.io/catalogo-api   nginx   catalogo.prod.local   localhost   80
```

```text
$ curl localhost:8081/info
{"servicio":"catalogo-api","version":"sha-10463bd","entorno":"prod",
 "pod":"catalogo-api-79d67785d9-q7whn","iniciado":"2026-12-14T02:11:50"}

$ curl localhost:8081/
{"mensaje":"Catálogo - PRODUCCIÓN","servicio":"catalogo-api","Novedad":"Despliegue con GITOPS"}
```

**Imágenes en ejecución en ambos entornos:** la misma imagen, con distinta configuración.

```text
catalogo-dev : ghcr.io/jcobaleda/catalogo-api:sha-10463bd
catalogo-prod: ghcr.io/jcobaleda/catalogo-api:sha-10463bd  (x2 réplicas)
```

---

## 10. Problemas encontrados y soluciones

### 10.1 `ImagePullBackOff`: la imagen no existía para `arm64`

![Pod en ImagePullBackOff](img/01-imagepullbackoff.png)

**Síntoma:** el pod de dev quedó en `ImagePullBackOff`, y ArgoCD mostraba la app en *Progressing*.

**Diagnóstico:**

```text
$ kubectl -n catalogo-dev get events
Failed to pull image "ghcr.io/jcobaleda/catalogo-api:sha-ff02151":
no match for platform in manifest: not found
```

La imagen era pública. El problema era otro: GitHub Actions la construía solo para `linux/amd64`, y el nodo de kind en un Mac Apple Silicon es `linux/arm64`.

**Solución:** se agregaron `docker/setup-qemu-action` y `platforms: linux/amd64,linux/arm64` al job de construcción. Desde el commit `41b4cbc` la imagen es multi-arquitectura, y el pod arrancó con la versión `sha-41b4cbc`.

Mejora adicional: `scripts/03-probar-servicio.sh` ahora espera a que termine el despliegue y muestra los eventos si falla, en lugar de dar un error confuso.

### 10.2 Producción en *Progressing* de forma indefinida

![ArgoCD: dev Healthy, prod Progressing](img/02-argocd-prod-progressing.webp)

**Síntoma:** dev en *Healthy*, prod en *Progressing* aunque sus pods respondían.

**Diagnóstico:**

```text
NAME                                     CLASS   HOSTS                 ADDRESS   PORTS
ingress.networking.k8s.io/catalogo-api   nginx   catalogo.prod.local             80

NAME           REFERENCE                 TARGETS              MINPODS   MAXPODS
catalogo-api   Deployment/catalogo-api   cpu: <unknown>/60%   2         6
```

- El Ingress no tenía `ADDRESS` porque el clúster kind no tenía controlador de Ingress, y ArgoCD lo considera "en progreso" hasta que lo tenga.
- El HPA mostraba `<unknown>` porque faltaba `metrics-server`.

**Solución:** se creó `scripts/01b-instalar-addons.sh`, que instala ingress-nginx (versión para kind) y metrics-server. Después, el Ingress obtuvo `ADDRESS localhost`, el HPA mide `cpu: 6%/60%` y prod quedó en **Synced + Healthy**.

### 10.3 Una prueba rota bloqueó el despliegue (comportamiento esperado)

El commit `8d6991e` (*feat: Campo novedad*) tenía un error de sintaxis en `main.py`, y `pytest` falló al cargar el módulo (ver las capturas de la sección 7). El pipeline omitió la construcción y el despliegue, y el clúster siguió con la versión anterior. El commit `10463bd` corrigió el problema y el despliegue continuó de forma automática (sección 8).

---

## 11. Cumplimiento de la rúbrica

| Criterio | Evidencia en este documento |
|---|---|
| Microservicio funcional | Sección 2 (4 pruebas pasan) y secciones 8–9 (respuestas reales desde el clúster) |
| Dockerizado correctamente | Sección 3: multi-etapa, sin root, healthcheck, multi-arquitectura |
| Charts de Helm con valores personalizados | Sección 4: defecto + overrides dev/prod, `helm lint` sin errores, kubeconform válido |
| Despliegue en Kubernetes | Secciones 5, 8 y 9: dev 1/1, prod 2/2 con HPA e Ingress |
| ArgoCD con Git como fuente | Sección 6: AppProject, 2 Applications, ambas *Synced + Healthy*, historial ligado a commits |
| Pipeline que detecta commits y despliega | Secciones 7–8: 8 ejecuciones disparadas por push a `main`, commits automáticos del bot, despliegue sin intervención |
| Pipeline confiable | Sección 7: una prueba fallida bloqueó el despliegue |
| Documentación y estructura | `README.md` (arquitectura, pasos, solución de problemas) y este documento |
| Código comentado | Comentarios en `main.py`, `Dockerfile`, plantillas de Helm, manifiestos de ArgoCD, workflow y scripts |

---

## 12. Video de la presentación

**Archivo:** `Actividad kubernetes.mov`, 12 min 40 s, 1912×1076. Se entrega aparte, por su tamaño (137 MB). Las capturas 09, 10 y 11 de este documento son fotogramas del video.

Contenido del video (tiempos aproximados):

| Tiempo | Contenido |
|---|---|
| 0:00 – 1:00 | Repositorio en GitHub, README y diagrama de arquitectura GitOps |
| 1:00 – 4:30 | Código: microservicio, Dockerfile, chart de Helm (`values.yaml`, `values-dev.yaml`, `values-prod.yaml`) y Applications de ArgoCD |
| 4:30 – 5:00 | Swagger UI del servicio desplegado |
| 5:00 – 6:00 | Cambio en `main.py` (campo `Novedad`), commit y push a `main` |
| 6:30 – 7:00 | El pipeline falla en las pruebas y bloquea el despliegue; se revisa el log |
| 7:00 – 8:00 | Corrección, nuevo push y pipeline completo en verde |
| 8:30 | ArgoCD sincroniza dev automáticamente |
| 9:00 – 9:30 | `curl` a `/info` y `/` con la nueva versión `sha-10463bd` |
| 10:00 – 11:00 | Promoción a prod: tag en `values-prod.yaml`, commit y Sync manual en ArgoCD |
| 11:30 – 12:40 | Árbol de recursos de prod: rolling update hasta *Healthy + Synced* |
