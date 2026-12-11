# Imagen del sistema de inventario "TecnoStock".
# Se construyen tres versiones a partir del mismo Dockerfile:
#   taller-app:v1  -> inventario básico (lista de productos), color azul
#   taller-app:v2  -> agrega buscador, valor total y alerta de stock bajo, color verde
#   taller-app:v3  -> versión CON FALLO: pasa la comprobación de salud y recibe
#                     tráfico, pero responde HTTP 500 (error visible en rojo)
FROM nginx:1.27-alpine

ARG VERSION=v1
ARG COLOR=1e6fd9
ARG BROKEN=false

COPY default.conf /etc/nginx/conf.d/default.conf
COPY broken.conf /tmp/broken.conf
COPY index.html /usr/share/nginx/html/index.html
COPY error500.html /usr/share/nginx/html/error500.html
COPY productos.json /usr/share/nginx/html/api/productos.json
# Monitor visual: consulta /version continuamente y pinta un cuadro por respuesta
COPY monitor.html /usr/share/nginx/html/monitor.html

RUN V2=true; if [ "${VERSION}" = "v1" ]; then V2=false; fi \
 && sed -i "s/__VERSION__/${VERSION}/g; s/__COLOR__/#${COLOR}/g; s/__V2__/${V2}/g" /usr/share/nginx/html/index.html \
 && echo "${VERSION}" > /usr/share/nginx/html/version \
 && echo "ok" > /usr/share/nginx/html/health \
 && if [ "${BROKEN}" = "true" ]; then mv /tmp/broken.conf /etc/nginx/conf.d/default.conf; else rm /tmp/broken.conf; fi

EXPOSE 80
