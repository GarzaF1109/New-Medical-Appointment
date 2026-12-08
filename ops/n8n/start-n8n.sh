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

ID=TormentaAvisos01
WEBHOOK_PATH=app-clinica-avisos

# El flujo versionado usa una ruta de webhook propia (app-clinica-avisos), asi
# que las copias viejas importadas a mano con la ruta anterior
# (medical-appointment-notifications) no se tocan y pueden seguir activas.
#
# Solo se atienden duplicados de ESTE flujo: alguien que importe el JSON desde
# el editor crea otra copia (otro ID) con la misma ruta. n8n no admite dos
# flujos en una ruta: si la copia sigue publicada, o dejo su registro en
# webhook_entity, publicar el nuestro falla con "There is a conflict with one
# of the webhooks". Se despublica (no se borra: sigue visible en el editor).
if n8n export:workflow --all --output=/tmp/existentes.json >/dev/null 2>&1; then
  node -e '
  const all = require("/tmp/existentes.json");
  for (const w of all) {
    const usesPath = w.nodes.some((n) => n.type === "n8n-nodes-base.webhook" && n.parameters.path === process.argv[2]);
    if (w.id !== process.argv[1] && usesPath) console.log(w.id);
  }' "$ID" "$WEBHOOK_PATH" > /tmp/copias.txt
  while read -r copy; do
    echo "Despublicando copia vieja del flujo: $copy"
    n8n unpublish:workflow --id="$copy" || true
  done < /tmp/copias.txt
fi

# Registros huerfanos de esa ruta (solo con la base SQLite por defecto).
DB=/home/node/.n8n/database.sqlite
SQLITE=$(find /usr/local/lib/node_modules/n8n/node_modules -type d -path "*/node_modules/sqlite3" 2>/dev/null | head -n 1)
if [ -z "${DB_TYPE:-}" ] && [ -f "$DB" ] && [ -n "$SQLITE" ]; then
  node -e '
  const sqlite3 = require(process.argv[1]);
  const db = new sqlite3.Database(process.argv[2]);
  db.run("DELETE FROM webhook_entity WHERE webhookPath = ? AND workflowId <> ?", [process.argv[3], process.argv[4]], function (err) {
    if (err) console.log("No se pudo limpiar webhook_entity: " + err.message);
    else if (this.changes) console.log("Registros de webhook huerfanos eliminados: " + this.changes);
    db.close();
  });' "$SQLITE" "$DB" "$WEBHOOK_PATH" "$ID"
fi

n8n import:workflow --input="$TMP"
n8n publish:workflow --id="$ID"
exec /docker-entrypoint.sh start
