# Instalación del controlador de Argo Rollouts (v1.11.0)
kubectl create namespace argo-rollouts
# --server-side es necesario porque los CRD superan el límite de anotaciones de "kubectl apply" clásico
kubectl apply --server-side -n argo-rollouts -f https://github.com/argoproj/argo-rollouts/releases/download/v1.11.0/install.yaml

# Plugin de kubectl (Windows)
# Descargar: https://github.com/argoproj/argo-rollouts/releases/download/v1.11.0/kubectl-argo-rollouts-windows-amd64
# Renombrar a kubectl-argo-rollouts.exe y ubicarlo en una carpeta del PATH.
kubectl argo rollouts version
