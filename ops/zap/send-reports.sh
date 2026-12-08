#!/usr/bin/env bash
# Adjunta en Telegram los reportes HTML de OWASP ZAP (API scan y baseline).
#
# Uso:
#   ops/zap/send-reports.sh [directorio] ["contexto para la leyenda"]
#
# El directorio por defecto es docs/security/zap-reports/, donde los deja
# run-zap.sh. Si ZAP no corrio, no hay nada que adjuntar y sale sin error.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
dir="${1:-$ROOT_DIR/docs/security/zap-reports}"
context="${2:-}"
send="$ROOT_DIR/ops/telegram/send-file.sh"

declare -A titles=(
  [api-report.html]="API scan (contrato OpenAPI)"
  [baseline-report.html]="Baseline (interfaz web)"
)

for name in api-report.html baseline-report.html; do
  caption="🛡️ Reporte OWASP ZAP · ${titles[$name]}"
  [ -n "$context" ] && caption="$caption"$'\n'"$context"
  bash "$send" "$dir/$name" "$caption"
done
