"""
This deployment hosts many tenants from one install, so upstream's installation-intelligence
traffic stays off unless an operator opts in. These tests pin "off means off" so a later merge
from upstream cannot quietly switch it back on.
"""

from types import SimpleNamespace
from unittest.mock import patch

from django.http import Http404
from django.test import RequestFactory, SimpleTestCase, TestCase, override_settings
from django.urls import resolve

from base.telemetry import scheduler
from base.telemetry.client import (
    can_send_anonymous,
    can_send_heartbeat,
    fetch_advisories,
    send_heartbeat,
    telemetry_available,
)
from base.telemetry.models import HorillaTelemetrySettings
from base.telemetry.sidebar import telemetry_settings_accessibility

OFF = dict(HORILLA_TELEMETRY=False, HORILLA_VERSION_CHECK=False)
SETTINGS_URL = "/settings/privacy-product-insights/"


class TelemetryDefaultsTests(SimpleTestCase):
    def test_both_channels_default_to_off(self):
        # Read the settings module, not the environment: a deployment may opt in, the code may not.
        from horilla.settings import base

        source = open(base.__file__, encoding="utf-8").read()
        self.assertIn('env.bool("HORILLA_TELEMETRY", default=False)', source)
        self.assertIn('env.bool("HORILLA_VERSION_CHECK", default=False)', source)

    def test_available_when_either_channel_is_allowed(self):
        with override_settings(**OFF):
            self.assertFalse(telemetry_available())
        with override_settings(HORILLA_TELEMETRY=True, HORILLA_VERSION_CHECK=False):
            self.assertTrue(telemetry_available())
        with override_settings(HORILLA_TELEMETRY=False, HORILLA_VERSION_CHECK=True):
            self.assertTrue(telemetry_available())


@override_settings(**OFF)
class TelemetryOffTests(TestCase):
    def test_nothing_is_scheduled_even_when_forced(self):
        with patch.object(scheduler, "_started", False), patch.object(
            scheduler, "try_scheduler_lock"
        ) as lock:
            self.assertFalse(scheduler._should_start())
            self.assertFalse(scheduler.start())
            self.assertFalse(scheduler.start(force=True))
        lock.assert_not_called()

    def test_nothing_is_sent(self):
        row = HorillaTelemetrySettings.load()
        row.ping_enabled = True
        row.anonymous_stats_enabled = True
        row.version_check_enabled = True
        self.assertFalse(can_send_heartbeat(row))
        self.assertFalse(can_send_anonymous(row))
        with patch("base.telemetry.client.requests.post") as post, patch(
            "base.telemetry.client.requests.get"
        ) as get:
            self.assertFalse(send_heartbeat(row))
            fetch_advisories(row)
        post.assert_not_called()
        get.assert_not_called()

    def test_settings_menu_entry_is_hidden_from_superusers(self):
        request = SimpleNamespace(user=SimpleNamespace(is_superuser=True))
        self.assertFalse(telemetry_settings_accessibility(request, None, None))
        with override_settings(HORILLA_TELEMETRY=True):
            self.assertTrue(telemetry_settings_accessibility(request, None, None))

    def test_every_page_answers_404(self):
        # Resolve through the URLconf so the guard around each view is what is exercised.
        for name in (
            "",
            "preview/",
            "send/",
            "regenerate/",
            "delete/",
            "prompt/",
            "dismiss-advisory/",
            "docs/",
        ):
            match = resolve(SETTINGS_URL + name)
            request = RequestFactory().post(SETTINGS_URL + name)
            request.user = SimpleNamespace(is_authenticated=True, is_superuser=True)
            with self.subTest(page=name or "settings"):
                with self.assertRaises(Http404):
                    match.func(request)

    def test_no_banner_prompts_a_superuser(self):
        from base.telemetry.context_processors import telemetry_banners

        request = RequestFactory().get("/")
        request.user = SimpleNamespace(is_authenticated=True, is_superuser=True)
        context = telemetry_banners(request)
        self.assertFalse(context["show_telemetry_prompt"])
        self.assertFalse(context["show_telemetry_advisory"])
