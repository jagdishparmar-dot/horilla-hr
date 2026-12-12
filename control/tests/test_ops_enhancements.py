"""Must-have control ops: health extras, bulk, billing actions, pagination, retry, SLA."""

import os
from datetime import timedelta
from unittest import mock

from cryptography.fernet import Fernet
from django.test import Client, RequestFactory, TestCase, override_settings
from django.utils import timezone

from control.models import (
    Invoice,
    Operator,
    OperatorAudit,
    Plan,
    PlatformEmailConfig,
    ProvisionJob,
    Tenant,
)
from control.ops import (
    backup_sla_label,
    can_retry_job,
    enqueue_bulk,
    job_recovery_hint,
    paginate,
    retry_failed_job,
)
MULTI = override_settings(
    HORILLA_MULTITENANT=True,
    HORILLA_PLATFORM_DOMAIN="localhost",
    HORILLA_DASHBOARD_HOST="manage.localhost",
    ALLOWED_HOSTS=[".localhost", "manage.localhost", "testserver"],
)


def _key():
    return mock.patch.dict(
        os.environ,
        {"TENANT_DB_FERNET_KEY": Fernet.generate_key().decode()},
    )


def _operator(email="ops-enh@example.com", *, staff=True):
    operator = Operator(email=email, is_staff=staff, is_active=True)
    operator.set_password("correct-horse")
    operator.save()
    return operator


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
class OpsHelperTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_backup_sla_labels(self):
        now = timezone.now()
        self.assertEqual(backup_sla_label(None, now=now)["tone"], "danger")
        self.assertEqual(
            backup_sla_label(now - timedelta(hours=3), now=now)["tone"], "ok"
        )
        self.assertEqual(
            backup_sla_label(now - timedelta(days=10), now=now)["tone"], "warn"
        )

    def test_job_recovery_hint_and_retry_gate(self):
        tenant = _tenant("hintco")
        ok = ProvisionJob.objects.create(
            tenant=tenant,
            kind=ProvisionJob.Kind.MIGRATE,
            status=ProvisionJob.Status.SUCCEEDED,
        )
        self.assertEqual(job_recovery_hint(ok), "")
        self.assertFalse(can_retry_job(ok))
        failed = ProvisionJob.objects.create(
            tenant=tenant,
            kind=ProvisionJob.Kind.BACKUP,
            status=ProvisionJob.Status.FAILED,
            error="disk full",
        )
        hint = job_recovery_hint(failed)
        self.assertIn("Backup failed", hint)
        self.assertIn("disk full", hint)
        self.assertTrue(can_retry_job(failed))

    def test_retry_failed_backup_enqueues_new_job(self):
        tenant = _tenant("retryco")
        failed = ProvisionJob.objects.create(
            tenant=tenant,
            kind=ProvisionJob.Kind.BACKUP,
            status=ProvisionJob.Status.FAILED,
            error="boom",
        )
        queued = retry_failed_job(failed)
        self.assertEqual(queued.kind, ProvisionJob.Kind.BACKUP)
        self.assertEqual(queued.status, ProvisionJob.Status.QUEUED)
        self.assertNotEqual(queued.pk, failed.pk)

    def test_paginate_returns_page(self):
        request = RequestFactory().get("/control/?page=2")
        page_obj, items = paginate(request, list(range(30)), per_page=10)
        self.assertEqual(page_obj.number, 2)
        self.assertEqual(items, list(range(10, 20)))

    def test_enqueue_bulk_migrate(self):
        ready = _tenant("bulkok", status=Tenant.Status.ACTIVE)
        _tenant("bulksus", status=Tenant.Status.SUSPENDED)
        with mock.patch("control.ops.enqueue_migrate") as enqueue:
            enqueue.side_effect = lambda t: ProvisionJob.objects.create(
                tenant=t, kind=ProvisionJob.Kind.MIGRATE, status=ProvisionJob.Status.QUEUED
            )
            result = enqueue_bulk("migrate")
        self.assertEqual(result["enqueued"], 1)
        self.assertEqual(result["skipped"], 0)
        enqueue.assert_called_once_with(ready)

    def test_enqueue_bulk_seed_requires_platform_email(self):
        _tenant("seedwait")
        cfg = PlatformEmailConfig.load()
        cfg.enabled = False
        cfg.save()
        result = enqueue_bulk("seed_email")
        self.assertEqual(result["enqueued"], 0)
        self.assertGreaterEqual(result["skipped"], 1)


