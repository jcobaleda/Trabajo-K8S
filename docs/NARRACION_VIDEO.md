# Narración completa del video — Trabajo K8S

**Duración objetivo:** 11–13 minutos
**Cómo leer este documento:**

- **▶ HACER**: acción en pantalla (no se lee en voz alta).
- **🎙 DECIR**: texto para leer en voz alta. Léelo con calma; puedes adaptarlo con tus palabras.
- **⚠️**: advertencia o plan B si algo falla.

---

## PARTE 0 — Preparación (antes de pulsar "Grabar")

Haz esto **antes** de grabar, en este orden.

### 0.1 Ambiente del computador

1. Activa **No molestar** (Centro de control → Concentración → No molestar).
2. Cierra WhatsApp, correo, Slack y todas las pestañas del navegador que no se usen.
3. Abre **Docker Desktop** y verifica que esté en verde ("Engine running").

### 0.2 Verifica que el clúster esté sano

En una terminal, dentro de la carpeta del proyecto:

```bash
cd ~/Documents/trabajo-k8s-catalogo
```

```bash
git pull origin main
```

```bash
kubectl get pods -n catalogo-dev && kubectl get pods -n catalogo-prod
```

Todos los pods deben estar `1/1 Running`. Si no, **no grabes todavía**.

### 0.3 Abre las terminales (3 pestañas, letra grande con `Cmd +` 3 veces)

**Terminal 1 — ArgoCD (déjala corriendo, no la muestres):**

```bash
kubectl -n argocd port-forward svc/argocd-server 8443:443
```

**Terminal 2 — Microservicio dev (déjala corriendo):**

```bash
kubectl -n catalogo-dev port-forward svc/catalogo-api 8080:80
```

**Terminal 3 — la que vas a usar en el video.** Déjala limpia con `clear`, dentro de la carpeta del proyecto.

### 0.4 Abre el navegador (solo estas pestañas, en este orden)

1. `https://github.com/jcobaleda/Trabajo-K8S` (página principal del repo, se ve el README)
2. `https://github.com/jcobaleda/Trabajo-K8S/actions`
3. `https://localhost:8443` → **inicia sesión en ArgoCD ahora**, para que la contraseña no salga en el video.
4. `http://localhost:8080/docs` (Swagger del microservicio)

### 0.5 Abre VS Code

```bash
code ~/Documents/trabajo-k8s-catalogo
```

Sube el tamaño de letra (`Cmd +` dos o tres veces). Cierra todas las pestañas de archivos abiertas.

### 0.6 Anota el tag actual

```bash
grep tag: helm/catalogo-api/values-dev.yaml helm/catalogo-api/values-prod.yaml
```

Anota los dos valores en un papel; te sirven en la Parte 7 y 8.

### 0.7 Grabar

Pulsa `Cmd + Shift + 5` → **Grabar toda la pantalla** → **Opciones** → Micrófono: el tuyo → **Grabar**.

---

## PARTE 1 — Introducción (≈ 1 min)

**▶ HACER:** Muestra la pestaña del repositorio en GitHub. Baja hasta el diagrama de arquitectura del README.

**🎙 DECIR:**

> Hola, mi nombre es Jonathan Cobaleda Cabrera y voy a presentar el Trabajo K8S.
>
> El objetivo es construir un microservicio que se pueda desplegar de forma independiente, usando contenedores Docker, Kubernetes como orquestador, Helm para empaquetar la configuración, ArgoCD para el despliegue continuo y GitHub Actions como herramienta de integración continua.
>
> Toda la solución sigue el patrón **GitOps**: el repositorio de Git es la única fuente de verdad. El pipeline nunca toca el clúster directamente; lo que hace es construir la imagen y actualizar la configuración en Git. ArgoCD, que vive dentro del clúster, detecta ese cambio y lo aplica.
>
> En este diagrama se ve el flujo completo: el desarrollador hace un push a la rama main, GitHub Actions ejecuta las pruebas, valida el chart, construye y publica la imagen en el registro de GitHub, y finalmente actualiza el tag de la imagen en el archivo de valores de Helm. ArgoCD detecta ese commit y sincroniza el entorno de desarrollo automáticamente. El entorno de producción se sincroniza de forma manual, para tener control antes de liberar.

