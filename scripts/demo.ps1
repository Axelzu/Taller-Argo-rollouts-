# Demo guiada para la exposición.
# Uso (desde la carpeta del repositorio):   .\scripts\demo.ps1
# Cada paso espera a que presiones Enter y muestra en amarillo lo que puedes decir.
# -SinBlueGreen  omite la parte de Blue-Green
# -Auto          no espera Enter (solo para pruebas)
param([switch]$SinBlueGreen, [switch]$Auto)

$ErrorActionPreference = 'Continue'
Set-Location (Split-Path $PSScriptRoot -Parent)
if (Test-Path 'D:\minikube\bin') { $env:Path += ';D:\minikube\bin' }
$NS = 'taller-rollouts'
$MON = 'http://localhost:8001/api/v1/namespaces/taller-rollouts/services/{0}:80/proxy/monitor.html'
$INV = 'http://localhost:8001/api/v1/namespaces/taller-rollouts/services/{0}:80/proxy/'

function Titulo($t) { Write-Host ''; Write-Host ('=' * 70) -ForegroundColor Cyan; Write-Host "  $t" -ForegroundColor Cyan; Write-Host ('=' * 70) -ForegroundColor Cyan }
function Decir($t)  { Write-Host ''; Write-Host "QUE DECIR: $t" -ForegroundColor Yellow }
function Esperar($t = 'Presiona Enter para continuar') { if ($Auto) { Start-Sleep 2 } else { Write-Host ''; Read-Host ">> $t" | Out-Null } }
function Ejecutar($cmd) { Write-Host ''; Write-Host "PS> $cmd" -ForegroundColor Green; Invoke-Expression $cmd }
function Ver($ro) { Ejecutar "kubectl argo rollouts get rollout $ro -n $NS" }
function EsperarRO($ro, [scriptblock]$cond, $msg) {
  Write-Host "   (esperando: $msg ...)" -ForegroundColor DarkGray
  for ($i = 0; $i -lt 120; $i++) {
    $j = kubectl get rollout $ro -n $NS -o json | ConvertFrom-Json
    if (& $cond $j) { return }
    Start-Sleep 2
  }
  Write-Host '   (tardó más de lo normal, continúo igual)' -ForegroundColor DarkGray
}

# ---------------------------------------------------------------- preparación
Titulo 'PREPARACION (hazlo ANTES de exponer)'
docker version --format '{{.Server.Version}}' *> $null
if ($LASTEXITCODE -ne 0) {
  Write-Host 'Iniciando Docker Desktop...'
  Start-Process 'C:\Program Files\Docker\Docker\Docker Desktop.exe'
  do { Start-Sleep 5; docker version --format '{{.Server.Version}}' *> $null } until ($LASTEXITCODE -eq 0)
}
minikube status *> $null
if ($LASTEXITCODE -ne 0) { Write-Host 'Iniciando minikube...'; minikube start }
kubectl -n argo-rollouts rollout status deploy/argo-rollouts --timeout=180s | Out-Null

if (-not (minikube image ls | Select-String 'taller-app:v3')) { Write-Host 'Construyendo imágenes...'; & .\scripts\build-images.ps1 }

Write-Host 'Dejando todo en el estado inicial (v1)...'
kubectl apply -f k8s/namespace.yaml | Out-Null
kubectl delete rollout app-canary app-bluegreen -n $NS --ignore-not-found --wait=true | Out-Null
kubectl delete rs -n $NS --all --wait=true | Out-Null
kubectl apply -f k8s/canary/ -f k8s/bluegreen/ | Out-Null
EsperarRO app-canary { param($j) $j.status.phase -eq 'Healthy' -and $j.status.readyReplicas -eq 5 } 'Canary con 5 pods v1'
EsperarRO app-bluegreen { param($j) $j.status.phase -eq 'Healthy' } 'Blue-Green con v1'

# proxy (para el monitor) y dashboard, solo si no están abiertos
if (-not (Get-NetTCPConnection -LocalPort 8001 -State Listen -ErrorAction SilentlyContinue)) { Start-Process -WindowStyle Hidden kubectl -ArgumentList 'proxy', '--port=8001' }
if (-not (Get-NetTCPConnection -LocalPort 3100 -State Listen -ErrorAction SilentlyContinue)) { Start-Process -WindowStyle Hidden kubectl -ArgumentList 'argo', 'rollouts', 'dashboard', '-p', '3100' }
Start-Sleep 4
if (-not $Auto) {
  Start-Process ($INV -f 'app-canary')
  Start-Process ($MON -f 'app-canary')
  Start-Process 'http://localhost:3100/rollouts/rollout/taller-rollouts/app-canary'
}
Write-Host ''
Write-Host 'Listo. Se abrieron 3 pestañas: el INVENTARIO, el MONITOR de colores y el DASHBOARD de Argo.' -ForegroundColor Green
Write-Host 'Pon la terminal y el navegador lado a lado.' -ForegroundColor Green
Esperar 'Cuando empieces a exponer, presiona Enter'