@MULTI
class OpsViewTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()
        self.client = Client(HTTP_HOST="manage.localhost")
        self.operator = _operator()
        self.client.post(
            "/control/login/",
            {"email": self.operator.email, "password": "correct-horse"},
        )

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_directory_shows_backup_sla_and_paginates(self):
        for i in range(26):
            _tenant(f"dir{i:02d}")
        response = self.client.get("/control/")
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "No backup")
        self.assertContains(response, "Page 1 of")
        page2 = self.client.get("/control/?page=2")
        self.assertEqual(page2.status_code, 200)
        self.assertContains(page2, "Page 2 of")

    def test_audit_and_billing_search(self):
        tenant = _tenant("searchco")
        OperatorAudit.objects.create(
            operator=self.operator,
            slug=tenant.slug,
            action=OperatorAudit.Action.MIGRATE,
            category=OperatorAudit.Category.PROVISIONING,
            detail="searchable-audit-token",
        )
        Invoice.objects.create(
            tenant=tenant,
            plan_code="starter",
            cadence=Tenant.Cadence.MONTHLY,
            seat_count=5,
            amount_rupees=999,
            status=Invoice.Status.OPEN,
            period_label="December 2026",
            issued_on=timezone.localdate(),
            due_on=timezone.localdate(),
        )
        audit = self.client.get("/control/audit/?q=searchable-audit-token")
        self.assertEqual(audit.status_code, 200)
        self.assertContains(audit, "searchable-audit-token")
        billing = self.client.get("/control/billing/?q=searchco")
        self.assertEqual(billing.status_code, 200)
        self.assertContains(billing, "searchco")

    def test_bulk_ops_page_and_post(self):
        _tenant("bulkpost")
        get = self.client.get("/control/bulk/")
        self.assertEqual(get.status_code, 200)
        self.assertContains(get, "Queue migrates")
        with mock.patch("control.views.enqueue_bulk") as enqueue:
            enqueue.return_value = {"enqueued": 1, "skipped": 0, "errors": []}
            post = self.client.post("/control/bulk/", {"kind": "migrate"})
        self.assertEqual(post.status_code, 200)
        enqueue.assert_called_once_with("migrate")

    def test_issue_invoice_from_tenant_detail(self):
        tenant = _tenant("issueui")
        response = self.client.post(f"/control/tenants/{tenant.slug}/issue-invoice/")
        self.assertEqual(response.status_code, 302)
        self.assertEqual(Invoice.objects.filter(tenant=tenant).count(), 1)

    def test_job_retry_from_detail(self):
        tenant = _tenant("retryui")
        failed = ProvisionJob.objects.create(
            tenant=tenant,
            kind=ProvisionJob.Kind.MIGRATE,
            status=ProvisionJob.Status.FAILED,
            error="schema",
        )
        with mock.patch("control.views.retry_failed_job") as retry:
            retry.return_value = ProvisionJob.objects.create(
                tenant=tenant,
                kind=ProvisionJob.Kind.MIGRATE,
                status=ProvisionJob.Status.QUEUED,
            )
            response = self.client.post(
                f"/control/tenants/{tenant.slug}/jobs/{failed.pk}/retry/"
            )
        self.assertEqual(response.status_code, 302)
        retry.assert_called_once()

    def test_tenant_detail_shows_health_jobs_and_invoices(self):
        tenant = _tenant(
            "detailui",
            status=Tenant.Status.TRIALING,
            trial_ends_at=timezone.now() + timedelta(days=5),
        )
        ProvisionJob.objects.create(
            tenant=tenant,
            kind=ProvisionJob.Kind.BACKUP,
            status=ProvisionJob.Status.FAILED,
            error="s3 timeout",
        )
        with mock.patch("control.health._probe_connection"), mock.patch(
            "control.health._platform_mail_managed", return_value=False
        ), mock.patch(
            "control.heartbeat.heartbeat_status", return_value=("ok", None)
        ):
            response = self.client.get(
                f"/control/tenants/{tenant.slug}/?section=operations"
            )
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "provisioner")
        self.assertContains(response, "Force backup")
        self.assertContains(response, "Retry")
        overview = self.client.get(
            f"/control/tenants/{tenant.slug}/?section=overview"
        )
        self.assertContains(overview, "Issue invoice")
        self.assertContains(overview, "Trial ends in 5 days")


@MULTI
class HealthExtrasTests(TestCase):
    def setUp(self):
        super().setUp()
        self._env = _key()
        self._env.start()

    def tearDown(self):
        self._env.stop()
        super().tearDown()

    def test_jobs_mail_and_provisioner_lines(self):
        from control.health import tenant_health

        tenant = _tenant("healthx")
        ProvisionJob.objects.create(
            tenant=tenant,
            kind=ProvisionJob.Kind.MIGRATE,
            status=ProvisionJob.Status.FAILED,
            finished_at=timezone.now(),
            error="x",
        )
        with mock.patch("control.health._probe_connection"), mock.patch(
            "control.health._platform_mail_managed", return_value=True
        ), mock.patch(
            "control.heartbeat.heartbeat_status", return_value=("ok", None)
        ):
            lines = {line.name: line for line in tenant_health(tenant)}
        self.assertEqual(lines["jobs"].status, "failed")
        self.assertEqual(lines["mail"].status, "healthy")
        self.assertEqual(lines["provisioner"].status, "healthy")
