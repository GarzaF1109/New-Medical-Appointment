#!/usr/bin/env bash
# Resume los reportes JSON de OWASP ZAP (los genera ops/zap/run-zap.sh):
# cuenta alertas por nivel de riesgo y lista las de riesgo medio o alto.
#
# Uso:  ./ops/zap/summarize.sh            (requiere jq)
#
# En GitHub Actions publica zap_high/zap_medium/zap_low/zap_info en
# $GITHUB_OUTPUT y una tabla en $GITHUB_STEP_SUMMARY.
set -euo pipefail

REPORT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/docs/security/zap-reports"
shopt -s nullglob
reports=("$REPORT_DIR"/api-report.json "$REPORT_DIR"/baseline-report.json)
existing=()
for r in "${reports[@]}"; do [ -f "$r" ] && existing+=("$r"); done

if [ "${#existing[@]}" -eq 0 ]; then
  echo "No hay reportes de ZAP en $REPORT_DIR"
  [ -n "${GITHUB_OUTPUT:-}" ] && echo "zap_status=sin-reportes" >> "$GITHUB_OUTPUT"
  exit 0
fi

# riskcode de ZAP: 3 alto, 2 medio, 1 bajo, 0 informativo.
count() {
  jq -s "[.[].site[]?.alerts[]? | select(.riskcode == \"$1\")] | length" "${existing[@]}"
}
high=$(count 3); medium=$(count 2); low=$(count 1); info=$(count 0)

notable=$(jq -rs '[.[].site[]?.alerts[]? | select((.riskcode|tonumber) >= 2)
  | "\(.riskdesc): \(.name)"] | unique | .[]' "${existing[@]}")

echo "ZAP -> alto: $high · medio: $medium · bajo: $low · informativo: $info"
[ -n "$notable" ] && printf '%s\n' "$notable"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "zap_status=ok"
    echo "zap_high=$high"
    echo "zap_medium=$medium"
    echo "zap_low=$low"
    echo "zap_info=$info"
  } >> "$GITHUB_OUTPUT"
fi

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "### 🛡️ OWASP ZAP"
    echo "| Alto | Medio | Bajo | Informativo |"
    echo "|---|---|---|---|"
    echo "| $high | $medium | $low | $info |"
    if [ -n "$notable" ]; then
      echo
      echo "Alertas de riesgo medio o alto:"
      printf '%s\n' "$notable" | sed 's/^/- /'
    fi
  } >> "$GITHUB_STEP_SUMMARY"
fi
