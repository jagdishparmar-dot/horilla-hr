"""Platform SMTP template and seed-into-tenant jobs."""

import os
from unittest import mock

from cryptography.fernet import Fernet
from django.test import Client, TestCase, override_settings

from control.crypto import encrypt_tenant_password
from control.models import Operator, PlatformEmailConfig, ProvisionJob, Tenant
from control.provisioning import (
    ProvisionError,
    apply_platform_email_config,
    enqueue_seed_email,
    seed_platform_email,
)


def _fernet_env():
    return mock.patch.dict(
        os.environ, {"TENANT_DB_FERNET_KEY": Fernet.generate_key().decode()}
    )


def _ready_config(**overrides):
    cfg = PlatformEmailConfig.load()
    cfg.enabled = True
    cfg.host = "smtp.example.com"
    cfg.port = 587
    cfg.from_email = "noreply@example.com"
    cfg.username = "noreply@example.com"
    cfg.display_name = "ClockMe"
    cfg.use_tls = True
    cfg.use_ssl = False
    cfg.set_password("smtp-secret")
    for key, value in overrides.items():
        setattr(cfg, key, value)
    cfg.save()
    return cfg


@override_settings(HORILLA_MULTITENANT=True)
class PlatformEmailConfigTests(TestCase):
    def test_is_ready_requires_enabled_and_password(self):
        with _fernet_env():
            cfg = PlatformEmailConfig.load()
            self.assertFalse(cfg.is_ready())
            cfg = _ready_config()
            self.assertTrue(cfg.is_ready())
            cfg.enabled = False
            cfg.save(update_fields=["enabled"])
            self.assertFalse(PlatformEmailConfig.load().is_ready())

    def test_password_round_trip_uses_fernet(self):
        with _fernet_env():
            cfg = _ready_config()
            self.assertNotEqual(cfg.password_encrypted, "smtp-secret")
            self.assertEqual(cfg.password(), "smtp-secret")


@override_settings(HORILLA_MULTITENANT=True)
class SeedEmailJobTests(TestCase):
    def setUp(self):
        self._env = _fernet_env()
        self._env.start()
        self.addCleanup(self._env.stop)
        self.tenant = Tenant.objects.create(
            name="Acme",
            slug="acme",
            status=Tenant.Status.ACTIVE,
            db_password_encrypted=encrypt_tenant_password("db-secret"),
        )

    def test_enqueue_requires_ready_config(self):
        with self.assertRaises(ProvisionError):
            enqueue_seed_email(self.tenant)
        _ready_config()
        job = enqueue_seed_email(self.tenant)
        self.assertEqual(job.kind, ProvisionJob.Kind.SEED_EMAIL)
        self.assertEqual(job.status, ProvisionJob.Status.QUEUED)

    def test_apply_creates_managed_primary(self):
        cfg = _ready_config()
        with mock.patch("base.models.DynamicEmailConfiguration") as Model:
            qs = mock.MagicMock()
            Model.objects.filter.return_value = qs
            qs.first.return_value = None
            qs.delete.return_value = None
            qs.update.return_value = 0
            apply_platform_email_config(cfg)
            Model.objects.create.assert_called_once()
            kwargs = Model.objects.create.call_args.kwargs
            self.assertTrue(kwargs["is_platform_managed"])
            self.assertTrue(kwargs["is_primary"])
            self.assertEqual(kwargs["host"], "smtp.example.com")
            self.assertEqual(kwargs["password"], "smtp-secret")

    def test_seed_platform_email_opens_tenant_then_applies(self):
        _ready_config()
        with mock.patch(
            "control.provisioning.ensure_tenant_connection", return_value="tenant_acme"
        ) as ensure, mock.patch(
            "control.provisioning.activate_tenant_alias", return_value="tok"
        ), mock.patch(
            "control.provisioning.clear_tenant_alias"
        ) as clear, mock.patch(
            "control.provisioning.apply_platform_email_config"
        ) as apply:
            seed_platform_email(self.tenant)
        ensure.assert_called_once_with(self.tenant)
        apply.assert_called_once()
        clear.assert_called_once_with("tok")


@override_settings(
    HORILLA_MULTITENANT=True,
    HORILLA_PLATFORM_DOMAIN="localhost",
    ALLOWED_HOSTS=["manage.localhost", "localhost", "testserver"],
)
class PlatformEmailViewTests(TestCase):
    def setUp(self):
        self._env = _fernet_env()
        self._env.start()
        self.addCleanup(self._env.stop)
        self.operator = Operator(email="ops@example.com", is_staff=True, is_active=True)
        self.operator.set_password("correct-horse")
        self.operator.save()
        self.client = Client(HTTP_HOST="manage.localhost")
        logged_in = self.client.post(
            "/control/login/",
            {"email": "ops@example.com", "password": "correct-horse"},
        )
        self.assertNotEqual(logged_in.status_code, 200)

    def test_save_platform_email(self):
        response = self.client.post(
            "/control/platform-email/",
            {
                "enabled": "on",
                "host": "smtp.example.com",
                "port": "587",
                "from_email": "noreply@example.com",
                "username": "noreply@example.com",
                "display_name": "ClockMe",
                "password": "smtp-secret",
                "use_tls": "on",
            },
        )
        self.assertEqual(response.status_code, 302)
        cfg = PlatformEmailConfig.load()
        self.assertTrue(cfg.is_ready())
        self.assertEqual(cfg.host, "smtp.example.com")

    def test_seed_email_queues_job(self):
        _ready_config()
        tenant = Tenant.objects.create(
            name="Acme",
            slug="acme",
            status=Tenant.Status.ACTIVE,
            db_password_encrypted=encrypt_tenant_password("db-secret"),
        )
        response = self.client.post("/control/tenants/acme/seed-email/")
        self.assertEqual(response.status_code, 302)
        self.assertTrue(
            ProvisionJob.objects.filter(
                tenant=tenant, kind=ProvisionJob.Kind.SEED_EMAIL
            ).exists()
        )
