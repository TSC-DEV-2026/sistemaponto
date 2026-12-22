import pytest
from starlette.requests import Request

from app.api.middleware import _needs_csrf


def _request(headers: dict[str, str], path: str = "/api/v1/auth/login", method: str = "POST") -> Request:
    raw = [(key.lower().encode(), value.encode()) for key, value in headers.items()]
    return Request(
        {
            "type": "http",
            "http_version": "1.1",
            "method": method,
            "scheme": "http",
            "path": path,
            "raw_path": path.encode(),
            "query_string": b"",
            "headers": raw,
            "client": ("127.0.0.1", 123),
            "server": ("test", 80),
        }
    )


def test_app_sem_bearer_nao_exige_csrf():
    request = _request({"x-client": "mobile"})
    assert _needs_csrf(request) is False


def test_site_sem_bearer_exige_csrf():
    request = _request({"x-client": "web"})
    assert _needs_csrf(request) is True


def test_bearer_nao_exige_csrf():
    request = _request({"x-client": "web", "authorization": "Bearer token"})
    assert _needs_csrf(request) is False


@pytest.mark.parametrize(
    "path",
    [
        "/api/v1/clock-devices",
        "/api/v1/clock-devices/face-punches",
        "/api/v1/clock-devices/qr-punches",
    ],
)
def test_aparelho_nao_exige_csrf_nas_chamadas_dele(path):
    assert _needs_csrf(_request({"x-client": "device"}, path)) is False


@pytest.mark.parametrize(
    ("method", "path"),
    [
        ("POST", "/api/v1/auth/login"),
        ("POST", "/api/v1/clock-release-codes"),
        ("DELETE", "/api/v1/clock-devices/1"),
    ],
)
def test_aparelho_exige_csrf_no_resto(method, path):
    assert _needs_csrf(_request({"x-client": "device"}, path, method)) is True


def test_site_exige_csrf_nas_chamadas_do_aparelho():
    assert _needs_csrf(_request({"x-client": "web"}, "/api/v1/clock-devices")) is True
