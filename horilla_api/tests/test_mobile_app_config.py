"""GET /api/v1/mobile/app-config/ — ClockMe Android update policy."""

from django.test import TestCase, override_settings
from rest_framework.test import APIClient

URL = "/api/v1/mobile/app-config/"


class MobileAppConfigTests(TestCase):
    def setUp(self):
        self.client = APIClient()

    def test_allow_anonymous(self):
        response = self.client.get(URL)
        self.assertEqual(response.status_code, 200, response.content)
        self.assertIn("android", response.data)
        self.assertIn("store_url", response.data["android"])

    @override_settings(
        CLOCKME_ANDROID_MIN_VERSION="1.0.5",
        CLOCKME_ANDROID_LATEST_VERSION="1.0.6",
        CLOCKME_ANDROID_STORE_URL="https://play.google.com/store/apps/details?id=com.codefest.clockme",
    )
    def test_includes_versions_when_configured(self):
        response = self.client.get(URL)
        self.assertEqual(response.status_code, 200)
        android = response.data["android"]
        self.assertEqual(android["min_version"], "1.0.5")
        self.assertEqual(android["latest_version"], "1.0.6")
        self.assertIn("com.codefest.clockme", android["store_url"])

    @override_settings(
        CLOCKME_ANDROID_MIN_VERSION="",
        CLOCKME_ANDROID_LATEST_VERSION="",
    )
    def test_omits_empty_versions(self):
        response = self.client.get(URL)
        self.assertEqual(response.status_code, 200)
        android = response.data["android"]
        self.assertNotIn("min_version", android)
        self.assertNotIn("latest_version", android)
