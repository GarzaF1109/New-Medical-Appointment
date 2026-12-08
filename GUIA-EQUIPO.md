# Guía del equipo: flujo de trabajo automatizado y n8n

Cada cambio que se sube al repositorio pasa solo por la misma revisión antes de
llegar a `main`, y el resultado llega al grupo de Telegram **App Clínica CI**.
Nadie tiene que correr pruebas a mano: subir una rama abre el PR, corre todas
las verificaciones y manda el reporte con el link para revisar y fusionar.

Repositorio: <https://github.com/GarzaF1109/New-Medical-Appointment>

## Contenido

1. [Qué se automatizó](#1-qué-se-automatizó)
2. [Qué pasa cada vez que se sube un cambio](#2-qué-pasa-cada-vez-que-se-sube-un-cambio)
3. [Cómo subir un cambio paso a paso](#3-cómo-subir-un-cambio-paso-a-paso)
4. [Monitoreo diario](#4-monitoreo-diario)
5. [n8n: avisos de citas y recordatorios](#5-n8n-avisos-de-citas-y-recordatorios)
6. [Mensajes de Telegram](#6-mensajes-de-telegram)
7. [Levantar el proyecto en tu computadora](#7-levantar-el-proyecto-en-tu-computadora)
8. [Preguntas frecuentes](#8-preguntas-frecuentes)

---

## 1. Qué se automatizó

| Requisito | Cómo se cubre |
|---|---|
| Lanzar PR | Al subir una rama `feature/`, `fix/`, `hotfix/`, `docs/` o `chore/` se abre el PR hacia `main` solo |
| Linter / sintaxis | Ruff (lint y formato) y mypy en el backend; `tsc` en el frontend |
| Secretos o API keys expuestos | gitleaks revisa **todo** el historial de git |
| Pruebas unitarias | pytest (231 pruebas, 94 % de cobertura) y Vitest (52 pruebas) |
| Pruebas E2E | Playwright contra la app completa en Docker |
| Vulnerabilidades | OWASP ZAP (API y web), `pip-audit` y `npm audit` |
| Uso de n8n | Un verificador agenda, reagenda y cancela una cita y comprueba que n8n recibió los 3 avisos |
| Monitoreo | Reporte diario a las 07:00 |
| Reportes y notificaciones | Telegram: PR, resultado de cada CI con los reportes de ZAP adjuntos, monitoreo, avisos de citas |

Todo es gratis: el repo es público (GitHub Actions no cobra), la API de bots de
Telegram no cobra y n8n corre en nuestra propia máquina.

---

## 2. Qué pasa cada vez que se sube un cambio

```
 Tú: git push de la rama feature/mi-cambio
          │
          ▼
 ┌─────────────────────┐
 │ auto-pr.yml         │──▶ abre el PR hacia main ──▶ 📲 "🚀 PR lanzado" + link del PR
 └─────────────────────┘
          │ lanza
          ▼
 ┌──────────────────────────────────────────────────────────────┐
 │ ci.yml  (unos 10 minutos)                                    │
 │                                                              │
 │  1. Secretos ......... gitleaks sobre todo el historial      │
 │  2. Backend .......... Ruff, mypy, pytest + cobertura        │
 │  3. Frontend ......... tsc, Vitest, build                    │
 │  4. Imágenes ......... construye los contenedores Docker     │
 │  5. E2E .............. Playwright con la app completa        │
 │     └─ n8n ........... agenda/reagenda/cancela y comprueba   │
 │                        que n8n recibió los 3 avisos          │
 │  6. ZAP .............. escaneo de vulnerabilidades           │
 └──────────────────────────────────────────────────────────────┘
          │
          ▼
 📲 Reporte "🟢 Pipeline en verde" o "🔴 Pipeline con fallas"
    + "👉 Revisar y fusionar el PR #N" (link)
 📎 api-report.html  📎 baseline-report.html   (reportes de ZAP)
          │
          ▼
 Una persona revisa el PR y pulsa Merge
          │
          ├──▶ 📲 "🎉 PR #N fusionado en main"
          └──▶ la CI vuelve a correr sobre main ──▶ 📲 reporte
```

**Qué bloquea y qué solo informa:**

| Verificación | Si falla… |
|---|---|
| Secretos, backend, frontend, imágenes, E2E | El pipeline queda en 🔴: **no fusionar** hasta corregir |
| ZAP | Solo informa (un hallazgo de seguridad necesita que una persona lo evalúe) |

La fusión es manual a propósito: una persona revisa el código antes de que
entre a `main`, aunque las pruebas pasen.

---

## 3. Cómo subir un cambio paso a paso

Trabaja siempre en una rama nueva a partir de `main` actualizado. Nunca subas
directo a `main`. El nombre de la rama decide si el PR se abre solo:

| Prefijo de la rama | Para qué | ¿Se abre el PR solo? |
|---|---|---|
| `feature/` | Funcionalidad nueva | Sí |
| `fix/` | Corrección de un error | Sí |
| `hotfix/` | Corrección urgente | Sí |
| `docs/` | Documentación | Sí |
| `chore/` | Mantenimiento (dependencias, configuración) | Sí |
| Cualquier otro | — | No: hay que abrirlo a mano en GitHub |

Pasos en la terminal (PowerShell o Git Bash):

```powershell
# 1. Actualiza main
git switch main
git pull

# 2. Crea tu rama
git switch -c feature/agregar-recetas

# 3. Haz tus cambios y guárdalos
git add .
git commit -m "feat: agregar recetas"

# 4. Súbela (aquí arranca todo lo automático)
git push -u origin feature/agregar-recetas
```

5. Espera el reporte en Telegram (unos 10 minutos).
6. **Si sale 🟢**: abre el link del PR que trae el reporte, revisa la pestaña
   **Files changed** y pulsa **Merge pull request** → **Confirm merge**.
7. **Si sale 🔴**: abre el link de la corrida, mira qué paso falló, corrige y
   vuelve a hacer `git push` en la misma rama. La CI corre otra vez sola.
8. Después de fusionar, vuelve a `main` antes de empezar algo nuevo:

   ```powershell
   git switch main
   git pull
   ```

> **¿Por qué `git switch main` y `git pull`?** El repo existe en GitHub y en tu
> computadora, y no se sincronizan solos. Al fusionar, el cambio entra a `main`
> solo en GitHub; `git pull` lo descarga. Si no lo haces, tu siguiente cambio
> parte de una versión vieja y puede chocar (conflicto) con lo ya fusionado.

En el PR vas a ver ejecuciones en amarillo que dicen **action_required**. Se
pueden ignorar: aparecen porque el PR lo abrió el bot de GitHub. La ejecución que
cuenta es la que avisa por Telegram.

---

## 4. Monitoreo diario

Todos los días a las **07:00 (hora de México)** GitHub levanta la app completa
y manda al grupo un reporte de salud y seguridad, aunque nadie haya subido
cambios. Corre en GitHub, así que funciona con nuestras computadoras apagadas.

| Qué revisa | Cómo |
|---|---|
| Que cada servicio responda y en cuánto tiempo | Petición a 5 endpoints de la app y de la API |
| Que n8n procese los avisos | El mismo verificador de la CI |
| Secretos expuestos | gitleaks sobre todo el historial |
| Dependencias con vulnerabilidades conocidas | `pip-audit` (Python) y `npm audit` (Node) |
| Vulnerabilidades de la app | OWASP ZAP, con los reportes HTML adjuntos |

También se puede lanzar a mano: en GitHub, **Actions → Monitoreo → Run workflow**.

---

## 5. n8n: avisos de citas y recordatorios

**n8n** es la herramienta que orquesta los avisos de la app. El backend no le
habla a Telegram directamente: le manda cada evento a n8n, n8n lo clasifica y
decide a qué canales mandarlo.

```
 App: agendas, reagendas o cancelas una cita
          │
          ▼
 Backend (FastAPI) ──POST──▶ n8n: Webhook /webhook/app-clinica-avisos
                                   │
                                   ▼
                       "Formatear y Clasificar Aviso"
                       (CITA_NUEVA · CITA_REAGENDADA · CITA_CANCELADA)
                                   │
                ┌──────────────────┴──────────────────┐
                ▼                                     ▼
     ¿Telegram configurado?                  Canales simulados
                │ sí                         (Discord, WhatsApp, Gmail)
                ▼
     📲 Grupo de Telegram
     "🩺 Citas Médicas · CITA_NUEVA … ⚙️ Orquestado por n8n"


 Todos los días 8:00 a.m. (Schedule Trigger de n8n)
          │
          ▼
 POST /api/v1/appointment-reminders  (protegido con REMINDERS_TOKEN)
          │
          ▼
 El backend busca las citas del día y manda un RECORDATORIO por cada una
          │
          ▼
 n8n ──▶ 📲 "🩺 Citas Médicas · RECORDATORIO"
```

**Qué acciones de la app avisan:**

| Acción en la app | ¿Avisa? | Mensaje |
|---|---|---|
| Agendar una cita | ✅ al instante | CITA_NUEVA |
| Reagendar (fecha, hora o doctor) | ✅ al instante | CITA_REAGENDADA |
| Cancelar | ✅ al instante | CITA_CANCELADA |
| Confirmar | ❌ | La confirma el paciente; no se le avisa a él mismo |
| Marcar como atendida | ❌ | La cita ya ocurrió |
| Eliminar | ❌ | Es un borrado administrativo |
| 8:00 a.m. cada día | ✅ automático | RECORDATORIO, uno por cita del día |

**Cosas importantes:**

- n8n **importa y publica el flujo solo** al arrancar
  (`ops/n8n/workflow_tormenta_avisos.json`). No hay que importarlo a mano.
- Los avisos de citas y los recordatorios **solo funcionan mientras los
  contenedores están prendidos** en la computadora de alguien. Si se apaga
  Docker, no salen.
- La primera vez que abras el editor de n8n te pide crear una cuenta local.
  Es solo de tu computadora.

**Cómo verlo:**

1. Abre el editor de n8n (ver la tabla de links en la sección 7).
2. Abre el flujo **Tormenta Avisos**.
3. En la pestaña **Executions** aparece cada aviso procesado.

**Cómo probarlo:**

- Agenda, reagenda o cancela una cita en la app: llega el aviso al grupo.
- Recordatorio sin esperar a las 8:00: agenda una cita para hoy, pasa el cursor
  sobre el nodo **Cada Día 8:00 a.m.** y pulsa **▶ Execute workflow**.
- Comprobación automática:

  ```bash
  bash ops/n8n/verify-n8n.sh
  # eventos procesados por n8n: 3/3 (CITA_NUEVA,CITA_REAGENDADA,CITA_CANCELADA)
  # OK: n8n recibio y proceso los avisos de la app
  ```

---

## 6. Mensajes de Telegram

Todos los avisos los manda el bot **App Clínica Avisos** al grupo
**App Clínica CI**. Salen de dos lugares: GitHub (todo lo del código) y n8n
(todo lo de la app).

| Mensaje | Cuándo llega | Lo manda |
|---|---|---|
| 🚀 PR lanzado | Al subir una rama; trae el link del PR | GitHub |
| 🟢 Pipeline en verde / 🔴 con fallas | Al terminar cada CI; trae el resultado de cada verificación y el link del PR | GitHub |
| 📎 `api-report.html` y `baseline-report.html` | Justo después del reporte de la CI o del monitoreo | GitHub |
| PR abierto, revisado, fusionado o cerrado | En cada cambio de estado de un PR | GitHub |
| Monitoreo | Todos los días a las 07:00 | GitHub |
| 🩺 Citas Médicas · CITA_NUEVA / REAGENDADA / CANCELADA | Al instante, al usar la app | n8n |
| 🩺 Citas Médicas · RECORDATORIO | Todos los días a las 8:00, uno por cita del día | n8n |

Ejemplo del reporte de la CI:

```
🟢 Pipeline en verde · App Clinica
📦 feature/agregar-recetas · 565bad7 · pull_request por usuario
📝 feat: agregar recetas

✅ Secretos (gitleaks)
✅ Backend · lint, tipos y 231 pruebas (fallidas: 0) · cobertura 94%
✅ Frontend · tipos y 52 pruebas (fallidas: 0) · build
✅ Imagenes Docker
✅ E2E Playwright · 9 ok / 0 fallidas
🔁 n8n: ✅ activo · 3 eventos orquestados
🛡️ ZAP: alto 0 · medio 1 · bajo 0

👉 Revisar y fusionar el PR #4:
https://github.com/GarzaF1109/New-Medical-Appointment/pull/4
🔗 Detalle de la corrida: https://github.com/…/actions/runs/…
```

Los reportes HTML de ZAP se abren en el navegador y muestran cada alerta, su
riesgo y cómo corregirla.

**Cómo se configura:**

- **En GitHub**, el dueño del repo guarda el token del bot y el id del grupo
  como secretos (`TELEGRAM_BOT_TOKEN` y `TELEGRAM_CHAT_ID`) en
  **Settings → Secrets and variables → Actions**. El id del grupo es
  `-1005849896476`.
- **En cada computadora**, los mismos dos valores van en el archivo `.env` para
  que n8n pueda avisar. El `.env` **nunca** se sube al repo.
- El token es secreto: no lo pongas en capturas ni en el chat. Si se filtra, se
  genera otro con `/revoke` en @BotFather y el bot sigue siendo el mismo.

---

## 7. Levantar el proyecto en tu computadora

**Requisitos:** Docker Desktop (abierto y corriendo) y Git. No hace falta
instalar Python ni Node para usar la app.

```powershell
# 1. Clonar (solo la primera vez)
git clone https://github.com/GarzaF1109/New-Medical-Appointment.git
cd New-Medical-Appointment

# 2. Crear el .env a partir de la plantilla (solo la primera vez)
copy .env.example .env          # PowerShell
# cp .env.example .env          # Git Bash

# 3. Levantar todo
docker compose up --build -d

# 4. Comprobar
docker compose ps               # db, backend y n8n en "healthy"
```

En el `.env` se llenan:

| Variable | Qué poner |
|---|---|
| `TELEGRAM_BOT_TOKEN` | Token del bot (pídelo por privado, nunca en el grupo) |
| `TELEGRAM_CHAT_ID` | `-1005849896476` (el grupo) |
| `REMINDERS_TOKEN` | Cualquier secreto: `python -c "import secrets; print(secrets.token_urlsafe(32))"` |
| `N8N_HOST_PORT` | Solo si el puerto 5678 ya está ocupado (por ejemplo `5680`) |

Sin token ni chat id la app funciona igual; solo no se mandan los avisos a
Telegram.

**Links locales:**

| Qué | Link |
|---|---|
| App de citas | <http://localhost:8085> |
| Swagger (API) | <http://localhost:8000/docs> |
| Editor de n8n | <http://localhost:5678> (o el puerto de `N8N_HOST_PORT`) |

La base arranca vacía: crea un paciente y un doctor antes de agendar una cita.

**Apagar:**

```powershell
docker compose down        # apaga y conserva los datos
docker compose down -v     # apaga y BORRA la base de datos
```

Al reiniciar la computadora los contenedores no arrancan solos: abre Docker
Desktop y ejecuta `docker compose up -d`.

---

## 8. Preguntas frecuentes

**¿Qué es Ruff?**
El linter y formateador de Python del backend. Revisa el código sin ejecutarlo:
imports sin usar, variables sin definir, malas prácticas y estilo. Si encuentra
algo, la CI queda en 🔴. Para correrlo: `cd backend` y `ruff check src tests`.

**¿Por qué OWASP ZAP y no Burp Suite?**
Los dos buscan vulnerabilidades atacando la app en ejecución. ZAP es de código
abierto, trae escáner automático y corre gratis en la CI. Burp Community no trae
escáner automático y Burp Professional es de pago.

**¿ZAP tumba el pipeline si encuentra algo?**
No. Solo informa: un hallazgo de seguridad necesita que una persona lo evalúe.
Hoy reporta 0 altos y 1 medio (la política CSP permite estilos en línea).

**¿Cuesta algo?**
No. Repo público (GitHub Actions gratis), API de bots de Telegram gratis y n8n
en nuestra propia máquina. Twilio (WhatsApp) existe en el código pero está
desactivado.

**¿Qué pasa si hago un fork y mando un PR desde ahí?**
La CI corre igual, pero no se manda el aviso a Telegram: GitHub no comparte los
secretos con forks. No falla, solo lo omite.

**¿Por qué no se fusionan solos los PR?**
Se puede automatizar, pero así nadie revisaría el código antes de entrar a
`main`. Se dejó manual para mantener la revisión humana.

**Problemas comunes:**

| Síntoma | Solución |
|---|---|
| `port is already allocated` | Otro programa usa el puerto. Para n8n, pon `N8N_HOST_PORT=5680` en `.env` |
| `Cannot connect to the Docker daemon` | Abre Docker Desktop y espera a que diga que está corriendo |
| No llegan avisos de citas a Telegram | Revisa token y chat id en `.env` y ejecuta `docker compose up -d` |
| `401` en recordatorios | `REMINDERS_TOKEN` distinto; ambos servicios lo leen del mismo `.env` |
| Error con `\r` al correr un `.sh` | Finales de línea de Windows: `git checkout -- ops` |
| Cambios que no se ven en la app | `docker compose up --build --force-recreate -d` |

Más detalle técnico: [`README.md`](README.md),
[`docs/development/automation.md`](docs/development/automation.md) y
[`GUIA-DEMO.md`](GUIA-DEMO.md).
