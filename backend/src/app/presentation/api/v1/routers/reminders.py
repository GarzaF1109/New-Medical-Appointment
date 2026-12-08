"""Endpoint para disparar los recordatorios de las citas de manana.

Lo invoca un disparador programado (el nodo Schedule del flujo de n8n, cada
dia a las 08:00) y tambien puede llamarse a mano. Cada POST crea una corrida
de recordatorios: por eso es un sustantivo en plural, no un verbo en la ruta.
"""

from __future__ import annotations

from typing import Any

from fastapi import APIRouter

from app.presentation.api.v1.schemas.appointment import ErrorResponse
from app.presentation.api.v1.schemas.reminders import ReminderRunResponse
from app.presentation.dependencies import RemindersTokenDep, RemindersUseCaseDep

router = APIRouter(prefix="/appointment-reminders", tags=["Recordatorios"])

_ERRORS: dict[int | str, dict[str, Any]] = {
    401: {"model": ErrorResponse, "description": "Falta el token de recordatorios o no coincide"},
}


@router.post(
    "",
    response_model=ReminderRunResponse,
    summary="Enviar recordatorios de las citas de manana",
    description=(
        "Avisa a cada paciente con cita pendiente para manana. Si el servidor tiene "
        "configurado REMINDERS_TOKEN, exige la cabecera `X-Reminders-Token`."
    ),
    responses=_ERRORS,
)
def send_reminders(_: RemindersTokenDep, use_case: RemindersUseCaseDep) -> ReminderRunResponse:
    """Ejecuta una corrida de recordatorios y devuelve su resumen."""
    return ReminderRunResponse.from_report(use_case.execute())
