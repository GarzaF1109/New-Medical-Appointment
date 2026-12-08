# shellcheck shell=bash
# Funciones comunes de los scripts de Telegram (se carga con "source").
#
# telegram_load_credentials: limpia TELEGRAM_BOT_TOKEN y TELEGRAM_CHAT_ID y
# devuelve 1 si falta alguno. Al pegar un secreto en GitHub es facil arrastrar
# un espacio, un salto de linea o comillas; con eso la URL queda mal formada y
# curl la rechaza ("URL rejected: Malformed input").

telegram_clean() { printf '%s' "$1" | tr -d "[:space:]\"'\`"; }

telegram_load_credentials() {
  TELEGRAM_BOT_TOKEN=$(telegram_clean "${TELEGRAM_BOT_TOKEN:-}")
  TELEGRAM_CHAT_ID=$(telegram_clean "${TELEGRAM_CHAT_ID:-}")
  # Se usa en los scripts que cargan este archivo.
  # shellcheck disable=SC2034
  TELEGRAM_API="${TELEGRAM_API_URL:-https://api.telegram.org}"

  if [ -z "$TELEGRAM_BOT_TOKEN" ] || [ -z "$TELEGRAM_CHAT_ID" ]; then
    return 1
  fi

  # Diagnostico sin revelar el secreto: un token de BotFather es "<digitos>:<texto>".
  if ! [[ "$TELEGRAM_BOT_TOKEN" =~ ^[0-9]+:[A-Za-z0-9_-]+$ ]]; then
    echo "::warning::TELEGRAM_BOT_TOKEN no tiene el formato de BotFather (<numeros>:<texto>, ${#TELEGRAM_BOT_TOKEN} caracteres). Revise que se haya pegado solo el token."
  fi
  if ! [[ "$TELEGRAM_CHAT_ID" =~ ^-?[0-9]+$ ]]; then
    echo "::warning::TELEGRAM_CHAT_ID no es un numero (por ejemplo 6516608534 o -100...)."
  fi
  return 0
}
