#!/usr/bin/env bash
# Adjunta un archivo (por ejemplo el reporte HTML de OWASP ZAP) en Telegram.
#
# Uso:
#   ops/telegram/send-file.sh <archivo> ["leyenda"]
#
# Mismas variables que notify.sh. Igual que notify.sh, nunca tumba el
# pipeline: si faltan credenciales, el archivo no existe o Telegram lo rechaza,
# avisa y sale con 0. Telegram acepta documentos de hasta 50 MB.
set -euo pipefail

# shellcheck source=ops/telegram/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

file="${1:?Uso: send-file.sh <archivo> [leyenda]}"
caption="${2:-}"

if [ ! -s "$file" ]; then
  echo "::notice::No hay archivo que adjuntar ($file); se omite."
  exit 0
fi

if ! telegram_load_credentials; then
  echo "Telegram no configurado; se omite el adjunto $(basename "$file")."
  exit 0
fi

# Telegram limita la leyenda a 1024 caracteres.
caption="${caption:0:1000}"

# --form-string: la leyenda trae nombres de rama, que nunca deben
# interpretarse como "@archivo" por curl.
if response=$(curl -sS --max-time 60 -X POST "$TELEGRAM_API/bot${TELEGRAM_BOT_TOKEN}/sendDocument" \
  --form-string "chat_id=${TELEGRAM_CHAT_ID}" \
  --form-string "caption=${caption}" \
  -F "document=@${file}"); then
  if grep -q '"ok":true' <<< "$response"; then
    echo "Adjunto enviado a Telegram: $(basename "$file")"
    exit 0
  fi
fi
echo "::warning::No se pudo adjuntar $(basename "$file") en Telegram: ${response:-sin respuesta}"
exit 0