**▶ HACER:** Baja un poco hasta la tabla "Estilos y patrones arquitectónicos aplicados".

**🎙 DECIR:**

> Además de GitOps, apliqué otros patrones: microservicios, configuración externalizada siguiendo los doce factores, imágenes inmutables identificadas por el commit, endpoints de salud para Kubernetes, despliegues sin caída del servicio y promoción por entornos.

---

## PARTE 2 — Estructura del repositorio (≈ 30 s)

**▶ HACER:** Cambia a VS Code. Muestra el explorador de archivos con las carpetas cerradas y ve abriéndolas mientras hablas.

**🎙 DECIR:**

> El repositorio está organizado así:
> En la carpeta **app** está el microservicio con su Dockerfile y sus pruebas.
> En **helm** está el chart con los valores por defecto y los valores de cada entorno.
> En **argocd** están las definiciones del proyecto y de las aplicaciones.
> En **.github/workflows** está el pipeline de CI/CD.
> En **scripts** están los scripts que automatizan la creación del clúster, la instalación de ArgoCD y las pruebas.
> Y en **docs** está la documentación de apoyo.

---

## PARTE 3 — El microservicio (≈ 1 min 15 s)

**▶ HACER:** Abre `app/src/main.py`. Muestra la parte de arriba (variables de entorno).

**🎙 DECIR:**

> El microservicio es una API REST de catálogo de productos, hecha en Python con FastAPI.
>
> Toda la configuración llega por variables de entorno: el nombre, la versión, el entorno y el mensaje de bienvenida. Así la misma imagen sirve para desarrollo y para producción; solo cambian los valores que inyecta Kubernetes.

**▶ HACER:** Baja hasta los endpoints `/info`, `/health/live` y `/health/ready`.

**🎙 DECIR:**

> Tiene un endpoint **info**, que devuelve la versión desplegada, el entorno y el nombre del pod que responde. Lo voy a usar en la demostración para comprobar que la versión cambió.
>
> Y tiene dos endpoints de salud: **live** y **ready**. Kubernetes los consulta constantemente: si live falla, reinicia el contenedor; si ready falla, deja de enviarle tráfico.

**▶ HACER:** Baja hasta el CRUD de productos.

**🎙 DECIR:**

> Y el CRUD de productos: listar, consultar, crear, actualizar y eliminar.

**▶ HACER:** Abre `app/tests/test_main.py` un segundo.

**🎙 DECIR:**

> Las pruebas unitarias cubren los endpoints de salud, el CRUD completo y la validación de datos. Se ejecutan automáticamente en el pipeline.

**▶ HACER:** Cambia a la pestaña del navegador `http://localhost:8080/docs`. Despliega **POST /api/v1/productos** → **Try it out** → en el cuerpo escribe:

```json
{"nombre": "Teclado", "precio": 120, "stock": 10}
```

→ **Execute**. Luego despliega **GET /api/v1/productos** → **Try it out** → **Execute**.

**🎙 DECIR:**

> Esta es la documentación interactiva que genera FastAPI, y el servicio está corriendo dentro de Kubernetes. Creo un producto... y al listarlos aparece. El microservicio funciona.

---

## PARTE 4 — Docker (≈ 1 min)

**▶ HACER:** En VS Code, abre `app/Dockerfile`. Señala con el cursor cada bloque mientras hablas.

**🎙 DECIR:**

> El Dockerfile usa una construcción **multi-etapa**.
>
> En la primera etapa, llamada builder, se instalan las dependencias en un entorno virtual. Copio primero el archivo de requirements para aprovechar la caché de Docker: si solo cambia el código, esta capa no se vuelve a construir.
>
> En la segunda etapa, la de ejecución, solo copio el entorno virtual y el código fuente. Así la imagen final no tiene herramientas de compilación y es más pequeña y más segura.
>
> La versión de la aplicación llega como argumento de construcción; el pipeline le pasa el identificador del commit.
>
> El contenedor corre con un **usuario sin privilegios**, con el UID 10001, y tiene un healthcheck que consulta el endpoint de salud.

**▶ HACER:** Abre `.github/workflows/ci-cd.yaml` y busca la línea `platforms: linux/amd64,linux/arm64`.

