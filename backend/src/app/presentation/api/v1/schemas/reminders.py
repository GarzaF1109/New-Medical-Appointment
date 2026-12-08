"""Esquemas HTTP del envio de recordatorios."""

from __future__ import annotations

from datetime import date as Date

from pydantic import BaseModel, ConfigDict

from app.application.use_cases.send_appointment_reminders import ReminderReport


class ReminderRunResponse(BaseModel):
    """Resumen de una corrida de recordatorios."""

    model_config = ConfigDict(
        json_schema_extra={
            "example": {"date": "2026-10-16", "total": 3, "sent": 2, "skipped": 1, "failed": 0}
        }
    )

    date: Date
    total: int
    sent: int
    skipped: int
    failed: int

    @classmethod
    def from_report(cls, report: ReminderReport) -> ReminderRunResponse:
        """Proyecta el resumen del caso de uso al contrato HTTP."""
        return cls(
            date=report.day,
            total=report.total,
            sent=report.sent,
            skipped=report.skipped,
            failed=report.failed,
        )
