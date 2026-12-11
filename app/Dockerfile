# Imagen de la aplicación de demostración.
# Se construyen tres variantes a partir del mismo Dockerfile:
#   taller-app:v1  -> fondo azul
#   taller-app:v2  -> fondo verde
#   taller-app:v3  -> versión con FALLO (no expone /health, nunca queda Ready)
FROM nginx:1.27-alpine

ARG VERSION=v1
ARG COLOR=1e6fd9
ARG BROKEN=false

COPY default.conf /etc/nginx/conf.d/default.conf
COPY index.html /usr/share/nginx/html/index.html
# Monitor visual: consulta /version continuamente y pinta un cuadro por respuesta
COPY monitor.html /usr/share/nginx/html/monitor.html

RUN sed -i "s/__VERSION__/${VERSION}/g; s/__COLOR__/#${COLOR}/g" /usr/share/nginx/html/index.html \
 && echo "${VERSION}" > /usr/share/nginx/html/version \
 && if [ "${BROKEN}" != "true" ]; then echo "ok" > /usr/share/nginx/html/health; fi

EXPOSE 80
