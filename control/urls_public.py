"""Public tenant/control URL builders. Prefer https in production."""

from django.conf import settings


def public_url_scheme(*, request=None) -> str:
    """https when production TLS is on; http for local/dev hosts."""
    if getattr(settings, "HORILLA_PUBLIC_HTTPS", None) is True:
        return "https"
    if getattr(settings, "HORILLA_PUBLIC_HTTPS", None) is False:
        return "http"
    if getattr(settings, "SECURE_SSL_REDIRECT", False):
        return "https"
    if request is not None and getattr(request, "is_secure", lambda: False)():
        return "https"
    return "http"


def tenant_public_url(host: str, path: str = "/", *, request=None) -> str:
    """Absolute URL for a tenant host. Never embeds credentials."""
    name = (host or "").strip().lower().rstrip(".")
    if not name:
        return ""
    if not path.startswith("/"):
        path = f"/{path}"
    scheme = public_url_scheme(request=request)
    # Local / *.localhost hosts always stay on http for operator deep links.
    bare = name.split(":", 1)[0]
    if bare in {"localhost", "127.0.0.1"} or bare.endswith(".localhost"):
        scheme = "http"
    return f"{scheme}://{name}{path}"


def normalize_tags(raw: str) -> str:
    """Lowercase, strip, de-dupe, comma-join."""
    seen = []
    for part in (raw or "").replace(";", ",").split(","):
        tag = part.strip().lower().replace(" ", "-")
        if tag and tag not in seen:
            seen.append(tag)
    return ",".join(seen)
