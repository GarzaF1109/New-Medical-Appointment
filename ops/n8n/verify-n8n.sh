#!/usr/bin/env bash
# Comprueba que n8n se usa de verdad: genera eventos de citas por la API real
# (paciente -> doctor -> cita -> reagendado -> cancelacion) y verifica que n8n
# los recibio, los clasifico bien y los proceso, leyendo la huella
# "[N8N EVENTO]" que deja el flujo en su bitacora.
#
# Uso (con la pila arriba: docker compose up -d):
#   ./ops/n8n/verify-n8n.sh
#
# En GitHub Actions ademas escribe el resultado en el resumen del job
# ($GITHUB_STEP_SUMMARY) y en las salidas del paso ($GITHUB_OUTPUT).
set -euo pipefail

API="${API_URL:-http://localhost:8000}"
N8N="${N8N_URL:-http://localhost:5678}"
EXPECTED_EVENTS=3
EXPECTED_SEQUENCE="CITA_NUEVA,CITA_REAGENDADA,CITA_CANCELADA"

fail() {
  echo "ERROR: $*" >&2
  echo "---- bitacora de n8n (ultimas 40 lineas) ----" >&2
  docker compose logs --no-color --tail 40 n8n >&2 || true
  [ -n "${GITHUB_OUTPUT:-}" ] && { echo "n8n_status=fallo"; echo "n8n_events=0"; } >> "$GITHUB_OUTPUT"
  exit 1
}

wait_for() {  # wait_for <url> <nombre>
  for _ in $(seq 1 60); do
    curl -fs "$1" >/dev/null 2>&1 && return 0
    sleep 2
  done
  fail "$2 no respondio en $1"
}

count_events() {
  docker compose logs --no-color n8n 2>/dev/null \
    | grep -c "\[N8N EVENTO\].*recibido de medical_appointment_app" || true
}

json_id() {  # Primer "id" numerico del JSON recibido por stdin.
  sed -n 's/^{"id":\([0-9]*\).*/\1/p'
}

post() {  # post <metodo> <ruta> [cuerpo]
  curl -fsS -X "$1" "$API$2" -H 'content-type: application/json' ${3:+-d "$3"}
}

echo "==> Esperando backend y n8n"
wait_for "$API/health" "El backend"
wait_for "$N8N/healthz" "n8n"
# El webhook se registra despues de que /healthz responde (en un runner de
# GitHub, decenas de segundos despues). Mientras no este activo, n8n contesta
# 404 y el aviso se pierde, asi que se sondea con un evento marcado como
# prueba (el flujo lo procesa pero no lo envia por Telegram).
webhook_ready=false
for _ in $(seq 1 90); do
  code=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$N8N/webhook/medical-appointment-notifications" \
    -H 'content-type: application/json' \
    -d '{"recipient_phone":"0000000000","message":"sondeo","source":"verificador-n8n"}') || true
  if [ "$code" = "200" ]; then webhook_ready=true; break; fi
  sleep 2
done
$webhook_ready || fail "el webhook de n8n no se activo (ultimo HTTP $code)"

before=$(count_events)

# Solo letras: el dominio rechaza digitos en los nombres de personas.
suffix=$(date +%s | tr '0-9' 'abcdefghij')
day=$(date -d '+30 days' +%F 2>/dev/null || date -v+30d +%F)

echo "==> Generando eventos de cita por la API"
patient=$(post POST /api/v1/patients \
  "{\"fullName\":\"Paciente Verificacion $suffix\",\"birthDate\":\"1990-01-01\",\"phone\":\"8112345678\"}" | json_id)
doctor=$(post POST /api/v1/doctors \
  "{\"fullName\":\"Doctora Automatizacion $suffix\",\"speciality\":\"Medicina General\"}" | json_id)
[ -n "$patient" ] && [ -n "$doctor" ] || fail "no se pudieron crear paciente y doctor"

appointment=$(post POST /api/v1/appointments \
  "{\"patientId\":$patient,\"doctorId\":$doctor,\"date\":\"$day\",\"startTime\":\"10:00:00\",\"durationMinutes\":30,\"reason\":\"Revision automatica del flujo de avisos con n8n\"}" \
  | json_id)
[ -n "$appointment" ] || fail "no se pudo agendar la cita"
# Solo agendar, reagendar y cancelar avisan al paciente (confirmar no).
post PATCH "/api/v1/appointments/$appointment" '{"startTime":"11:00:00"}' >/dev/null
post PUT "/api/v1/appointments/$appointment/cancellation" >/dev/null
echo "    cita #$appointment agendada, reagendada y cancelada"

echo "==> Esperando a que n8n procese los $EXPECTED_EVENTS eventos"
received=0
for _ in $(seq 1 30); do
  received=$(( $(count_events) - before ))
  [ "$received" -ge "$EXPECTED_EVENTS" ] && break
  sleep 1
done

# Limpieza: la cita y las personas de prueba no deben quedar en la agenda.
curl -fs -X DELETE "$API/api/v1/appointments/$appointment" >/dev/null || true
curl -fs -X DELETE "$API/api/v1/patients/$patient" >/dev/null || true
curl -fs -X DELETE "$API/api/v1/doctors/$doctor" >/dev/null || true

events=$(docker compose logs --no-color n8n | { grep -o "\[N8N EVENTO\] [A-Z_]*" || true; } \
  | tail -n "$EXPECTED_EVENTS" | sed 's/\[N8N EVENTO\] //' | paste -sd ',' -)
telegram=$(docker compose logs --no-color n8n | { grep -o "\[TELEGRAM\] [^']*" || true; } | tail -n 1)
accepted=$(docker compose logs --no-color backend | grep -c "\[N8N\] Notificacion aceptada" || true)

echo "    eventos procesados por n8n: $received/$EXPECTED_EVENTS ($events)"
echo "    avisos aceptados por el webhook (segun el backend): $accepted"
echo "    canal Telegram: ${telegram:-omitido (sin TELEGRAM_BOT_TOKEN en n8n)}"

[ "$received" -ge "$EXPECTED_EVENTS" ] || fail "n8n proceso $received de $EXPECTED_EVENTS eventos"
[ "$events" = "$EXPECTED_SEQUENCE" ] \
  || fail "n8n clasifico los eventos como '$events'; se esperaba '$EXPECTED_SEQUENCE'"

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "### 🔁 Orquestacion con n8n"
    echo "| Comprobacion | Resultado |"
    echo "|---|---|"
    echo "| Eventos procesados por el flujo | ✅ $received/$EXPECTED_EVENTS ($events) |"
    echo "| Avisos aceptados por el webhook | $accepted |"
    echo "| Canal Telegram | ${telegram:-omitido (sin token)} |"
  } >> "$GITHUB_STEP_SUMMARY"
fi
[ -n "${GITHUB_OUTPUT:-}" ] && { echo "n8n_status=ok"; echo "n8n_events=$received"; } >> "$GITHUB_OUTPUT"

echo "OK: n8n recibio y proceso los avisos de la app"
