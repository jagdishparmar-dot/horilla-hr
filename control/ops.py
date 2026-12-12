"""Shared control-plane ops helpers: pagination, job recovery, bulk enqueue."""

from django.core.paginator import Paginator
from django.utils import timezone

from control.models import PlatformEmailConfig, ProvisionJob, Tenant
from control.provisioning import (
    ProvisionError,
    enqueue_backup,
    enqueue_migrate,
    enqueue_seed_email,
)

PAGE_SIZE = 25
BULK_READY_STATUSES = (
    Tenant.Status.ACTIVE,
    Tenant.Status.TRIALING,
    Tenant.Status.PAST_DUE,
)


def paginate(request, items, *, per_page=PAGE_SIZE, page_param="page"):
    """Paginate a queryset or sequence. Returns (page_obj, page_items)."""
    paginator = Paginator(items, per_page)
    page_obj = paginator.get_page(request.GET.get(page_param) or 1)
    return page_obj, list(page_obj.object_list)


def job_recovery_hint(job) -> str:
    """Short operator guidance for a failed job. Never includes secrets."""
    if job.status != ProvisionJob.Status.FAILED:
        return ""
    kind = job.kind
    err = (job.error or "").strip() or "unknown error"
    if kind == ProvisionJob.Kind.CREATE:
        return (
            f"Create failed ({err}). Use Retry — finished steps are skipped. "
            "Check Postgres role/DB limits if it fails again."
        )
    if kind == ProvisionJob.Kind.MIGRATE:
        return (
            f"Migrate failed ({err}). Queue Migrate again after fixing the schema error. "
            "Suspended tenants need an explicit include."
        )
    if kind == ProvisionJob.Kind.BACKUP:
        return (
            f"Backup failed ({err}). Queue Backup again. "
            "Confirm disk/S3 credentials if dumps never appear."
        )
    if kind == ProvisionJob.Kind.SEED_EMAIL:
        return (
            f"Seed email failed ({err}). Confirm Platform email is Ready, then Seed email again."
        )
    if kind == ProvisionJob.Kind.RESTORE:
        return (
            f"Restore failed ({err}). Pick another dump or fix store access, then Restore again."
        )
    if kind in (ProvisionJob.Kind.DELETE, ProvisionJob.Kind.PURGE):
        return f"{kind} failed ({err}). Staff can retry remove after invoices are cleared."
    return f"{kind} failed ({err}). Review the step and re-queue the action."


def can_retry_job(job) -> bool:
    if job.status != ProvisionJob.Status.FAILED:
        return False
    return job.kind in {
        ProvisionJob.Kind.CREATE,
        ProvisionJob.Kind.MIGRATE,
        ProvisionJob.Kind.BACKUP,
        ProvisionJob.Kind.SEED_EMAIL,
        ProvisionJob.Kind.RESTORE,
    }


def retry_failed_job(job):
    """Re-queue a failed job of the same kind. CREATE uses enqueue_retry semantics."""
    from control.provisioning import enqueue_restore, enqueue_retry

    tenant = job.tenant
    if job.kind == ProvisionJob.Kind.CREATE:
        return enqueue_retry(tenant)
    if job.kind == ProvisionJob.Kind.MIGRATE:
        return enqueue_migrate(tenant)
    if job.kind == ProvisionJob.Kind.BACKUP:
        return enqueue_backup(tenant)
    if job.kind == ProvisionJob.Kind.SEED_EMAIL:
        return enqueue_seed_email(tenant)
    if job.kind == ProvisionJob.Kind.RESTORE:
        dump_name = (job.payload or {}).get("dump_name") or ""
        if not dump_name:
            raise ProvisionError("Restore job has no dump name to retry.")
        return enqueue_restore(tenant, dump_name)
    raise ProvisionError("This job kind cannot be retried.")


def bulk_eligible_tenants():
    return Tenant.objects.filter(status__in=BULK_READY_STATUSES).order_by("slug")


def enqueue_bulk(kind: str) -> dict:
    """Queue the same job for every eligible tenant. Returns counts + errors."""
    enqueued = 0
    skipped = 0
    errors = []
    for tenant in bulk_eligible_tenants():
        try:
            if kind == "migrate":
                enqueue_migrate(tenant)
            elif kind == "backup":
                enqueue_backup(tenant)
            elif kind == "seed_email":
                if not PlatformEmailConfig.load().is_ready():
                    raise ProvisionError("Platform email is not configured.")
                enqueue_seed_email(tenant)
            else:
                raise ProvisionError("Unsupported bulk action.")
            enqueued += 1
        except ProvisionError as exc:
            skipped += 1
            errors.append(f"{tenant.slug}: {exc}")
    return {"enqueued": enqueued, "skipped": skipped, "errors": errors[:20]}


def backup_sla_label(last_backup_at, *, now=None, window_days=7) -> dict:
    """Directory badge: ok / missing / stale."""
    moment = now or timezone.now()
    if last_backup_at is None:
        return {"tone": "danger", "label": "No backup"}
    age = moment - last_backup_at
    if age.days >= window_days:
        return {"tone": "warn", "label": f"Stale ({age.days}d)"}
    if age.days == 0:
        hours = max(1, int(age.total_seconds() // 3600))
        return {"tone": "ok", "label": f"Backup {hours}h ago"}
    return {"tone": "ok", "label": f"Backup {age.days}d ago"}
