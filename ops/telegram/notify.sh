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

text="${1:-$(cat)}"

# Al pegar un secreto en GitHub es facil arrastrar un espacio, un salto de
# linea o comillas; con eso la URL queda mal formada y curl la rechaza
# ("URL rejected: Malformed input"). Se limpian antes de usarlos.
clean() { printf '%s' "$1" | tr -d "[:space:]\"'\`"; }
TELEGRAM_BOT_TOKEN=$(clean "${TELEGRAM_BOT_TOKEN:-}")
TELEGRAM_CHAT_ID=$(clean "${TELEGRAM_CHAT_ID:-}")

if [ -z "${TELEGRAM_BOT_TOKEN:-}" ] || [ -z "${TELEGRAM_CHAT_ID:-}" ]; then
  echo "Telegram no configurado (faltan TELEGRAM_BOT_TOKEN/TELEGRAM_CHAT_ID); se omite el aviso:"
  echo "$text"
  exit 0
fi

# Diagnostico sin revelar el secreto: un token de BotFather es "<digitos>:<texto>".
if ! [[ "$TELEGRAM_BOT_TOKEN" =~ ^[0-9]+:[A-Za-z0-9_-]+$ ]]; then
  echo "::warning::TELEGRAM_BOT_TOKEN no tiene el formato de BotFather (<numeros>:<texto>, ${#TELEGRAM_BOT_TOKEN} caracteres). Revise que se haya pegado solo el token."
fi
if ! [[ "$TELEGRAM_CHAT_ID" =~ ^-?[0-9]+$ ]]; then
  echo "::warning::TELEGRAM_CHAT_ID no es un numero (por ejemplo 6516608534 o -100...)."
fi

api="${TELEGRAM_API_URL:-https://api.telegram.org}"
# Telegram corta los mensajes en 4096 caracteres.
text="${text:0:4000}"

if response=$(curl -sS --max-time 15 -X POST "$api/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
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
