"""Should-have control ops: notes/tags, notify, roles, capacity, delete, https."""

import os
from datetime import timedelta
from unittest import mock

from cryptography.fernet import Fernet
from django.core import mail
from django.test import Client, TestCase, override_settings
from django.utils import timezone

from control.models import Invoice, Operator, OperatorNotice, Plan, ProvisionJob, Tenant
from control.notify import (
    EVENT_BACKUP_FAILED,
    notify_job_failed,
    notify_operators,
    run_scheduled_operator_alerts,
)
from control.urls_public import normalize_tags, tenant_public_url

MULTI = override_settings(
    HORILLA_MULTITENANT=True,
    HORILLA_PLATFORM_DOMAIN="localhost",
    HORILLA_DASHBOARD_HOST="manage.localhost",
    ALLOWED_HOSTS=[".localhost", "manage.localhost", "testserver"],
    EMAIL_BACKEND="django.core.mail.backends.locmem.EmailBackend",
)


def _key():
    return mock.patch.dict(
        os.environ,
        {"TENANT_DB_FERNET_KEY": Fernet.generate_key().decode()},
    )


def _operator(email, *, staff=True, support=False):
    op = Operator(
        email=email, is_staff=staff, is_support=support, is_active=True
    )
    op.set_password("correct-horse")
    op.save()
    return op


def _tenant(slug, **kwargs):
    plan = kwargs.pop("plan", "starter")
    tenant = Tenant(
        name=kwargs.pop("name", slug.title()),
        slug=slug,
        status=kwargs.pop("status", Tenant.Status.ACTIVE),
        db_name=f"tenant_{slug}",
        db_user=f"tenant_{slug}",
        plan_fk=kwargs.pop("plan_fk", None) or Plan.objects.get(code=plan),
    )
    for key, value in kwargs.items():
        setattr(tenant, key, value)
    tenant.save()
    return tenant


@MULTI
class NotesTagsTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()
        self.client = Client(HTTP_HOST="manage.localhost")
        self.op = _operator("notes@example.com")
        self.client.post(
            "/control/login/",
            {"email": self.op.email, "password": "correct-horse"},
        )

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_normalize_tags(self):
        self.assertEqual(normalize_tags(" VIP, churn risk,,VIP "), "vip,churn-risk")

    def test_save_notes_and_filter_by_tag(self):
        tenant = _tenant("noteco")
        response = self.client.post(
            f"/control/tenants/{tenant.slug}/notes/",
            {
                "sales_owner": "Ada",
                "tags": "vip, enterprise",
                "internal_notes": "Key account",
            },
        )
        self.assertEqual(response.status_code, 302)
        tenant.refresh_from_db()
        self.assertEqual(tenant.sales_owner, "Ada")
        self.assertEqual(tenant.tags, "vip,enterprise")
        self.assertEqual(tenant.internal_notes, "Key account")
        listed = self.client.get("/control/?tag=vip")
        self.assertContains(listed, "noteco")


@MULTI
class NotifyTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()
        _operator("alert@example.com")

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_notify_dedupes_per_day(self):
        tenant = _tenant("mailco")
        self.assertTrue(
            notify_operators("test_event", "Subject", "Body", tenant=tenant)
        )
        self.assertEqual(len(mail.outbox), 1)
        self.assertFalse(
            notify_operators("test_event", "Subject", "Body", tenant=tenant)
        )
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(OperatorNotice.objects.count(), 1)

    def test_job_failed_backup_notifies(self):
        tenant = _tenant("bakfail")
        job = ProvisionJob.objects.create(
            tenant=tenant,
            kind=ProvisionJob.Kind.BACKUP,
            status=ProvisionJob.Status.FAILED,
            error="disk",
        )
        notify_job_failed(job)
        self.assertEqual(mail.outbox[0].subject, f"[ClockMe] Backup failed: {tenant.slug}")
        self.assertTrue(
            OperatorNotice.objects.filter(
                event=EVENT_BACKUP_FAILED, tenant=tenant
            ).exists()
        )


