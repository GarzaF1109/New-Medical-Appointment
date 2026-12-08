# Sistema de Gestion de Citas Medicas

Reimplementacion del sistema `medical-appointment-app` (Laravel + Livewire) sobre
**FastAPI + React + PostgreSQL**, siguiendo la *Guia de Mejores Practicas de
Ingenieria de Software* de AIVARA. Incluye un **flujo de trabajo automatizado**
(PR, CI, monitoreo y reportes) con avisos por **Telegram** y orquestacion de
notificaciones con **n8n**.

## Contenido

1. [Que es y para que sirve](#que-es-y-para-que-sirve)
2. [Que se implemento](#que-se-implemento)
3. [Preparar el entorno local paso a paso](#preparar-el-entorno-local-paso-a-paso)
4. [Configurar Telegram (opcional)](#configurar-telegram-opcional)
5. [Ver n8n y probar los avisos](#ver-n8n-y-probar-los-avisos)
6. [Correr las pruebas](#correr-las-pruebas)
7. [Flujo automatizado en GitHub](#flujo-automatizado-en-github)
8. [Si algo falla](#si-algo-falla)
9. [Arquitectura y estructura](#arquitectura-y-estructura)
10. [Que cambio respecto al sistema Laravel](#que-cambio-respecto-al-sistema-laravel)
11. [Documentacion](#documentacion)

---

## Que es y para que sirve

Una aplicacion web para que una clinica gestione **pacientes**, **doctores** y
**citas**: agendar, reagendar, confirmar, atender, cancelar y consultar la agenda
de cada doctor y el historial de cada paciente. El sistema impide que un doctor
tenga dos citas en el mismo horario y avisa a los pacientes de cada cambio.

| Servicio | Tecnologia | Puerto local |
|---|---|---|
| Interfaz web | React 19 + Vite + TanStack Query, servida por nginx | 8085 |
| API REST | FastAPI (Python 3.12), arquitectura en capas | 8000 |
| Base de datos | PostgreSQL 17 | 5433 |
| Orquestador de avisos | n8n 3.4.5 | 5678 (configurable) |

## Que se implemento

### Aplicacion

- **Citas**: agendar, listar, filtrar, reagendar, reasignar, confirmar, atender,
  cancelar y eliminar.
- **Pacientes**: CRUD completo, con la edad calculada por el backend, y su
  historial de citas.
- **Doctores**: CRUD completo (nombre, especialidad y cedula) y su agenda.
- **Regla de no traslape**: vive en el dominio (`TimeSlot.overlaps`), se aplica al
  agendar y al reagendar, y responde `409`. Dos citas contiguas no chocan.
- **Avisos de citas**: cada cita nueva, reagendada o cancelada se envia a n8n, que
  la clasifica y la reenvia a Telegram.
- **Recordatorios diarios**: n8n llama todos los dias a las **8:00 a.m. (hora de
  Mexico)** a `POST /api/v1/appointment-reminders`, que avisa a los pacientes con
  cita ese dia. El endpoint se protege con `REMINDERS_TOKEN`.
- **Confirmacion antes de responder**: la transaccion se confirma antes de enviar
  la respuesta HTTP, asi la interfaz nunca lee datos viejos justo despues de guardar.

### Flujo automatizado (GitHub Actions + Telegram + n8n)

| Requisito | Como se cubre |
|---|---|
| Lanzar PR | `auto-pr.yml`: subir una rama `feature/**`, `fix/**`, `hotfix/**`, `docs/**` o `chore/**` abre el PR hacia `main` y lanza la CI |
| Linter / sintaxis | `ruff check`, `ruff format`, `mypy` (backend) y `tsc` (frontend) |
| Secretos o API keys expuestos | `gitleaks` sobre **todo** el historial de git |
| Pruebas unitarias | `pytest` (231 pruebas, 94% de cobertura) y `Vitest` (52 pruebas) |
| Pruebas E2E | `Playwright` contra la pila completa en Docker |
| Vulnerabilidades | **OWASP ZAP** (API scan + baseline), `pip-audit` y `npm audit` |
| Uso de n8n | `ops/n8n/verify-n8n.sh` agenda, reagenda y cancela una cita y comprueba que n8n recibio los 3 eventos |
| Monitoreo | `monitoring.yml`, diario a las 07:00: salud y latencia de cada servicio, n8n, secretos, dependencias y ZAP |
| Reportes | Resumen en cada corrida de Actions + artefactos (cobertura, JUnit, Playwright, ZAP); los reportes HTML de ZAP llegan **adjuntos** por Telegram |
| Notificaciones por Telegram | PR lanzado, abierto, revisado, fusionado o cerrado; reporte de cada CI y del monitoreo con los reportes de ZAP adjuntos; avisos de citas y recordatorios via n8n |

Detalle y decisiones en
[`docs/development/automation.md`](docs/development/automation.md) y
[ADR-009](docs/architecture/decisions/ADR-009-flujo-automatizado-con-telegram.md).

---

## Preparar el entorno local paso a paso

### Requisitos

| Herramienta | Para que | Obligatorio |
|---|---|---|
| **Docker Desktop** 27+ | Levantar todo el proyecto | Si |
| **Git** | Clonar el repositorio | Si |
| Python 3.12+ y Node.js 22+ | Solo para correr pruebas o desarrollar sin Docker | No |

No hace falta instalar Python ni Node para **usar** la aplicacion: todo se
construye dentro de los contenedores.

```bash
docker --version          # debe responder; si no, abra Docker Desktop
git --version
```

### Paso 1 — Clonar el repositorio

```bash
git clone https://github.com/GarzaF1109/New-Medical-Appointment.git
cd New-Medical-Appointment
```

### Paso 2 — Crear el archivo `.env`

Copie la plantilla de la raiz. El archivo `.env` **nunca** se sube al repo
(esta en `.gitignore`).

```bash
cp .env.example .env              # Git Bash, Linux o macOS
copy .env.example .env            # PowerShell o CMD en Windows
```

Puede dejarlo vacio: la aplicacion y n8n funcionan igual y solo se omite el envio
a Telegram. Para completarlo:

| Variable | Que poner | Obligatoria |
|---|---|---|
| `TELEGRAM_BOT_TOKEN` | Token del bot (ver [Configurar Telegram](#configurar-telegram-opcional)) | No |
| `TELEGRAM_CHAT_ID` | Numero del chat que recibe los avisos | No |
| `REMINDERS_TOKEN` | Un secreto cualquiera; protege el endpoint de recordatorios | Recomendada |
| `N8N_HOST_PORT` | Otro puerto si el 5678 ya esta ocupado (por ejemplo `5680`) | No |

Para generar `REMINDERS_TOKEN`:

```bash
python -c "import secrets; print(secrets.token_urlsafe(32))"
```

### Paso 3 — Levantar la pila

```bash
docker compose up --build -d
```

La primera vez tarda unos minutos porque descarga y construye las imagenes.
Se levantan cuatro contenedores: `db`, `backend`, `frontend` y `n8n`.

### Paso 4 — Comprobar que todo responde

```bash
docker compose ps                         # db, backend y n8n en "healthy"
curl http://localhost:8000/health         # {"status":"ok",...}
```

### Paso 5 — Abrir la aplicacion

| Que | URL |
|---|---|
| Interfaz web | <http://localhost:8085> |
| Swagger (API interactiva) | <http://localhost:8000/docs> |
| Editor de n8n | <http://localhost:5678> (o el puerto de `N8N_HOST_PORT`) |

> **La base arranca vacia.** Entre a **Pacientes** y luego a **Doctores** para dar
> de alta al menos uno de cada uno; solo entonces el formulario de **Citas** tendra
> opciones que elegir.

### Paso 6 — Detener

```bash
docker compose down        # apaga y conserva los datos
docker compose down -v     # apaga y borra la base de datos
```

> Los contenedores no arrancan solos al reiniciar la computadora: abra Docker
> Desktop y vuelva a ejecutar `docker compose up -d`.

Para desarrollar sin Docker, con recarga en caliente, ver
[`docs/development/setup.md`](docs/development/setup.md).

---

## Configurar Telegram (opcional)

1. En Telegram busque **@BotFather**, envie `/newbot` y siga las instrucciones.
   Al final le entrega el **token** (`123456789:AA...`).
2. Abra el chat con su bot nuevo y enviele cualquier mensaje (por ejemplo `hola`).
3. En el navegador abra
   `https://api.telegram.org/bot<SU_TOKEN>/getUpdates` y busque
   `"chat":{"id":...}`: ese numero es el **chat id**.
4. Pongalos en `.env` como `TELEGRAM_BOT_TOKEN` y `TELEGRAM_CHAT_ID` y reinicie:

   ```bash
   docker compose up -d
   ```

5. Para que GitHub Actions tambien avise, el administrador del repo agrega los
   mismos dos valores en **Settings → Secrets and variables → Actions → New
   repository secret**, y en **Settings → Actions → General** activa *Allow GitHub
   Actions to create and approve pull requests*.

> Nunca comparta el token en capturas ni en el chat. Si se filtra, envie `/revoke`
> a @BotFather para generar uno nuevo; el bot y el chat siguen siendo los mismos.

---

## Ver n8n y probar los avisos

n8n importa y publica solo el flujo `ops/n8n/workflow_tormenta_avisos.json` al
arrancar; no hay que importarlo a mano. La primera vez que abra el editor le pide
crear una cuenta local de administrador.

El flujo escucha en `/webhook/app-clinica-avisos` y tiene dos entradas:

```
Webhook (avisos de la app) ─▶ Formatear y Clasificar ─▶ ¿Telegram configurado? ─▶ Telegram
                                                    └─▶ canales simulados (Discord, WhatsApp, Gmail)

Cada Dia 8:00 a.m. ─▶ POST /api/v1/appointment-reminders ─▶ Resumen
```

**Probar los avisos:** agende, reagende o cancele una cita en la interfaz; llega
un mensaje "🩺 Citas Medicas" a Telegram y la ejecucion aparece en
**Executions** dentro de n8n.

**Comprobar automaticamente que n8n se esta usando:**

```bash
bash ops/n8n/verify-n8n.sh
# eventos procesados por n8n: 3/3 (CITA_NUEVA,CITA_REAGENDADA,CITA_CANCELADA)
# OK: n8n recibio y proceso los avisos de la app
```

Si cambio el puerto de n8n: `N8N_URL=http://localhost:5680 bash ops/n8n/verify-n8n.sh`.

**Probar los recordatorios sin esperar a las 8:00:** agende una cita para hoy,
abra el flujo en n8n, pase el cursor sobre el nodo **Cada Dia 8:00 a.m.** y pulse
**▶ Execute workflow**.

---

## Correr las pruebas

Requiere Python 3.12+ y Node.js 22+ instalados.

### Backend

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate             # Windows (PowerShell)
source .venv/bin/activate          # Git Bash, Linux o macOS
pip install -e ".[dev]"

ruff check . && ruff format --check .   # linter y formato
mypy src                                # tipos
pytest --cov                            # 231 pruebas, 94% de cobertura
```

Las pruebas de integracion usan una base SQLite temporal; no necesitan Docker.

### Frontend

```bash
cd frontend
npm install
npx tsc --noEmit                   # tipos
npm test                           # 52 pruebas (Vitest)
```

### E2E (Playwright)

Con la pila levantada (`docker compose up -d`):

```bash
cd frontend
npx playwright install chromium
E2E_BASE_URL=http://localhost:8085 npm run test:e2e         # Git Bash, Linux o macOS
$env:E2E_BASE_URL="http://localhost:8085"; npm run test:e2e # PowerShell
```

### Seguridad

```bash
docker run --rm -v "$PWD:/repo" ghcr.io/gitleaks/gitleaks:v8.28.0 git /repo --redact   # secretos
bash ops/zap/run-zap.sh                                                  # OWASP ZAP
```

---

## Flujo automatizado en GitHub

```
rama feature/** ─push─▶ auto-pr.yml ─▶ abre PR ─▶ ci.yml ─▶ 📲 reporte en Telegram
                                                    │
     secretos · lint · tipos · unitarias · imagenes · E2E · n8n · ZAP
PR abierto / revisado / fusionado ─▶ pr-notify.yml ─▶ 📲 Telegram
Todos los dias 07:00 ─▶ monitoring.yml ─▶ 📲 reporte de salud y seguridad
```

| Workflow | Cuando corre | Que hace |
|---|---|---|
| [`ci.yml`](.github/workflows/ci.yml) | push o PR a `main`/`dev`, o manual | Toda la verificacion y el reporte |
| [`auto-pr.yml`](.github/workflows/auto-pr.yml) | push a `feature/**`, `fix/**`, `hotfix/**`, `docs/**`, `chore/**` | Abre el PR y lanza la CI |
| [`pr-notify.yml`](.github/workflows/pr-notify.yml) | PR abierto, listo, revisado, fusionado o cerrado | Aviso a Telegram |
| [`monitoring.yml`](.github/workflows/monitoring.yml) | Diario 07:00 (hora de Mexico), o manual | Salud, latencia, n8n, dependencias y ZAP |

**Como trabajar con el flujo:**

```bash
git switch main && git pull
git switch -c feature/mi-cambio
# ... cambios ...
git add . && git commit -m "feat: mi cambio"
git push -u origin feature/mi-cambio   # se abre el PR solo y llega el aviso
```

Cuando la CI termina en verde, se revisa y se fusiona el PR desde GitHub.

---

## Si algo falla

| Sintoma | Causa probable | Solucion |
|---|---|---|
| `port is already allocated` | Los puertos 8085, 8000, 5433 o 5678 estan ocupados | Libere el puerto; para n8n use `N8N_HOST_PORT=5680` en `.env` |
| `Cannot connect to the Docker daemon` | Docker no esta corriendo | Abra Docker Desktop y reintente |
| La interfaz carga pero sin datos | La base arranca vacia | Es lo esperado: cree un paciente y un doctor |
| No llegan mensajes a Telegram | Falta token o chat id, o no le escribio primero al bot | Revise `.env`, escribale al bot y `docker compose up -d` |
| `401` en `/appointment-reminders` | `REMINDERS_TOKEN` no coincide | Use el mismo valor en `.env` para backend y n8n (ambos lo leen de ahi) |
| n8n: *conflict with one of the webhooks* | Otro flujo usa la misma ruta | El arranque lo despublica solo; reinicie con `docker compose restart n8n` |
| Error de `\r` en scripts `.sh` | Finales de linea de Windows | `.gitattributes` los fuerza a LF; vuelva a clonar o `git checkout -- ops` |
| Cambios que no se reflejan | Imagen cacheada | `docker compose up --build --force-recreate` |

---

## Arquitectura y estructura

```
PRESENTACION  ──▶  APLICACION  ──▶  DOMINIO  ◀──  INFRAESTRUCTURA
   routers          casos de uso     entidades      SQLAlchemy
   esquemas         DTOs             value objects  n8n · Twilio
   errores HTTP     mensajes         PUERTOS (ABC)  reloj · OTel
```

La flecha de infraestructura apunta **hacia el dominio**: es la inversion de
dependencias. El dominio declara los puertos que necesita y la infraestructura se
adapta, por eso sus reglas se prueban sin levantar nada.

```
New-Medical-Appointment/
├── backend/
│   ├── src/app/
│   │   ├── domain/           # Entidades, value objects, excepciones, PUERTOS
│   │   ├── application/      # Casos de uso, DTOs, redaccion de mensajes
│   │   ├── infrastructure/   # SQLAlchemy, n8n, Twilio, reloj, config, OTel
│   │   └── presentation/     # Routers, esquemas, errores HTTP, DI
│   └── tests/
│       ├── unit/             # Sin E/S — 154 pruebas
│       └── integration/      # API + base de datos — 77 pruebas
├── frontend/
│   ├── src/                  # api, features, components, pages
│   └── e2e/                  # Playwright: citas, pacientes y doctores
├── ops/
│   ├── n8n/                  # Flujo de n8n, arranque y verificador
│   ├── telegram/             # Envio de avisos y adjuntos a Telegram
│   ├── zap/                  # Escaneo OWASP ZAP, resumen y envio de reportes
│   └── ci/                   # Utilidades de la CI
├── .github/workflows/        # ci, auto-pr, pr-notify, monitoring
├── docs/                     # C4, ADRs, contrato de API, guias
├── .env.example              # Plantilla de variables (copiar a .env)
└── docker-compose.yml
```

Detalle en [`docs/architecture/components.md`](docs/architecture/components.md).

### Estado

| Metrica | Valor |
|---|---|
| Pruebas backend | 231 en verde |
| Cobertura backend | 94% (umbral exigido: 80%) |
| Pruebas frontend | 52 en verde |
| E2E | Playwright en verde contra la pila completa |
| Linter y tipos | `ruff`, `mypy` y `tsc` sin hallazgos |
| Secretos | `gitleaks` sin hallazgos |
| OWASP ZAP | 0 altos · 1 medio (CSP `style-src 'unsafe-inline'`) |

---

## Que cambio respecto al sistema Laravel

| Sistema anterior | Ahora | Por que |
|---|---|---|
| Regla de conflicto duplicada en `AppointmentCreate` y `AppointmentEdit` | Una sola: `TimeSlot.overlaps()` | DRY; no pueden divergir |
| `WhatsAppService::sendMessage()` estatico | Puerto `NotificationSender` inyectado (n8n, Twilio o bitacora) | Se prueba sin red |
| `POST /appointments/{id}/move-to-24hours` | `PATCH /appointments/{id}` | Sustantivos, no verbos |
| `move-to-24hours` no revalidaba conflictos | El reagendado siempre revalida | Corrige un defecto real |
| `start_time`, `end_time` y `duration` persistidos | `end_time` derivado | Imposible que se contradigan |
| `session()->flash('swal')` como manejo de errores | Excepciones de negocio → HTTP | Contrato de error uniforme |
| Modelos Eloquent (ActiveRecord) | Entidades + repositorios | Reglas probables sin base de datos |
| Sin API ni OpenAPI | REST `/api/v1` con Swagger automatico | Documentacion que no se desincroniza |
| Sin pruebas ni CI | 283 pruebas, E2E, ZAP y CI con avisos | Piramide de pruebas de la guia |

Pendientes, siguiendo el mismo patron por capas: Consultas (con recetas), Seguros
y Usuarios; autenticacion JWT y RBAC.

## Documentacion

Ver [`docs/`](docs/README.md): diagramas C4, nueve ADRs, contrato de API, guia de
puesta en marcha, de automatizacion y de flujo de trabajo. Para una demostracion
guiada, ver [`GUIA-DEMO.md`](GUIA-DEMO.md). Para quien se suma al equipo -como
subir cambios, que reportes llegan y como funciona n8n- ver
[`GUIA-EQUIPO.md`](GUIA-EQUIPO.md).
