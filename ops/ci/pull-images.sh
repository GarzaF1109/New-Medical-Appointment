#!/usr/bin/env bash
# Descarga las imagenes de terceros de docker compose (postgres, n8n) con
# reintentos. Un corte de red momentaneo con un registro externo (paso con
# docker.n8n.io: "connection timed out") no debe poner el pipeline en rojo.
#
# Uso:  bash ops/ci/pull-images.sh   (antes de "docker compose up")
set -euo pipefail

for attempt in 1 2 3; do
  if docker compose pull --quiet --ignore-buildable; then
    echo "Imagenes descargadas (intento $attempt)"
    exit 0
  fi
  echo "::warning::Fallo la descarga de imagenes (intento $attempt de 3); reintentando en $((attempt * 15)) s"
  sleep $((attempt * 15))
done

echo "::error::No se pudieron descargar las imagenes tras 3 intentos"
exit 1
