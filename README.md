# Taller Argo Rollouts – Despliegue progresivo (Canary y Blue-Green)

Tarea individual: implementación de despliegues progresivos en Kubernetes con **Argo Rollouts**, usando las estrategias **Canary** (incrementos de 20 %) y **Blue-Green**, con promoción manual y rollback.

**Autor:** Alexander Cahueñas

## Requisitos cumplidos

| # | Condición | Implementación |
|---|-----------|----------------|
| 1 | Usar `Rollout` en lugar de `Deployment` | `k8s/canary/rollout.yaml`, `k8s/bluegreen/rollout.yaml` |
| 2 | Canary con incrementos de 20 % | `setWeight: 20 → 40 → 60 → 80 → 100` (5 réplicas) |
| 3 | Pausas entre etapas | Un paso `pause` después de cada `setWeight` |
| 4 | Duración de pausa para validar | `pause: {}` (indefinida) en 20 % y 80 %; `pause: {duration: 2m}` en 40 % y 60 % |
| 5 | Imágenes diferenciadas v1 / v2 | `taller-app:v1` (azul), `taller-app:v2` (verde), `taller-app:v3` (con fallo) |
| 6 | Promoción manual | `kubectl argo rollouts promote` / `autoPromotionEnabled: false` |
| 7 | Rollback | `kubectl argo rollouts abort` + `kubectl argo rollouts undo` |

## Aplicación

Sistema de inventario sencillo **TecnoStock** (nginx):

| Versión | Color | Qué tiene |
|---|---|---|
| v1 | Azul | Lista de productos con stock y precio |
| v2 | Verde | Agrega buscador, valor del inventario y alerta de stock bajo |
| v3 | Rojo | Con fallo: recibe tráfico pero responde Error 500 (en el monitor se ve en rojo) |

El pie de página muestra qué pod respondió. Inventario: `http://localhost:8001/api/v1/namespaces/taller-rollouts/services/app-canary:80/proxy/`

## Estructura

```
app/                  Inventario TecnoStock: Dockerfile, index.html, productos.json (API),
                      monitor visual (monitor.html) y nginx (default.conf)
k8s/namespace.yaml    Namespace taller-rollouts
k8s/curl-pod.yaml     Pod auxiliar para generar tráfico de prueba
k8s/canary/           Rollout Canary + Service
k8s/bluegreen/        Rollout Blue-Green + Services active / preview
scripts/              Instalación de Argo Rollouts, build de imágenes, tráfico
capturas/             Evidencias del proceso
informe/              Informe final (.docx)
```

## Entorno

- minikube v1.39.0 (driver Docker) – Kubernetes v1.37.0
- Argo Rollouts v1.11.0 + plugin `kubectl argo rollouts` v1.11.0

## Demo guiada (exposición)

```powershell
.\scripts\demo.ps1              # Canary + rollback + Blue-Green, avanza con Enter
.\scripts\demo.ps1 -SinBlueGreen # versión corta
```

El script enciende Docker/minikube si hace falta, deja todo en v1, abre el monitor y el dashboard, y en cada paso muestra lo que se está haciendo.

## Pasos

### 1. Instalar Argo Rollouts

```powershell
kubectl create namespace argo-rollouts
kubectl apply --server-side -n argo-rollouts -f https://github.com/argoproj/argo-rollouts/releases/download/v1.11.0/install.yaml
kubectl argo rollouts version
```

### 2. Construir las imágenes y cargarlas en minikube

```powershell
./scripts/build-images.ps1
```

### 3. Canary

```powershell
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/canary/
kubectl apply -f k8s/curl-pod.yaml

# Nueva versión
kubectl argo rollouts set image app-canary app=taller-app:v2 -n taller-rollouts
kubectl argo rollouts get rollout app-canary -n taller-rollouts --watch

# Validar tráfico (qué versión responde)
kubectl exec -n taller-rollouts curl -- sh -c 'for i in $(seq 1 50); do curl -s http://app-canary/version; done | sort | uniq -c'

# Promoción manual (en las pausas indefinidas de 20 % y 80 %)
kubectl argo rollouts promote app-canary -n taller-rollouts
```

### 4. Rollback (simulación de un problema)

```powershell
# v3 recibe el 20 % del tráfico y responde Error 500: en el monitor aparecen cuadros rojos
kubectl argo rollouts set image app-canary app=taller-app:v3 -n taller-rollouts

# Abortar: todo el tráfico vuelve a la versión estable
kubectl argo rollouts abort app-canary -n taller-rollouts

# Volver a la revisión anterior
kubectl argo rollouts undo app-canary -n taller-rollouts
```

### 5. Blue-Green

```powershell
kubectl apply -f k8s/bluegreen/
kubectl argo rollouts set image app-bluegreen app=taller-app:v2 -n taller-rollouts
# v2 queda en preview y v1 sigue activa hasta promover
kubectl argo rollouts promote app-bluegreen -n taller-rollouts
# Rollback
kubectl argo rollouts undo app-bluegreen -n taller-rollouts
kubectl argo rollouts promote app-bluegreen -n taller-rollouts
```

### Dashboard y monitor visual

```powershell
kubectl argo rollouts dashboard   # http://localhost:3100
kubectl proxy --port=8001
```

Monitor de colores (un cuadro por respuesta: azul = v1, verde = v2, rojo = v3):

- Canary: http://localhost:8001/api/v1/namespaces/taller-rollouts/services/app-canary:80/proxy/monitor.html
- Blue-Green: cambiar `app-canary` por `app-bluegreen-active` o `app-bluegreen-preview`

## Resultados Canary (monitor visual, últimas 200 respuestas)

| Peso | Pods v2 / v1 | Tráfico v2 |
|------|--------------|------------|
| 20 % | 1 / 4 | 21 % |
| 40 % | 2 / 3 | 39 % |
| 60 % | 3 / 2 | 63 % |
| 80 % | 4 / 1 | 83 % |
| 100 % | 5 / 0 | 100 % |
