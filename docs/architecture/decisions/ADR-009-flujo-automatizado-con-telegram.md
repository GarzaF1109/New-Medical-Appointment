# ADR-009: Flujo de trabajo automatizado con reportes y avisos por Telegram

## Estado
Aceptada — 2026-12-07

## Contexto

La evaluacion pide demostrar la automatizacion del flujo de trabajo de la App
clinica: lanzar PRs, monitorear y reportar, con verificaciones de sintaxis
(linter), secretos expuestos, pruebas unitarias, E2E y analisis de
vulnerabilidades (ZAP), y con notificaciones por Telegram. Tambien se pidio
poder **comprobar que n8n se usa de verdad** para orquestar los avisos.

Ya existian el CI (ADR-007) y n8n (ADR-008), pero:

1. Nadie se enteraba del resultado sin abrir GitHub.
2. No se buscaban secretos ni API keys en el codigo.
3. Los PRs se abrian a mano y no habia chequeos periodicos.
4. n8n estaba en `docker compose` con `image: latest`, el flujo se importaba a
   mano desde la UI y ningun paso automatico confirmaba que recibiera los
   avisos. Ademas el flujo clasificaba mal el alta de una cita
   (`AVISO_GENERAL`) porque buscaba "agendad" y el backend escribe
   "registrada".

## Decision

### Tres flujos de GitHub Actions, un solo canal de avisos

| Flujo | Disparador | Que hace |
|---|---|---|
| `auto-pr.yml` | push a `feature/**`, `fix/**`, `hotfix/**`, `docs/**`, `chore/**` | Abre el PR hacia `main` si no existe, lanza el CI y avisa "PR lanzado" |
| `ci.yml` | push/PR a `main` y `dev`, y a demanda | Secretos, lint, tipos, pruebas, Docker, E2E, n8n y ZAP; reporte final |
| `pr-notify.yml` | PR abierto, listo, revisado, fusionado o cerrado | Aviso del ciclo de vida del PR |
| `monitoring.yml` | diario 07:00 (CDMX) y a demanda | Salud y latencia, n8n, gitleaks, dependencias vulnerables y ZAP |

Todos avisan con un unico script, `ops/telegram/notify.sh`, que llama a la
Bot API con `curl`. Se eligio un script y no una *action* de terceros para no
entregar el token del bot a codigo externo, y para poder probarlo en local.

### Que bloquea y que solo reporta

- **Bloquean**: gitleaks, ruff (lint y formato), mypy, `tsc`, pytest con 80% de
  cobertura minima, Vitest, build, imagenes Docker, Playwright y la
  verificacion de n8n. Son verificaciones objetivas: si fallan, algo esta roto.
- **Solo reportan**: ZAP (ADR-007, requiere criterio humano) y la auditoria de
  dependencias del monitoreo.

### Secretos: gitleaks sobre todo el historial

Se revisa el historial completo (`fetch-depth: 0`), no solo el ultimo commit:
un secreto borrado en un commit posterior sigue expuesto en git. Se usa la
imagen oficial `ghcr.io/gitleaks/gitleaks` con version fija.

### n8n: version fija, flujo como codigo y verificacion en cada corrida

- La imagen se fija en `3.4.5`. Con `latest`, el CI de hoy y la demo de manana
  pueden correr versiones distintas; entre 2.x y 3.x cambio la CLI (activar
  un flujo paso de `update:workflow` a `publish:workflow`).
- `ops/n8n/start-n8n.sh` importa y publica `workflow_tormenta_avisos.json` en
  cada arranque. El `versionId` se deriva del contenido del archivo: n8n
  ejecuta la version *publicada* de su historial, y reimportar con el mismo
  `versionId` dejaba corriendo el codigo viejo (comprobado al implementar).
- El flujo agrega un canal real: **Telegram** (nodo HTTP Request a la Bot
  API). Lee el token del entorno del contenedor; sin token, el canal se omite
  y el resto del flujo sigue igual.
- `ops/n8n/verify-n8n.sh` agenda, reagenda y cancela una cita por la API real
  y exige que n8n reciba y clasifique los tres eventos
  (`CITA_NUEVA`, `CITA_REAGENDADA`, `CITA_CANCELADA`). Corre en el job E2E del
  CI y en el monitoreo; el numero de eventos orquestados aparece en el reporte
  de Telegram.

### Dos usos distintos de Telegram

- **Avisos del pipeline** (PR, CI, monitoreo): GitHub Actions → Telegram.
- **Avisos de citas**: backend → n8n → Telegram. En CI el n8n no recibe el
  token: se verifica la orquestacion sin mandar mensajes por cada prueba.

## Consecuencias

- El equipo recibe en Telegram el resultado de cada PR, push y monitoreo, con
  el enlace a la corrida y sus artefactos (cobertura, Playwright, ZAP,
  gitleaks).
- Ningun flujo falla por falta de credenciales: sin `TELEGRAM_BOT_TOKEN` el
  aviso se imprime en la bitacora y se omite. Los forks y PRs externos, que no
  reciben secretos, siguen pasando.
- Un PR creado con `GITHUB_TOKEN` no dispara flujos `pull_request` (regla de
  GitHub contra ejecuciones encadenadas). Por eso `auto-pr.yml` lanza `ci.yml`
  con `workflow_dispatch`; los pushes siguientes al PR ya disparan el CI
  normal.
- Los cambios que se hagan **en la UI de n8n** al flujo versionado se pierden
  al reiniciar el contenedor: el flujo se edita en el repo. Es intencional (el
  flujo es codigo y pasa por revision).
- El monitoreo diario consume minutos de Actions (unos 10–15 por corrida).

Configuracion paso a paso: [`docs/development/automation.md`](../../development/automation.md).