**🎙 DECIR:**

> Un detalle importante que encontré durante el desarrollo: GitHub construye en servidores Intel, pero mi Mac usa un procesador Apple Silicon. Por eso la imagen se construye para las dos arquitecturas, amd64 y arm64. Así corre en cualquier clúster.

---

## PARTE 5 — Helm (≈ 1 min 30 s)

**▶ HACER:** Abre `helm/catalogo-api/Chart.yaml` y luego la carpeta `templates/`.

**🎙 DECIR:**

> Para empaquetar el despliegue creé un chart de Helm. Las plantillas generan un Deployment, un Service, un ConfigMap con la configuración, un ServiceAccount, un HorizontalPodAutoscaler, un Ingress y una prueba de conexión que se ejecuta con helm test.

**▶ HACER:** Abre `templates/deployment.yaml`. Señala `checksum/config`, `maxUnavailable: 0` y las probes.

**🎙 DECIR:**

> En el Deployment destaco tres cosas:
> Primero, la estrategia de actualización con **maxUnavailable en cero**: siempre hay un pod atendiendo mientras se despliega una versión nueva, así no hay caída del servicio.
> Segundo, esta anotación **checksum**: si cambia la configuración, los pods se reinician automáticamente para tomarla.
> Y tercero, las **probes** de liveness y readiness que apuntan a los endpoints de salud del microservicio.

**▶ HACER:** Abre `values.yaml`. Luego divide la pantalla (clic derecho en la pestaña → **Dividir a la derecha**) y abre `values-dev.yaml` en un lado y `values-prod.yaml` en el otro.

**🎙 DECIR:**

> Ahora la parte clave: los valores por defecto y los overrides.
> En **values.yaml** están los valores por defecto, seguros para cualquier entorno: una réplica, recursos moderados y el contenedor sin permisos de root y con sistema de archivos de solo lectura.
>
> Cada entorno sobreescribe **solo lo que cambia**.
> En **desarrollo**: una réplica, menos recursos, el entorno marcado como dev y un mensaje propio. Y aquí está el tag de la imagen, que es el que actualiza el pipeline automáticamente.
>
> En **producción**: dos réplicas, más recursos, autoescalado entre dos y seis pods según el uso de CPU, y un Ingress para exponer el servicio.

**▶ HACER:** En la Terminal 3 ejecuta (y deja que se vea la salida):

```bash
helm template catalogo-api helm/catalogo-api -f helm/catalogo-api/values-prod.yaml | grep -E "^kind:|replicas:|APP_ENV"
```

**🎙 DECIR:**

> Con helm template se ve lo que genera el chart para producción: el autoescalador, el Ingress y el entorno marcado como prod. Es el mismo chart, solo cambia el archivo de valores.

---

## PARTE 6 — ArgoCD (≈ 1 min 30 s)

**▶ HACER:** En VS Code abre `argocd/application-dev.yaml`.

**🎙 DECIR:**

> ArgoCD está desplegado dentro del clúster, en su propio namespace.
> Aquí defino la aplicación de desarrollo. La fuente es mi repositorio de GitHub, la rama main y la carpeta del chart de Helm. Le indico que use primero values.yaml y después values-dev.yaml, que sobreescribe al primero. El destino es el namespace catalogo-dev.
>
> La política de sincronización es **automática**, con **prune**, que elimina lo que ya no esté en Git, y **selfHeal**, que revierte cualquier cambio manual hecho en el clúster.

**▶ HACER:** Abre `argocd/application-prod.yaml` y señala que no tiene `automated`.

**🎙 DECIR:**

> La aplicación de producción usa el mismo chart con values-prod.yaml, pero **no tiene sincronización automática**: hay que aprobarla manualmente.

**▶ HACER:** Cambia al navegador, pestaña de **ArgoCD** (`https://localhost:8443`). Muestra las dos aplicaciones en verde.

**🎙 DECIR:**

> Esta es la interfaz de ArgoCD. Las dos aplicaciones están sincronizadas con Git y saludables.

**▶ HACER:** Haz clic en la tarjeta **catalogo-api-dev** para ver el árbol de recursos.

**🎙 DECIR:**

