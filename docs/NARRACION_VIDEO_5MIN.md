# Narración del video — versión corta (máximo 5 minutos)

- **▶ HACER**: acción en pantalla (no se lee).
- **🎙 DECIR**: texto para leer en voz alta.
- La espera del pipeline (unos 4 minutos) **se corta en la edición**. Sin ese corte el video no cabe en 5 minutos.

| Parte | Tiempo |
|---|---|
| 1. Introducción | 0:00 – 0:30 |
| 2. Microservicio y Docker | 0:30 – 1:15 |
| 3. Helm | 1:15 – 2:00 |
| 4. ArgoCD | 2:00 – 2:40 |
| 5. Demo en vivo: commit → pipeline → despliegue | 2:40 – 4:30 |
| 6. Cierre | 4:30 – 5:00 |

---

## Antes de grabar (2 minutos)

1. Activa **No molestar** y cierra todo lo personal. Abre Docker Desktop.
2. **Terminal 1** (déjala corriendo):
   ```bash
   kubectl -n argocd port-forward svc/argocd-server 8443:443
   ```
3. **Terminal 2** (déjala corriendo):
   ```bash
   kubectl -n catalogo-dev port-forward svc/catalogo-api 8080:80
   ```
4. **Terminal 3**: vacía, en `~/Documents/trabajo-k8s-catalogo`, con letra grande (`Cmd +`). Ejecuta `git pull origin main`.
5. Navegador con 3 pestañas: el repo `github.com/jcobaleda/Trabajo-K8S`, la pestaña **Actions** del repo y ArgoCD en `https://localhost:8443`, **ya con la sesión iniciada**.
6. VS Code abierto en el proyecto, con letra grande y sin archivos abiertos.
7. `Cmd + Shift + 5` → **Grabar toda la pantalla** → Opciones → tu micrófono → **Grabar**.

---

## 1. Introducción (0:00 – 0:30)

**▶ HACER:** Muestra el README del repo en GitHub, a la altura del diagrama de arquitectura.

**🎙 DECIR:**
> Hola, soy Jonathan Cobaleda Cabrera. Presento un microservicio desplegado con Docker, Kubernetes, Helm, ArgoCD y GitHub Actions, siguiendo el patrón **GitOps**: Git es la única fuente de verdad. El pipeline construye la imagen y actualiza la configuración en Git, y ArgoCD, dentro del clúster, aplica ese cambio automáticamente.

---

## 2. Microservicio y Docker (0:30 – 1:15)

**▶ HACER:** En VS Code abre `app/src/main.py` y baja por los endpoints.

**🎙 DECIR:**
> El microservicio es una API de catálogo de productos en Python con FastAPI. La configuración llega por variables de entorno, así la misma imagen sirve para todos los entornos. Tiene endpoints de salud que usa Kubernetes, y un endpoint **info** que muestra la versión desplegada; lo usaré en la demo.

**▶ HACER:** Abre `app/Dockerfile`.

**🎙 DECIR:**
> El Dockerfile es multi-etapa: una etapa instala dependencias y la final solo copia lo necesario, así la imagen es más pequeña y segura. Corre con un usuario sin privilegios y se construye para procesadores Intel y ARM.

---

## 3. Helm (1:15 – 2:00)

**▶ HACER:** Abre `helm/catalogo-api/values.yaml`. Divide la pantalla (clic derecho en la pestaña → **Dividir a la derecha**) y abre `values-dev.yaml` y `values-prod.yaml`.

**🎙 DECIR:**
> El chart de Helm genera el Deployment, Service, ConfigMap, autoescalador e Ingress. En **values.yaml** están los valores por defecto, y cada entorno sobreescribe solo lo que cambia: **desarrollo** usa una réplica, y su tag de imagen lo actualiza el pipeline; **producción** usa dos réplicas, más recursos, autoescalado de dos a seis pods y un Ingress. El despliegue usa rolling update sin caída del servicio.

---

## 4. ArgoCD (2:00 – 2:40)

**▶ HACER:** Abre `argocd/application-dev.yaml` y señala `repoURL`, `valueFiles` y `automated`.

**🎙 DECIR:**
> En ArgoCD definí dos aplicaciones que leen el chart desde mi repositorio de GitHub. **Desarrollo** se sincroniza automáticamente y corrige cualquier cambio manual en el clúster. **Producción** usa el mismo chart con sus propios valores, pero se sincroniza manualmente, para aprobar cada versión.

