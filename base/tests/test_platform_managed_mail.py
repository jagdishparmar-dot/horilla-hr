"""Tenant mail servers locked when platform-managed."""

from django.core.exceptions import PermissionDenied, ValidationError
from django.test import TestCase
from django.urls import reverse

from base.models import DynamicEmailConfiguration
from horilla.testkit import make_company, make_employee, make_user


class PlatformManagedMailLockTests(TestCase):
    def setUp(self):
        self.company = make_company("Co")
        user = make_user("admin", is_superuser=True)
        make_employee(company=self.company, email="ada@example.com", user=user)
        self.client.force_login(user)
        self.user = user
        DynamicEmailConfiguration.objects.create(
            host="smtp.example.com",
            port=587,
            from_email="noreply@example.com",
            username="noreply@example.com",
            password="secret",
            use_tls=True,
            is_primary=True,
            is_platform_managed=True,
        )

    def test_platform_mail_locked(self):
        self.assertTrue(DynamicEmailConfiguration.platform_mail_locked())

    def test_create_mail_server_forbidden(self):
        response = self.client.get(reverse("create-mail-server"))
        self.assertEqual(response.status_code, 403)

    def test_update_mail_server_forbidden(self):
        row = DynamicEmailConfiguration.objects.get()
        response = self.client.get(reverse("update-mail-server", args=[row.pk]))
        self.assertEqual(response.status_code, 403)

    def test_delete_mail_server_forbidden(self):
        row = DynamicEmailConfiguration.objects.get()
        response = self.client.post(f"{reverse('mail-server-delete')}?ids={row.pk}")
        self.assertEqual(response.status_code, 403)

    def test_list_still_viewable(self):
        response = self.client.get(reverse("mail-server-conf"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "managed by the platform")

    def test_list_omits_edit_and_delete_controls(self):
        response = self.client.get(
            reverse("mail-server-list"), HTTP_HX_REQUEST="true"
        )
        self.assertEqual(response.status_code, 200)
        body = response.content.decode()
        self.assertNotIn("update-mail-server", body)
        self.assertNotIn("mail-server-delete", body)
        self.assertNotIn("create-outline", body)
        self.assertNotIn("trash-outline", body)
        self.assertIn("mail-server-test-email", body)

    def test_model_blocks_save_and_delete(self):
        row = DynamicEmailConfiguration.objects.get()
        row.host = "evil.example.com"
        with self.assertRaises(ValidationError):
            row.save()
        with self.assertRaises(PermissionDenied):
            row.delete()
        self.assertTrue(
            DynamicEmailConfiguration.objects.filter(
                pk=row.pk, host="smtp.example.com"
            ).exists()
        )
