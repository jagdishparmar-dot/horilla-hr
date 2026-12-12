"""Operator email alerts. Failures never raise into job loops."""

import logging

from django.conf import settings
from django.core.mail import get_connection
from django.core.mail.message import EmailMessage
from django.db import IntegrityError, transaction
from django.db.models import Q
from django.utils import timezone

from control.models import Operator, OperatorNotice, Tenant

logger = logging.getLogger(__name__)

EVENT_CREATE_FAILED = "create_failed"
EVENT_BACKUP_FAILED = "backup_failed"
EVENT_TRIAL_ENDING = "trial_ending"
EVENT_PAST_DUE = "past_due"
EVENT_PROVISIONER_STALE = "provisioner_stale"


def _send_operator_mail(subject: str, body: str, recipients: list[str]) -> None:
    """Send without Horilla's tenant DynamicEmailConfiguration lookup."""
    from base.backends import message_init

    from_email = getattr(settings, "DEFAULT_FROM_EMAIL", None) or "noreply@localhost"
    msg = object.__new__(EmailMessage)
    message_init(msg, subject, body, from_email, recipients)
    connection = get_connection(fail_silently=False)
    connection.send_messages([msg])


def notify_operators(event: str, subject: str, body: str, *, tenant=None) -> bool:
    """Send once per event/tenant/day to active control operators. Returns True if sent."""
    day = timezone.localdate()
    tenant_id = tenant.pk if tenant is not None else None
    try:
        with transaction.atomic():
            OperatorNotice.objects.create(event=event, tenant_id=tenant_id, day=day)
    except IntegrityError:
        return False
    recipients = list(
        Operator.objects.filter(is_active=True)
        .filter(Q(is_staff=True) | Q(is_support=True))
        .values_list("email", flat=True)
    )
    if not recipients:
        return False
    try:
        _send_operator_mail(subject, body, recipients)
    except Exception:  # noqa: BLE001 - alerts must not break callers
        logger.exception("Operator notify failed for %s", event)
        return False
    return True


def notify_job_failed(job) -> None:
    from control.models import ProvisionJob

    kind = job.kind
    tenant = job.tenant
    err = (job.error or "").strip() or "unknown error"
    if kind == ProvisionJob.Kind.CREATE:
        notify_operators(
            EVENT_CREATE_FAILED,
            f"[ClockMe] Provision failed: {tenant.slug}",
            f"Create/provision job failed for {tenant.slug}.\nError: {err}",
            tenant=tenant,
        )
    elif kind == ProvisionJob.Kind.BACKUP:
        notify_operators(
            EVENT_BACKUP_FAILED,
            f"[ClockMe] Backup failed: {tenant.slug}",
            f"Backup job failed for {tenant.slug}.\nError: {err}",
            tenant=tenant,
        )


def notify_past_due(tenant: Tenant) -> None:
    notify_operators(
        EVENT_PAST_DUE,
        f"[ClockMe] Past due: {tenant.slug}",
        f"Tenant {tenant.name} ({tenant.slug}) was marked past due.",
        tenant=tenant,
    )


def run_scheduled_operator_alerts() -> dict:
    """Trial ending soon + provisioner stale. Safe to call from the scheduler."""
    from datetime import timedelta

    from control.heartbeat import heartbeat_status

    sent = {"trial": 0, "stale": 0}
    now = timezone.now()
    soon = now + timedelta(days=3)
    for tenant in Tenant.objects.filter(
        status=Tenant.Status.TRIALING,
        trial_ends_at__isnull=False,
        trial_ends_at__lte=soon,
        trial_ends_at__gte=now,
    ):
        if notify_operators(
            EVENT_TRIAL_ENDING,
            f"[ClockMe] Trial ending: {tenant.slug}",
            f"Trial for {tenant.name} ({tenant.slug}) ends at {tenant.trial_ends_at}.",
            tenant=tenant,
        ):
            sent["trial"] += 1
    status, _beat = heartbeat_status()
    if status in ("stale", "missing"):
        if notify_operators(
            EVENT_PROVISIONER_STALE,
            "[ClockMe] Provisioner heartbeat stale",
            f"Provisioner heartbeat status is {status}. Check the worker.",
        ):
            sent["stale"] += 1
    return sent
