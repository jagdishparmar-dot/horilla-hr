from functools import wraps

from django.http import Http404
from django.urls import path

from base.telemetry import views
from base.telemetry.client import telemetry_available


def _only_when_available(view):
    """Answer 404 for every Privacy & Product Insights page while the deployment forbids both channels."""

    @wraps(view)
    def wrapper(request, *args, **kwargs):
        if not telemetry_available():
            raise Http404()
        return view(request, *args, **kwargs)

    return wrapper


urlpatterns = [
    path(
        "settings/privacy-product-insights/",
        _only_when_available(views.telemetry_settings_view),
        name="telemetry-settings",
    ),
    path(
        "settings/privacy-product-insights/preview/",
        _only_when_available(views.telemetry_preview_view),
        name="telemetry-preview",
    ),
    path(
        "settings/privacy-product-insights/send/",
        _only_when_available(views.telemetry_send_view),
        name="telemetry-send",
    ),
    path(
        "settings/privacy-product-insights/regenerate/",
        _only_when_available(views.telemetry_regenerate_view),
        name="telemetry-regenerate",
    ),
    path(
        "settings/privacy-product-insights/delete/",
        _only_when_available(views.telemetry_delete_view),
        name="telemetry-delete",
    ),
    path(
        "settings/privacy-product-insights/prompt/",
        _only_when_available(views.telemetry_prompt_view),
        name="telemetry-prompt",
    ),
    path(
        "settings/privacy-product-insights/dismiss-advisory/",
        _only_when_available(views.telemetry_dismiss_advisory_view),
        name="telemetry-dismiss-advisory",
    ),
    path(
        "settings/privacy-product-insights/docs/",
        _only_when_available(views.telemetry_docs_view),
        name="telemetry-docs",
    ),
]