> Al entrar se ve el árbol de recursos que generó el chart: el Service, el Deployment con su ReplicaSet y su pod, el ConfigMap y el ServiceAccount.

**▶ HACER (demostración de selfHeal):** En la Terminal 3 ejecuta:

```bash
kubectl -n catalogo-dev scale deploy catalogo-api --replicas=3
```

Vuelve rápido a ArgoCD y observa el árbol durante unos segundos (si no cambia, pulsa **REFRESH**).

**🎙 DECIR:**

> Ahora voy a hacer un cambio manual en el clúster: escalo el despliegue a tres réplicas. Pero en Git dice que debe haber una. Como está activado selfHeal, ArgoCD detecta la diferencia y lo devuelve al estado definido en Git. El clúster siempre refleja lo que está en el repositorio.

⚠️ Si no vuelve a 1 réplica en unos 20 segundos, pulsa **REFRESH** en la app. No te detengas: sigue hablando.

**▶ HACER:** Vuelve a la lista de aplicaciones (clic en **Applications** en el menú izquierdo).

---

## PARTE 7 — Pipeline CI/CD y demostración en vivo (≈ 3–4 min) ⭐

### 7.1 Explicar el pipeline

**▶ HACER:** En VS Code abre `.github/workflows/ci-cd.yaml`. Señala `on: push: branches: [main]`.

**🎙 DECIR:**

> Como herramienta de CI escogí GitHub Actions. El pipeline se dispara con cada commit en la rama **main**, cuando cambia el código de la aplicación o el chart.

**▶ HACER:** Ve bajando por los 4 jobs mientras hablas.

**🎙 DECIR:**

> Tiene cuatro etapas:
> Uno, **pruebas**: instala las dependencias y ejecuta pytest.
> Dos, **validación del chart**: ejecuta helm lint y helm template para desarrollo y producción.
> Tres, solo si las dos anteriores pasan: **construye la imagen** Docker para las dos arquitecturas y la publica en el registro de GitHub con un tag que es el identificador corto del commit. Ese tag es inmutable, así siempre sé qué código está corriendo.
> Y cuatro, **actualiza el tag** de la imagen en values-dev.yaml y hace commit a Git.
>
> Fíjense que el pipeline **no tiene credenciales del clúster**. Solo escribe en Git. El despliegue lo hace ArgoCD. Eso es más seguro y deja un registro auditable de cada despliegue.

### 7.2 Mostrar la versión actual

**▶ HACER:** En la Terminal 3:

```bash
clear && curl -s localhost:8080/info && echo && curl -s localhost:8080/
```

**🎙 DECIR:**

> Ahora la demostración en vivo. Esta es la versión que está desplegada en desarrollo: fíjense en el campo version.

### 7.3 Hacer el cambio de código

**▶ HACER:** En VS Code abre `app/src/main.py`, busca la función `raiz()` (cerca de la línea 57). Cámbiala de:

```python
def raiz():
    return {"mensaje": WELCOME_MESSAGE, "servicio": APP_NAME}
```

a:

```python
def raiz():
    return {"mensaje": WELCOME_MESSAGE, "servicio": APP_NAME, "novedad": "Desplegado automaticamente con GitOps"}
```

Guarda con `Cmd + S`.

⚠️ No cambies el texto del mensaje de bienvenida en `main.py`: en Kubernetes ese texto lo sobreescribe el ConfigMap con el valor de `values-dev.yaml`, así que el cambio no se vería. Por eso se agrega el campo `novedad`.

**🎙 DECIR:**

> Voy a hacer un cambio en el código: agrego un campo nuevo, "novedad", en la respuesta principal del servicio.

### 7.4 Commit y push

**▶ HACER:** En la Terminal 3:

```bash
git commit -am "feat: campo novedad en la respuesta principal" && git push origin main
```

**🎙 DECIR:**

> Hago commit y push a la rama main. A partir de aquí no voy a tocar nada más: todo es automático.

### 7.5 GitHub Actions

**▶ HACER:** Cambia a la pestaña **Actions** de GitHub (recarga con `Cmd + R`). Haz clic en la ejecución que aparece arriba, con el nombre de tu commit.

**🎙 DECIR:**

> En GitHub Actions ya arrancó el pipeline con mi commit. Se ejecutan en paralelo las pruebas y la validación del chart...