**▶ HACER:** Cambia a ArgoCD en el navegador y muestra las dos tarjetas en verde. Entra en **catalogo-api-dev** para mostrar el árbol de recursos.

**🎙 DECIR:**
> Aquí están las dos aplicaciones, sincronizadas y saludables, con los recursos que generó el chart.

---

## 5. Demo en vivo (2:40 – 4:30) ⭐

**▶ HACER:** En la Terminal 3:
```bash
clear && curl -s localhost:8080/info
```

**🎙 DECIR:**
> Ahora la demostración. Esta es la versión desplegada en desarrollo.

**▶ HACER:** En VS Code abre `app/src/main.py`, función `raiz()` (cerca de la línea 57), y cambia la línea `return` por:
```python
    return {"mensaje": WELCOME_MESSAGE, "servicio": APP_NAME, "novedad": "Desplegado con GitOps"}
```
Guarda (`Cmd + S`). En la Terminal 3:
```bash
git commit -am "feat: campo novedad" && git push origin main
```

**🎙 DECIR:**
> Agrego un campo nuevo en el código y hago push a main. Desde aquí todo es automático.

**▶ HACER:** Pestaña **Actions** → recarga → abre la ejecución de tu commit.

**🎙 DECIR:**
> GitHub Actions ejecuta cuatro etapas: pruebas unitarias, validación del chart de Helm, construcción y publicación de la imagen con el identificador del commit, y por último actualiza ese tag en values-dev.yaml. El pipeline no tiene credenciales del clúster: solo escribe en Git.

✂️ **CORTE EN LA EDICIÓN:** espera a que los 4 jobs estén en verde (unos 4 minutos) y luego sigue.

**▶ HACER:** Muestra los 4 jobs en verde. Ve a **Code → Commits** y abre el commit del bot `deploy(dev): catalogo-api sha-xxxxxxx`.

**🎙 DECIR:**
> Todo pasó, y el bot hizo un commit con el nuevo tag de imagen.

**▶ HACER:** En ArgoCD, dentro de **catalogo-api-dev**, pulsa **REFRESH** y deja ver cómo aparece el pod nuevo y desaparece el viejo.

**🎙 DECIR:**
> ArgoCD detecta el cambio en Git y despliega: crea el pod nuevo y, cuando está listo, elimina el anterior, sin cortar el servicio.

**▶ HACER:** En la **Terminal 2**: `Ctrl + C` y vuelve a ejecutar:
```bash
kubectl -n catalogo-dev port-forward svc/catalogo-api 8080:80
```
En la Terminal 3:
```bash
clear && curl -s localhost:8080/info && echo && curl -s localhost:8080/
```

**🎙 DECIR:**
> La versión ahora es la de mi commit y aparece el campo nuevo. Con un solo push, el cambio se probó, se construyó y se desplegó en Kubernetes sin intervención manual. Para llevarlo a producción, basta copiar este mismo tag a values-prod.yaml y aprobar la sincronización en ArgoCD.

---

## 6. Cierre (4:30 – 5:00)

**▶ HACER:** Vuelve al README del repo.

**🎙 DECIR:**
> En resumen: un microservicio dockerizado, un chart de Helm con valores por entorno, ArgoCD tomando Git como fuente, y un pipeline que despliega con cada commit en main. La solución es escalable gracias al autoescalado, mantenible porque todo está parametrizado, y trazable porque cada despliegue es un commit. Gracias.

**▶ HACER:** Detén la grabación (`Cmd + Ctrl + Esc` o el icono en la barra de menú).

---

## Editar y entregar

1. En **iMovie**, importa el video, coloca el cursor donde empieza la espera del pipeline y pulsa `Cmd + B`. Haz lo mismo donde termina y borra el trozo del medio.
2. Comprueba que dure **menos de 5:00** y que no se vea la contraseña de ArgoCD.
3. Exporta (Archivo → Compartir → Archivo, 1080p) y súbelo a YouTube como **No listado** o a Google Drive con enlace público.
4. Entrega el enlace del repo `https://github.com/jcobaleda/Trabajo-K8S` y el enlace del video.

⚠️ Si `curl` no responde, el port-forward se cayó: `Ctrl + C` en la Terminal 2 y vuelve a ejecutarlo. Si ArgoCD no cambia, pulsa **REFRESH** otra vez.
