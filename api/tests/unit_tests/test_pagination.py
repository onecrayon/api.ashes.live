from api.tests.utils import monkeypatch_settings
from api.utils.pagination import replace_offset


def test_replace_offset_inserts_offset():
    """Non-zero offset is added to the query string as a string value."""
    result = replace_offset("http://localhost:8000/v2/cards", 10)
    assert "offset=10" in result


def test_replace_offset_removes_offset_when_zero():
    """Offset of 0 removes any existing offset parameter."""
    result = replace_offset("http://localhost:8000/v2/cards?offset=5", 0)
    assert "offset" not in result


def test_replace_offset_preserves_other_params():
    """Other query parameters are preserved alongside offset."""
    result = replace_offset("http://localhost:8000/v2/cards?limit=10&sort=name", 5)
    assert "limit=10" in result
    assert "sort=name" in result
    assert "offset=5" in result


def test_replace_offset_preserves_fragment():
    """URL fragment is preserved through offset replacement."""
    result = replace_offset("http://localhost:8000/v2/cards#section", 3)
    assert "#section" in result


def test_replace_offset_preserves_path():
    """URL path is preserved through offset replacement."""
    result = replace_offset("http://localhost:8000/v2/cards", 1)
    assert "/v2/cards" in result


def test_replace_offset_forces_https_in_production(monkeypatch):
    """Production environment forces HTTPS scheme."""
    monkeypatch_settings(monkeypatch, {"env": "production"})
    result = replace_offset("http://localhost:8000/v2/cards", 5)
    assert result.startswith("https://")


def test_replace_offset_uses_original_scheme_outside_production(monkeypatch):
    """Non-production environment preserves the original URL scheme."""
    monkeypatch_settings(monkeypatch, {"env": "development"})
    result = replace_offset("http://localhost:8000/v2/cards", 5)
    assert result.startswith("http://")

    https_result = replace_offset("https://example.com/v2/cards", 5)
    assert https_result.startswith("https://")


def test_replace_offset_uses_site_host_when_set(monkeypatch):
    """When site_host is set, it overrides the URL's netloc."""
    monkeypatch_settings(monkeypatch, {"site_host": "ashes.live"})
    result = replace_offset("http://localhost:8000/v2/cards", 5)
    assert "ashes.live" in result
    assert "localhost" not in result


def test_replace_offset_uses_original_host_when_site_host_is_none(monkeypatch):
    """Without site_host, the original URL netloc is used."""
    monkeypatch_settings(monkeypatch, {"site_host": None})
    result = replace_offset("http://localhost:8000/v2/cards", 5)
    assert "localhost:8000" in result
