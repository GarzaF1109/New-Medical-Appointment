#!/bin/sh
# Arranque del contenedor de n8n: importa y publica el flujo versionado en el
# repo antes de iniciar el servidor, para que la app nunca dependa de un paso
# manual en la UI.
#
# n8n ejecuta la version PUBLICADA del flujo, que sale de su historial de
# versiones (versionId). Si se reimporta con el mismo versionId, n8n sigue
# corriendo el codigo viejo. Por eso el versionId se deriva del contenido del
# archivo: cualquier cambio produce una version nueva, y sin cambios se reusa.
set -e

SRC=/workflows/workflow_tormenta_avisos.json
TMP=/tmp/workflow_tormenta_avisos.json

node -e '
const fs = require("fs");
const crypto = require("crypto");
const raw = fs.readFileSync(process.argv[1]);
const workflow = JSON.parse(raw);
const h = crypto.createHash("sha256").update(raw).digest("hex");
workflow.versionId = [h.slice(0, 8), h.slice(8, 12), h.slice(12, 16), h.slice(16, 20), h.slice(20, 32)].join("-");
fs.writeFileSync(process.argv[2], JSON.stringify(workflow));
console.log("Flujo de avisos, version " + workflow.versionId);
' "$SRC" "$TMP"

n8n import:workflow --input="$TMP"
n8n publish:workflow --id=TormentaAvisos01
exec /docker-entrypoint.sh start
