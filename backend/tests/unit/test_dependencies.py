"""Pruebas del cableado de dependencias."""

import pytest

from app.presentation.dependencies import SessionDep

pytestmark = pytest.mark.unit


def test_the_session_commits_before_the_response_is_sent():
    """La sesion debe cerrarse (commit) antes de responder.

    Con el alcance por defecto de FastAPI ("request") el commit corria despues
    de enviar la respuesta: el frontend podia releer el catalogo antes de que
    el alta estuviera confirmada y mostrar la lista sin el registro nuevo.
    """
    depends = SessionDep.__metadata__[0]

    assert depends.scope == "function"
