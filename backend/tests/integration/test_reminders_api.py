"""Pruebas de integracion del endpoint de recordatorios."""

import pytest

from app.infrastructure.config import Settings, get_settings

pytestmark = pytest.mark.integration

URL = "/api/v1/appointment-reminders"

# El reloj de prueba esta congelado en 2026-10-01: "manana" es 2026-10-02.
TOMORROW_APPOINTMENT = {
    "patientId": 1,
    "doctorId": 1,
    "date": "2026-10-02",
    "startTime": "10:00:00",
    "reason": "Consulta de seguimiento del tratamiento",
}


def require_token(client, token: str) -> None:
    client.app.dependency_overrides[get_settings] = lambda: Settings(reminders_token=token)


def test_reminds_tomorrows_patients(client, notifier):
    client.post("/api/v1/appointments", json=TOMORROW_APPOINTMENT)

    response = client.post(URL)

    assert response.status_code == 200
    assert response.json() == {
        "date": "2026-10-02",
        "total": 1,
        "sent": 1,
        "skipped": 0,
        "failed": 0,
    }
    assert notifier.sent[-1][1].startswith("Recordatorio:")


def test_without_appointments_nothing_is_sent(client, notifier):
    response = client.post(URL)

    assert response.json()["total"] == 0
    assert notifier.call_count == 0


def test_a_configured_token_is_required(client, notifier):
    client.post("/api/v1/appointments", json=TOMORROW_APPOINTMENT)
    require_token(client, "s3cr3t")

    response = client.post(URL)

    assert response.status_code == 401
    assert response.json()["code"] == "UNAUTHORIZED"
    assert notifier.call_count == 1  # solo el aviso del agendado


def test_a_wrong_token_is_rejected(client):
    require_token(client, "s3cr3t")

    response = client.post(URL, headers={"X-Reminders-Token": "otro"})

    assert response.status_code == 401


def test_the_right_token_is_accepted(client):
    require_token(client, "s3cr3t")

    response = client.post(URL, headers={"X-Reminders-Token": "s3cr3t"})

    assert response.status_code == 200
