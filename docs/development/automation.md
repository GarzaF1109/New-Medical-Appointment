# Flujo automatizado: PRs, CI, monitoreo y avisos por Telegram

Decision y motivos: [ADR-009](../architecture/decisions/ADR-009-flujo-automatizado-con-telegram.md).

```
git push feature/x ──▶ auto-pr.yml ──▶ abre PR ──▶ 📲 "PR lanzado"
                                   └─▶ ci.yml
ci.yml:  secretos (gitleaks) · lint/formato (ruff) · tipos (mypy, tsc)
         pruebas unitarias (pytest, Vitest) · build · imagenes Docker
         E2E (Playwright) · verificacion de n8n · OWASP ZAP
         └─▶ reporte ──▶ resumen de la corrida + 📲 Telegram
pr-notify.yml:  abierto · listo · aprobado · cambios pedidos · fusionado ──▶ 📲
monitoring.yml (diario 07:00): salud/latencia · n8n · secretos
         dependencias vulnerables · ZAP ──▶ 📲 reporte de monitoreo
App:  cita agendada/reagendada/cancelada ──▶ backend ──▶ n8n ──▶ 📲 Telegram
```

## 1. Crear el bot de Telegram (una vez)

1. En Telegram, abra **@BotFather** y envie `/newbot`. Elija nombre y usuario;
   BotFather responde con el **token** (`123456789:AA...`). Es un secreto.
2. Cree un grupo para el equipo y agregue el bot (o escribale al bot
   directamente si los avisos son solo para usted).
3. Envie cualquier mensaje en ese grupo y obtenga el **chat id**:

   ```bash
   curl -s "https://api.telegram.org/bot<TOKEN>/getUpdates"
   ```

   Busque `"chat":{"id":...}`. En grupos el id es negativo (`-100...`).
4. Pruebe el envio desde su maquina:

   ```bash
   TELEGRAM_BOT_TOKEN=<TOKEN> TELEGRAM_CHAT_ID=<CHAT_ID> \
     bash ops/telegram/notify.sh "Hola desde la App clinica"
   ```

## 2. Configurar GitHub (una vez)

1. **Settings → Secrets and variables → Actions → New repository secret**:
   - `TELEGRAM_BOT_TOKEN`
   - `TELEGRAM_CHAT_ID`
2. **Settings → Actions → General → Workflow permissions**: marque *Allow
   GitHub Actions to create and approve pull requests* (lo necesita
   `auto-pr.yml`).
3. (Opcional) **Settings → Branches**: proteja `main` exigiendo los checks del
   CI antes de fusionar.

Sin los secretos todo sigue funcionando: los avisos se imprimen en la
bitacora de la corrida y se omiten.

## 3. Avisos de citas por Telegram via n8n (local)

Cree un archivo `.env` en la **raiz** del repo (esta en `.gitignore`; vea
[`.env.example`](../../.env.example)):

```bash
TELEGRAM_BOT_TOKEN=123456789:AA...
TELEGRAM_CHAT_ID=-100...
```

Levante la pila. n8n importa y publica solo el flujo de
`ops/n8n/workflow_tormenta_avisos.json`; no hay que importarlo desde la UI:

```bash
docker compose up --build -d
```

Agende, reagende o cancele una cita desde <http://localhost:8085>: el aviso
llega al grupo con la marca "Orquestado por n8n". Las ejecuciones se ven en
el editor de n8n, <http://localhost:5678>.

> ¿Ya tiene otro n8n ocupando el 5678? Agregue `N8N_HOST_PORT=5680` al
> `.env` y use `N8N_URL=http://localhost:5680` al correr el verificador.

## 4. Comprobar que n8n se esta usando

```bash
bash ops/n8n/verify-n8n.sh
```

Agenda, reagenda y cancela una cita de prueba por la API real, la borra al
final, y confirma en la bitacora de n8n que recibio y clasifico los tres
eventos:

```
    eventos procesados por n8n: 3/3 (CITA_NUEVA,CITA_REAGENDADA,CITA_CANCELADA)
    avisos aceptados por el webhook (segun el backend): 3
    canal Telegram: [TELEGRAM] Aviso entregado
OK: n8n recibio y proceso los avisos de la app
```

El mismo script corre en el job E2E del CI y en el monitoreo diario; si n8n
no procesa los avisos, el CI falla y el reporte de Telegram lo dice.

## 4b. Recordatorios diarios programados en n8n

El nodo **Cada Día 8:00 a.m.** (Schedule, zona `America/Mexico_City`) llama a
`POST /api/v1/appointment-reminders`. El backend avisa a cada paciente con cita
pendiente para manana; esos avisos regresan al webhook como
`CITA_RECORDATORIO` y salen por Telegram. El nodo *Resumen de Recordatorios*
deja en la bitacora cuantos se enviaron.

- El endpoint se protege con `REMINDERS_TOKEN` (en el `.env` de la raiz): n8n
  lo manda en la cabecera `X-Reminders-Token`. Sin el token, cualquiera que
  alcance la API (o un escaneo de ZAP) podria disparar avisos a pacientes.
- El backend usa `TZ=America/Mexico_City`: "manana" y "en el pasado" se
  calculan con la hora de la clinica, no con UTC.
- Probarlo sin esperar: agende una cita para manana y en el editor de n8n, en
  el nodo *Cada Día 8:00 a.m.*, pulse el boton ▶ (**Execute workflow**) que
  aparece junto a el; o a mano:

  ```bash
  curl -X POST http://localhost:8000/api/v1/appointment-reminders     -H "X-Reminders-Token: <su REMINDERS_TOKEN>"
  ```

## 5. Demostrarlo en vivo

1. **Lanzar PR**: `git switch -c feature/demo-automatizacion`, haga un commit
   y `git push -u origin feature/demo-automatizacion`. En segundos llega
   "🚀 PR lanzado" y el CI arranca en la pestana **Actions**.
2. **Reporte**: al terminar el CI llega el resumen (🟢/🔴) con cada
   verificacion, la cobertura, los eventos de n8n y los hallazgos de ZAP. El
   mismo resumen queda en la pagina de la corrida, con los artefactos
   descargables. Despues del resumen llegan **adjuntos** los dos reportes HTML
   de OWASP ZAP (API scan y baseline), listos para abrir desde Telegram
   (`ops/zap/send-reports.sh`, que usa `ops/telegram/send-file.sh`).
3. **Monitoreo**: **Actions → Monitoreo → Run workflow** lo lanza en el
   momento; llega el reporte con la salud y la latencia de cada servicio, y
   tambien los reportes HTML de ZAP adjuntos.
4. **Notificaciones**: apruebe o fusione el PR y llega el aviso
   correspondiente. Agende una cita en la app y llega el aviso via n8n.

## Que revisa cada verificacion

| Verificacion | Herramienta | ¿Bloquea? |
|---|---|---|
| Secretos y API keys en todo el historial | gitleaks | Si |
| Sintaxis y estilo (Python) | `ruff check`, `ruff format --check` | Si |
| Tipos | `mypy` (backend), `tsc` (frontend) | Si |
| Pruebas unitarias e integracion | pytest (cobertura ≥ 80%), Vitest | Si |
| Build e imagenes | `npm run build`, `docker compose build` | Si |
| E2E | Playwright contra la pila de Docker | Si |
| Orquestacion de avisos | `ops/n8n/verify-n8n.sh` | Si |
| Vulnerabilidades dinamicas | OWASP ZAP (API + baseline) | No, reporta |
| Dependencias vulnerables (monitoreo) | `pip-audit`, `npm audit` | No, reporta |
