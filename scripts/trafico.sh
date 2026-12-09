#!/bin/sh
# Uso (dentro del pod curl): sh trafico.sh <servicio> [peticiones]
SVC=${1:-app-canary}; N=${2:-20}
i=0; while [ $i -lt $N ]; do curl -s http://$SVC/version; i=$((i+1)); done | sort | uniq -c