**▶ HACER:** Espera a que pasen a verde. Cuando arranque **Construir y publicar imagen**, haz clic en él para ver los logs.

**🎙 DECIR:**

> ... ya pasaron. Ahora está construyendo la imagen para las dos arquitecturas y publicándola en el registro.

⚠️ **Esta etapa tarda varios minutos.** Opciones:
- **Detén la grabación** (`Cmd + Ctrl + Esc`) y graba un segundo clip cuando el pipeline termine; luego los unes en iMovie, o
- sigue grabando y luego **corta la espera** al editar (en iMovie, con `Cmd + B` divides el clip y borras el trozo).

**▶ HACER:** Cuando todo esté en verde, muestra el resumen de la ejecución (los 4 jobs con check verde y el mensaje "Despliegue solicitado").

**🎙 DECIR:**

> Las cuatro etapas terminaron correctamente.

### 7.6 El commit del bot

**▶ HACER:** Ve a la página principal del repo → haz clic en **Commits** (arriba de la lista de archivos). Muestra el commit más reciente: `deploy(dev): catalogo-api sha-xxxxxxx [skip ci]`. Haz clic en él para ver el diff en `values-dev.yaml`.

**🎙 DECIR:**

> Y aquí está el último paso del pipeline: el bot de GitHub hizo un commit que cambia el tag de la imagen en values-dev.yaml al identificador de mi commit. Ese es el cambio que ArgoCD va a detectar.

**Anota este nuevo tag `sha-xxxxxxx`**, lo necesitas en la Parte 8.

### 7.7 ArgoCD sincroniza

**▶ HACER:** Ve a ArgoCD, entra en **catalogo-api-dev** y pulsa **REFRESH**.

**🎙 DECIR:**

> ArgoCD revisa el repositorio cada tres minutos; para no esperar, pulso Refresh. Detecta que Git cambió, sincroniza, y se ve cómo se crea un pod nuevo con la nueva imagen. Cuando el pod nuevo está listo, el anterior se elimina. Así no hay interrupción del servicio.

**▶ HACER:** En la Terminal 3:

```bash
kubectl -n catalogo-dev get pods
```

### 7.8 Comprobar el resultado

**▶ HACER:** El port-forward de la Terminal 2 se corta cuando muere el pod viejo. Ve a la **Terminal 2**, pulsa `Ctrl + C` y vuelve a ejecutar:

```bash
kubectl -n catalogo-dev port-forward svc/catalogo-api 8080:80
```

Vuelve a la Terminal 3:

```bash
clear && curl -s localhost:8080/info && echo && curl -s localhost:8080/
```

**🎙 DECIR:**

> Consulto de nuevo el servicio: la versión ahora es el identificador del commit que acabo de hacer, y aparece el campo novedad. Con un solo push, sin ninguna intervención manual, el cambio pasó por pruebas, construcción, publicación y despliegue en Kubernetes.

---

## PARTE 8 — Promoción a producción (≈ 1 min 30 s)

**▶ HACER:** En la Terminal 3, trae el commit que hizo el bot y mira el tag de dev:

```bash
git pull origin main && grep tag: helm/catalogo-api/values-dev.yaml helm/catalogo-api/values-prod.yaml
```

**🎙 DECIR:**

> Desarrollo ya tiene la versión nueva, pero producción sigue con la anterior. Para llevarla a producción, el proceso es explícito y controlado.

**▶ HACER:** En VS Code abre `helm/catalogo-api/values-prod.yaml`. En la línea `tag:`, pega el mismo valor que tiene dev (el `sha-xxxxxxx` que anotaste). Guarda con `Cmd + S`.

**🎙 DECIR:**

> Copio a producción el mismo tag que ya probé en desarrollo. Es exactamente la misma imagen; no se vuelve a construir.

**▶ HACER:** En la Terminal 3 (cambia `sha-xxxxxxx` por el valor real):

```bash
git commit -am "release(prod): promover catalogo-api sha-xxxxxxx" && git push origin main
```

**▶ HACER:** En ArgoCD vuelve a **Applications**. Pulsa **REFRESH** en **catalogo-api-prod**. Aparece en amarillo **OutOfSync**.