# ---------------------------------------------------------------- 1. estado inicial
Titulo 'PASO 1 - Estado inicial: v1 (azul)'
Ver app-canary
Decir 'La aplicacion es un sistema de inventario (TecnoStock). La version 1 (azul) solo lista los productos. Esta desplegada con un Rollout, no un Deployment, con 5 pods. En el monitor cada cuadro es una peticion: todo es azul, todos los usuarios usan v1.'
Esperar

# ---------------------------------------------------------------- 2. 20 %
Titulo 'PASO 2 - Liberar v2 (verde): primer 20 %'
Ejecutar "kubectl argo rollouts set image app-canary app=taller-app:v2 -n $NS"
EsperarRO app-canary { param($j) $j.status.phase -eq 'Paused' -and $j.status.currentStepIndex -eq 1 -and $j.status.readyReplicas -eq 5 -and $j.status.replicas -eq 5 } 'etapa 20 %'
Ver app-canary
Decir 'La version 2 del inventario agrega buscador, valor del inventario y alerta de stock bajo. Argo NO la manda a todos: creo 1 pod de v2 y dejo 4 de v1, o sea 20 %. En el monitor aparecen cuadros verdes, mas o menos 1 de cada 5. Si recargo el inventario varias veces, a veces sale la v1 azul y a veces la v2 verde. El estado es Paused: espera a que alguien valide.'
Esperar 'Presiona Enter para PROMOVER al 40 %'

# ---------------------------------------------------------------- 3. 40 %
Titulo 'PASO 3 - Promocion manual: 40 %'
Ejecutar "kubectl argo rollouts promote app-canary -n $NS"
EsperarRO app-canary { param($j) $j.status.currentStepIndex -eq 3 -and $j.status.updatedReplicas -eq 2 -and $j.status.readyReplicas -eq 5 -and $j.status.replicas -eq 5 } 'etapa 40 %'
Ver app-canary
Decir 'Promover es la validacion manual: yo decido avanzar. Ahora son 2 pods v2 y 3 v1 (40 %). Esta pausa dura 2 minutos: si no hago nada avanza sola. Para no esperar, la promuevo.'
Esperar 'Presiona Enter para PROMOVER al 60 %'

# ---------------------------------------------------------------- 4. 60 %
Titulo 'PASO 4 - 60 %'
Ejecutar "kubectl argo rollouts promote app-canary -n $NS"
EsperarRO app-canary { param($j) $j.status.currentStepIndex -eq 5 -and $j.status.updatedReplicas -eq 3 -and $j.status.readyReplicas -eq 5 -and $j.status.replicas -eq 5 } 'etapa 60 %'
Ver app-canary
Decir '3 pods v2 y 2 v1: 60 %. En el monitor ya predomina el verde. Cada etapa sube de 20 en 20.'
Esperar 'Presiona Enter para PROMOVER al 80 %'

# ---------------------------------------------------------------- 5. 80 %
Titulo 'PASO 5 - 80 %'
Ejecutar "kubectl argo rollouts promote app-canary -n $NS"
EsperarRO app-canary { param($j) $j.status.currentStepIndex -eq 7 -and $j.status.updatedReplicas -eq 4 -and $j.status.readyReplicas -eq 5 -and $j.status.replicas -eq 5 } 'etapa 80 %'
Ver app-canary
Decir '80 %. Aqui hay otra pausa indefinida: es la ultima revision antes de pasar a todos los usuarios.'
Esperar 'Presiona Enter para la PROMOCION FINAL (100 %)'

# ---------------------------------------------------------------- 6. 100 %
Titulo 'PASO 6 - Promocion final: 100 %'
Ejecutar "kubectl argo rollouts promote app-canary -n $NS"
EsperarRO app-canary { param($j) $j.status.phase -eq 'Healthy' -and $j.status.replicas -eq 5 } '100 %'
Ver app-canary
Decir 'Healthy: v2 es la nueva version estable y todo el monitor esta verde. La actualizacion termino sin cortar el servicio.'
Esperar 'Presiona Enter para SIMULAR UN PROBLEMA (v3)'

