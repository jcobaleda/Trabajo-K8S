# Guion del video (≈ 10–12 minutos)

Objetivo: mostrar todo el flujo de punta a punta y cubrir cada criterio de la rúbrica.
Prepare antes: clúster creado, ArgoCD instalado, port-forwards abiertos, el repo en GitHub y
una terminal con letra grande.

| # | Tiempo | Qué mostrar | Qué decir (idea clave) | Criterio |
|---|---|---|---|---|
| 1 | 0:00–0:45 | Diapositiva o README: diagrama de arquitectura | Objetivo, herramientas, patrón GitOps: Git es la fuente de verdad y ArgoCD "tira" de los cambios | Documentación |
| 2 | 0:45–2:00 | `app/src/main.py`, `tests/` | Endpoints, configuración por variables de entorno, `/health` para las probes, `/info` para ver la versión | Microservicio |
| 3 | 2:00–3:00 | `app/Dockerfile`, `docker compose up`, `curl /info` | Multi-stage (imagen más pequeña), usuario no root, healthcheck, `APP_VERSION` como build-arg | Docker |
| 4 | 3:00–4:30 | `helm/catalogo-api`: `values.yaml` vs `values-dev.yaml` vs `values-prod.yaml`; `helm template ... -f values-prod.yaml` | Valores por defecto + overrides por entorno; checksum del ConfigMap; HPA e Ingress solo en prod | Helm |
| 5 | 4:30–6:00 | `argocd/*.yaml`, UI de ArgoCD con las 2 apps, árbol de recursos | Repo Git registrado como fuente; app dev con sync automático + selfHeal; prod manual | ArgoCD |
| 6 | 6:00–6:30 | `kubectl get pods -n catalogo-dev`, borrar un pod o escalar a mano | selfHeal: ArgoCD/Kubernetes vuelven al estado de Git | ArgoCD |
| 7 | 6:30–7:30 | `.github/workflows/ci-cd.yaml` | Los 4 jobs, rama `main` como disparador, tag inmutable `sha-xxxxxxx`, sin credenciales del clúster en el CI | Pipelines |
| 8 | 7:30–10:00 | **Demo en vivo**: cambiar el mensaje en `main.py` → `git commit` → `git push` → pestaña Actions (jobs en verde) → commit `deploy(dev)` en el historial → ArgoCD *OutOfSync → Syncing → Healthy* → `curl /info` con la nueva versión | El commit disparó todo sin intervención manual | Pipelines (excelente) |
| 9 | 10:00–10:45 | Copiar tag a `values-prod.yaml`, Sync en `catalogo-api-prod` | Promoción controlada entre entornos | Helm/ArgoCD |
| 10 | 10:45–11:30 | `git revert` del commit de deploy (opcional) | Rollback GitOps | Extra |
| 11 | 11:30–12:00 | Cierre | Escalabilidad (HPA, réplicas), mantenibilidad (chart parametrizado, pipeline), trazabilidad | Documentación |

## Comandos útiles para la grabación

```bash
kubectl -n argocd port-forward svc/argocd-server 8443:443
```

```bash
kubectl -n catalogo-dev port-forward svc/catalogo-api 8080:80
```

```bash
watch -n1 'curl -s localhost:8080/info'
```

```bash
kubectl -n catalogo-dev get pods -w
```

## Consejos
- Grabe en 1080p, oculte notificaciones y contraseñas (la contraseña de admin de ArgoCD no debe verse).
- Si ArgoCD tarda en detectar el commit, pulse **Refresh** en la app (explíquelo: sondea cada ~3 min, o se configura un webhook de GitHub).
- Tenga una ejecución previa del pipeline exitosa por si la red falla en vivo.