**🎙 DECIR:**

> ArgoCD detecta que producción no coincide con Git y la marca como fuera de sincronía, pero **no la despliega sola**, porque así lo definí. Alguien tiene que aprobarlo.

**▶ HACER:** Entra en **catalogo-api-prod** → **SYNC** → **SYNCHRONIZE**. Muestra cómo se actualizan las dos réplicas, una por una, hasta quedar en **Healthy** y **Synced**.

**🎙 DECIR:**

> Apruebo la sincronización. Se actualizan las dos réplicas una por una, sin que el servicio deje de responder.

**▶ HACER:** En la Terminal 3:

```bash
kubectl -n catalogo-prod port-forward svc/catalogo-api 8081:80 &
```

```bash
sleep 2 && curl -s localhost:8081/info && echo
```

**🎙 DECIR:**

> Producción ya responde con la misma versión que desarrollo, con el entorno marcado como prod.

**▶ HACER:** Muestra el autoescalador:

```bash
kubectl -n catalogo-prod get hpa,ingress
```

**🎙 DECIR:**

> Y en producción está activo el autoescalador, que mantiene entre dos y seis réplicas según el uso de CPU, y el Ingress que expone el servicio.

---

## PARTE 9 — Rollback (opcional, ≈ 30 s)

Hazlo solo si te sobra tiempo.

**🎙 DECIR:**

> Como todo está en Git, volver a una versión anterior es tan simple como revertir el commit de despliegue. ArgoCD aplica la versión anterior automáticamente. También se puede hacer desde la opción History and Rollback de ArgoCD.

**▶ HACER:** En ArgoCD, entra en **catalogo-api-dev** → botón **HISTORY AND ROLLBACK**. Muestra la lista de versiones desplegadas (no hace falta ejecutar el rollback).

---

## PARTE 10 — Cierre (≈ 45 s)

**▶ HACER:** Vuelve a la página principal del repositorio en GitHub (README).

**🎙 DECIR:**

> Para cerrar, un resumen de lo que construí:
> Un microservicio REST probado y dockerizado con una imagen multi-etapa, segura y multi-arquitectura.
> Un chart de Helm con valores por defecto y overrides por entorno.
> ArgoCD desplegado en el clúster, usando el repositorio Git como fuente, con desarrollo sincronizado automáticamente y producción con aprobación manual.
> Y un pipeline de GitHub Actions que, con cada commit en main, prueba, valida, construye, publica y dispara el despliegue.
>
> La solución es **escalable**, gracias a las réplicas y el autoescalador; **mantenible**, porque toda la configuración está parametrizada en un solo chart; y **trazable**, porque cada despliegue corresponde a un commit en Git.
>
> Todo el código y la documentación están en el repositorio. Muchas gracias.

**▶ HACER:** Detén la grabación (icono de detener en la barra superior de macOS).

---

## Después de grabar

1. Revisa el video completo una vez. Verifica que **no aparezca la contraseña de ArgoCD** ni pestañas personales.
2. Si hiciste pausas largas, córtalas en **iMovie** (selecciona el clip → `Cmd + B` para dividir → borra el trozo).
3. Exporta en 1080p (iMovie → Archivo → Compartir → Archivo).
4. Sube el video a **YouTube como "No listado"** o a **Google Drive** con permiso "Cualquier persona con el enlace".
5. Entrega: enlace del repositorio `https://github.com/jcobaleda/Trabajo-K8S` + enlace del video.

## Plan B si algo falla en vivo

| Problema | Qué hacer |
|---|---|
| `curl` no responde | El port-forward se cayó: `Ctrl + C` en la Terminal 2 y vuelve a ejecutarlo |
| El pipeline falla | Abre el job en rojo, muestra el error y explícalo; vuelve a lanzarlo con **Re-run jobs**. Ten un video de respaldo de una ejecución exitosa |
| ArgoCD no detecta el cambio | Pulsa **REFRESH**; si sigue igual, **REFRESH → Hard Refresh** |
| `git push` rechazado | Ejecuta `git pull --rebase origin main` y vuelve a hacer `git push origin main` |
| El pod nuevo queda en `ImagePullBackOff` | Revisa que el paquete `catalogo-api` en GitHub siga público |