# ---------------------------------------------------------------- 7. fallo
Titulo 'PASO 7 - Simular un problema: v3 con error (rojo)'
Ejecutar "kubectl argo rollouts set image app-canary app=taller-app:v3 -n $NS"
EsperarRO app-canary { param($j) $j.status.phase -eq 'Paused' -and $j.status.currentStepIndex -eq 1 -and $j.status.readyReplicas -eq 5 -and $j.status.replicas -eq 5 } 'v3 al 20 %'
Ver app-canary
Decir 'Desplegue la v3, que tiene un error interno. Kubernetes la ve sana, asi que Argo le da el 20 % del trafico. Miren el monitor: aparecen cuadros ROJOS, son usuarios que reciben error 500. Si recargo el inventario (F5) algunas veces sale la pagina de Error 500. Como el Rollout esta en pausa, solo el 20 % de los usuarios se ve afectado.'
Esperar 'Presiona Enter para hacer el ROLLBACK (abort)'

# ---------------------------------------------------------------- 8. rollback
Titulo 'PASO 8 - Rollback: abort + undo'
Ejecutar "kubectl argo rollouts abort app-canary -n $NS"
EsperarRO app-canary { param($j) $j.status.phase -eq 'Degraded' } 'abort'
Ver app-canary
Decir 'abort cancela la actualizacion: apaga el pod de v3 y todo el trafico vuelve a la version estable (v2). En el monitor el rojo deja de aparecer y todo vuelve a verde. Queda en Degraded como aviso de que algo se cancelo.'
Esperar 'Presiona Enter para el UNDO'
Ejecutar "kubectl argo rollouts undo app-canary -n $NS"
EsperarRO app-canary { param($j) $j.status.phase -eq 'Healthy' } 'undo'
Ver app-canary
Decir 'undo vuelve a la version anterior (v2). El Rollout queda Healthy otra vez. Asi se hace un rollback.'

if ($SinBlueGreen) { Titulo 'FIN DE LA DEMO'; return }
Esperar 'Presiona Enter para la parte BLUE-GREEN'

# ---------------------------------------------------------------- 9. blue-green
Titulo 'PASO 9 - Blue-Green: v2 en preview'
if (-not $Auto) { Start-Process ($INV -f 'app-bluegreen-active'); Start-Process ($INV -f 'app-bluegreen-preview'); Start-Process ($MON -f 'app-bluegreen-active'); Start-Process ($MON -f 'app-bluegreen-preview') }
Ejecutar "kubectl argo rollouts set image app-bluegreen app=taller-app:v2 -n $NS"
EsperarRO app-bluegreen { param($j) $j.status.phase -eq 'Paused' -and $j.status.readyReplicas -ge 2 } 'v2 en preview'
Start-Sleep 3
Ver app-bluegreen
Decir 'En Blue-Green hay 2 servicios. ACTIVE es el que usan los usuarios: el inventario sigue en v1 (azul). PREVIEW tiene el inventario v2 (verde) para probar el buscador y la alerta de stock antes de liberarlo. Las dos versiones estan completas al mismo tiempo.'
Esperar 'Presiona Enter para PROMOVER (cambiar a v2)'

Titulo 'PASO 10 - Blue-Green: promocion'
Ejecutar "kubectl argo rollouts promote app-bluegreen -n $NS"
EsperarRO app-bluegreen { param($j) $j.status.phase -eq 'Healthy' } 'promocion'
Ver app-bluegreen
Decir 'Al promover, ACTIVE cambia a v2 de golpe (no por porcentajes como en Canary). La v1 se mantiene 30 segundos por si hay que volver.'
Esperar 'Presiona Enter para el ROLLBACK de Blue-Green'

Titulo 'PASO 11 - Blue-Green: rollback'
EsperarRO app-bluegreen { param($j) $j.status.replicas -eq 2 } 'que la v1 anterior termine de apagarse (30 s)'
Ejecutar "kubectl argo rollouts undo app-bluegreen -n $NS"
EsperarRO app-bluegreen { param($j) $j.status.phase -eq 'Paused' -and $j.status.readyReplicas -ge 2 } 'v1 en preview'
Ejecutar "kubectl argo rollouts promote app-bluegreen -n $NS"
EsperarRO app-bluegreen { param($j) $j.status.phase -eq 'Healthy' } 'v1 activa'
Ver app-bluegreen
Decir 'undo pone la v1 en preview y al promover vuelve a ser la activa: el rollback en Blue-Green es instantaneo.'

Titulo 'FIN DE LA DEMO'
