# Construye las tres imágenes y las carga en minikube.
docker build -t taller-app:v1 --build-arg VERSION=v1 --build-arg COLOR=1e6fd9 ./app
docker build -t taller-app:v2 --build-arg VERSION=v2 --build-arg COLOR=1f9d55 ./app
docker build -t taller-app:v3 --build-arg VERSION=v3 --build-arg COLOR=c0392b --build-arg BROKEN=true ./app
minikube image load taller-app:v1
minikube image load taller-app:v2
minikube image load taller-app:v3
