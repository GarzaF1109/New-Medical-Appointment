#!/usr/bin/env bash
# Envia un mensaje de texto a Telegram con la Bot API.
#
# Uso:
#   ops/telegram/notify.sh "texto"        # o bien:  echo "texto" | ops/telegram/notify.sh
#
# Variables:
#   TELEGRAM_BOT_TOKEN  token que entrega @BotFather          (secreto)
#   TELEGRAM_CHAT_ID    chat, grupo o canal que recibe avisos (secreto)
#   TELEGRAM_API_URL    opcional, para apuntar a un simulador en pruebas
#
# Sin credenciales NO falla: avisa y sale con 0, para que un fork o un PR
# externo (que no reciben secretos) no tumben el pipeline por la notificacion.
# Se envia texto plano a proposito: los nombres de rama o los mensajes de
# commit traen caracteres que romperian el modo HTML/Markdown de Telegram.
set -euo pipefail

# shellcheck source=ops/telegram/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

text="${1:-$(cat)}"

if ! telegram_load_credentials; then
  echo "Telegram no configurado (faltan TELEGRAM_BOT_TOKEN/TELEGRAM_CHAT_ID); se omite el aviso:"
  echo "$text"
  exit 0
fi

# Telegram corta los mensajes en 4096 caracteres.
text="${text:0:4000}"

if response=$(curl -sS --max-time 15 -X POST "$TELEGRAM_API/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
  --data-urlencode "chat_id=${TELEGRAM_CHAT_ID}" \
  --data-urlencode "text=${text}" \
  --data-urlencode "disable_web_page_preview=true"); then
  if grep -q '"ok":true' <<< "$response"; then
    echo "Aviso enviado a Telegram"
    exit 0
  fi
fi
# El token nunca se imprime: solo la respuesta de Telegram.
echo "::warning::No se pudo enviar el aviso a Telegram: ${response:-sin respuesta}"
exit 0
