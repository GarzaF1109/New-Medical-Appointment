# Documentacion

| Seccion | Contenido |
|---|---|
| [`architecture/context.md`](architecture/context.md) | C4 nivel 1 — actores y sistemas externos |
| [`architecture/containers.md`](architecture/containers.md) | C4 nivel 2 — contenedores desplegables |
| [`architecture/components.md`](architecture/components.md) | C4 nivel 3 — las cuatro capas y sus componentes |
| [`architecture/decisions/`](architecture/decisions/) | Registros de decisiones (ADRs) |
| [`development/setup.md`](development/setup.md) | Puesta en marcha |
| [`development/workflow.md`](development/workflow.md) | GitFlow, commits, revision de codigo |
| [`development/automation.md`](development/automation.md) | PRs automaticos, CI, monitoreo y avisos por Telegram |
| [`api/overview.md`](api/overview.md) | Contrato REST completo |
| [`testing/e2e.md`](testing/e2e.md) | Pruebas E2E con Playwright |
| [`security/owasp-zap.md`](security/owasp-zap.md) | Analisis automatizado con OWASP ZAP |
| [`security/burp-manual-testing.md`](security/burp-manual-testing.md) | Checklist de analisis dinamico manual con Burp |

## Decisiones registradas

| ADR | Decision |
|---|---|
| [001](architecture/decisions/ADR-001-arquitectura-en-capas.md) | Arquitectura en capas con inversion de dependencias |
| [002](architecture/decisions/ADR-002-fastapi-y-react.md) | FastAPI para el backend, React para el frontend |
| [003](architecture/decisions/ADR-003-esquema-y-migraciones.md) | `end_time` derivado; Alembic para el esquema |
| [004](architecture/decisions/ADR-004-notificaciones-no-bloqueantes.md) | Una notificacion fallida no revierte la operacion |
| [005](architecture/decisions/ADR-005-api-rest-sin-verbos.md) | Transiciones de estado como subrecursos |
| [006](architecture/decisions/ADR-006-validacion-en-el-dominio.md) | La validacion vive en el dominio y se refleja en los bordes |
| [007](architecture/decisions/ADR-007-estrategia-de-pruebas-de-seguridad-y-e2e.md) | ZAP baseline+API (nunca bloquea), Burp manual con checklist, Playwright contra Docker |
| [008](architecture/decisions/ADR-008-automatizacion-con-n8n.md) | Automatización y orquestación de avisos con n8n |
| [009](architecture/decisions/ADR-009-flujo-automatizado-con-telegram.md) | PRs, CI y monitoreo automatizados con reportes por Telegram; n8n verificado en cada corrida |