@MULTI
class SupportRoleTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()
        self.client = Client(HTTP_HOST="manage.localhost")
        self.support = _operator("support@example.com", staff=False, support=True)
        self.client.post(
            "/control/login/",
            {"email": self.support.email, "password": "correct-horse"},
        )

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_support_can_view_directory_but_not_purge(self):
        tenant = _tenant("softco")
        home = self.client.get("/control/")
        self.assertEqual(home.status_code, 200)
        purge = self.client.post(
            f"/control/tenants/{tenant.slug}/remove/",
            {
                "confirm_slug": tenant.slug,
                "backup_confirmed": "on",
                "customer_notified": "on",
                "suspend_acknowledged": "on",
            },
        )
        self.assertEqual(purge.status_code, 403)
        plans = self.client.get("/control/plans/")
        self.assertEqual(plans.status_code, 403)
        create = self.client.get("/control/plans/new/")
        self.assertEqual(create.status_code, 403)


@MULTI
class CapacityAndHttpsTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()
        self.client = Client(HTTP_HOST="manage.localhost")
        self.op = _operator("cap@example.com")
        self.client.post(
            "/control/login/",
            {"email": self.op.email, "password": "correct-horse"},
        )

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_capacity_page_and_csv(self):
        _tenant("capco", active_seats=8, seat_limit=10)
        page = self.client.get("/control/capacity/")
        self.assertEqual(page.status_code, 200)
        self.assertContains(page, "capco")
        csv_resp = self.client.get("/control/capacity/export.csv")
        self.assertEqual(csv_resp.status_code, 200)
        self.assertIn(b"capco", csv_resp.content)

    @override_settings(HORILLA_PUBLIC_HTTPS=True)
    def test_public_url_https_when_forced(self):
        self.assertTrue(
            tenant_public_url("acme.example.com").startswith("https://")
        )

    def test_localhost_stays_http(self):
        with self.settings(HORILLA_PUBLIC_HTTPS=True, SECURE_SSL_REDIRECT=True):
            self.assertTrue(
                tenant_public_url("demo.localhost").startswith("http://")
            )


@MULTI
class DeleteChecklistTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()
        self.client = Client(HTTP_HOST="manage.localhost")
        self.op = _operator("del@example.com", staff=True)
        self.client.post(
            "/control/login/",
            {"email": self.op.email, "password": "correct-horse"},
        )

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_delete_requires_checklist(self):
        tenant = _tenant("delco")
        bad = self.client.post(
            f"/control/tenants/{tenant.slug}/delete/",
            {"confirm_slug": tenant.slug},
        )
        self.assertEqual(bad.status_code, 400)
        with mock.patch("control.views.enqueue_delete") as enqueue:
            enqueue.return_value = ProvisionJob(
                pk=1, kind=ProvisionJob.Kind.DELETE, tenant=tenant
            )
            ok = self.client.post(
                f"/control/tenants/{tenant.slug}/delete/",
                {
                    "confirm_slug": tenant.slug,
                    "backup_confirmed": "on",
                    "customer_notified": "on",
                    "suspend_acknowledged": "on",
                },
            )
        self.assertEqual(ok.status_code, 302)
        enqueue.assert_called_once()


@MULTI
class PlanConfirmTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()
        self.client = Client(HTTP_HOST="manage.localhost")
        self.op = _operator("planw@example.com")
        self.client.post(
            "/control/login/",
            {"email": self.op.email, "password": "correct-horse"},
        )

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_confirm_then_optional_skip_invoice(self):
        tenant = _tenant("wizco")
        review = self.client.post(
            f"/control/tenants/{tenant.slug}/subscription/",
            {"plan": "growth"},
        )
        self.assertEqual(review.status_code, 200)
        saved = self.client.post(
            f"/control/tenants/{tenant.slug}/subscription/",
            {"plan": "growth", "confirmed": "on"},
        )
        self.assertEqual(saved.status_code, 302)
        tenant.refresh_from_db()
        self.assertEqual(tenant.plan_fk.code, "growth")
        self.assertEqual(Invoice.objects.filter(tenant=tenant).count(), 0)
