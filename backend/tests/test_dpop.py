import pytest

from app.core.dpop import require_dpop
from app.core.exceptions import AppError


def test_dpop_ausente_e_401():
    with pytest.raises(AppError) as caught:
        require_dpop(proof=None, method="POST", url="http://localhost/api/v1/auth/login")
    assert caught.value.status_code == 401


def test_dpop_invalido_e_401():
    with pytest.raises(AppError) as caught:
        require_dpop(proof="nao.e.jwt", method="POST", url="http://localhost/api/v1/auth/login")
    assert caught.value.status_code == 401
