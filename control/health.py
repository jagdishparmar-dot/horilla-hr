"""Three checks for one tenant. Details never include a password or a connection string."""

from dataclasses import dataclass
from datetime import timedelta
from pathlib import Path

from django.db import connections
from django.utils import timezone

from control import backup_store
from control.backup import backup_dir
from control.models import ProvisionJob, Tenant

BACKUP_STALE_AFTER = timedelta(days=7)
STORAGE_DEGRADED_PERCENT = 85


@dataclass(frozen=True)
class HealthLine:
    name: str
    status: str
    detail: str


def tenant_health(tenant, now=None) -> list[HealthLine]:
    moment = now or timezone.now()
    return [
        _connection_line(tenant),
        _backup_line(tenant, moment),
        _migrate_line(tenant),
        _storage_line(tenant),
        _jobs_line(tenant, moment),
        _mail_line(tenant),
        _provisioner_line(),
    ]


def _line(name, status, detail) -> HealthLine:
    return HealthLine(name=name, status=status, detail=detail)


def _connection_line(tenant) -> HealthLine:
    try:
        _probe_connection(tenant)
    except Exception:
        return _line("connection", "failed", "Could not open the tenant database.")
    return _line("connection", "healthy", "Tenant role opened the database.")


def _probe_connection(tenant) -> None:
    from control.db import ensure_tenant_connection

    alias = ensure_tenant_connection(tenant)
    try:
        with connections[alias].cursor() as cursor:
            cursor.execute("SELECT 1")
            cursor.fetchone()
    finally:
        if alias in connections:
            connections[alias].close()


def _backup_line(tenant, now) -> HealthLine:
    newest = (
        tenant.jobs.filter(
            kind=ProvisionJob.Kind.BACKUP,
            status=ProvisionJob.Status.SUCCEEDED,
        )
        .order_by("-finished_at", "-pk")
        .first()
    )
    if newest is None:
        return _line("backup", "failed", "No successful backup.")
    if not _dump_file_present(tenant, newest):
        return _line("backup", "failed", "Dump file is missing.")
    finished = newest.finished_at
    if finished is None or finished < now - BACKUP_STALE_AFTER:
        return _line("backup", "degraded", "Newest backup is older than 7 days.")
    return _line("backup", "healthy", "Newest backup is present.")


def _dump_file_present(tenant, job) -> bool:
    payload = job.payload or {}
    key = str(payload.get("dump_key") or "")
    if key:
        return _stored_dump_present(tenant, key)
    raw = str(payload.get("dump_path") or "")
    if not raw:
        return False
    root = backup_dir(tenant.slug).resolve()
    try:
        path = Path(raw).resolve()
    except OSError:
        return False
    return path.parent == root and path.is_file()


def _stored_dump_present(tenant, key: str) -> bool:
    """True when the object exists under this tenant's own prefix."""
    if not backup_store.configured():
        return False
    name = key.rsplit("/", 1)[-1]
    try:
        if backup_store.object_key(tenant.slug, name) != key:
            return False
        return backup_store.head(tenant.slug, name) is not None
    except backup_store.BackupStoreError:
        return False


def _migrate_line(tenant) -> HealthLine:
    """Control-database jobs only. Do not open the tenant database."""
    migrates = tenant.jobs.filter(kind=ProvisionJob.Kind.MIGRATE)
    newest = migrates.order_by("-pk").first()
    if newest is not None and newest.status == ProvisionJob.Status.SUCCEEDED:
        return _line("migrate", "healthy", "Newest migrate succeeded.")
    if migrates.filter(status=ProvisionJob.Status.FAILED).exists():
        return _line("migrate", "failed", "Migrate has not succeeded.")
    if tenant.status == Tenant.Status.ACTIVE:
        return _line("migrate", "healthy", "Active and no failed migrate.")
    if tenant.status in (Tenant.Status.TRIALING, Tenant.Status.PAST_DUE):
        return _line("migrate", "healthy", "No failed migrate.")
    created = tenant.jobs.filter(
        kind=ProvisionJob.Kind.CREATE,
        status=ProvisionJob.Status.SUCCEEDED,
    ).exists()
    if created:
        return _line("migrate", "healthy", "Create succeeded.")
    return _line("migrate", "failed", "Migrate has not succeeded.")


def _storage_line(tenant) -> HealthLine:
    limit = tenant.storage_limit_gb or 0
    used = tenant.used_storage_gb or 0
    if limit and used * 100 >= limit * STORAGE_DEGRADED_PERCENT:
        return _line("storage", "degraded", "Snapshot is at least 85% of the storage limit.")
    return _line("storage", "healthy", "Snapshot is under 85% of the storage limit.")


def _jobs_line(tenant, now) -> HealthLine:
    open_jobs = tenant.jobs.filter(
        status__in=(ProvisionJob.Status.QUEUED, ProvisionJob.Status.RUNNING)
    ).count()
    failed_recent = tenant.jobs.filter(
        status=ProvisionJob.Status.FAILED,
        finished_at__gte=now - timedelta(days=7),
    ).count()
    if failed_recent:
        return _line(
            "jobs",
            "failed",
            f"{failed_recent} failed in the last 7 days"
            + (f"; {open_jobs} still open." if open_jobs else "."),
        )
    if open_jobs:
        return _line("jobs", "degraded", f"{open_jobs} job(s) queued or running.")
    return _line("jobs", "healthy", "No open or recent failed jobs.")


def _mail_line(tenant) -> HealthLine:
    """Whether platform-managed mail is present in the tenant database."""
    if tenant.status in (
        Tenant.Status.DELETED,
        Tenant.Status.DELETING,
        Tenant.Status.PROVISIONING,
        Tenant.Status.FAILED,
    ):
        return _line("mail", "degraded", "Tenant is not ready to check mail config.")
    try:
        managed = _platform_mail_managed(tenant)
    except Exception:
        return _line("mail", "failed", "Could not read mail configuration.")
    if managed:
        return _line("mail", "healthy", "Platform-managed mail server is present.")
    return _line("mail", "degraded", "Platform mail has not been seeded.")


def _platform_mail_managed(tenant) -> bool:
    from control.context import activate_tenant_alias, clear_tenant_alias
    from control.db import ensure_tenant_connection
    from base.models import DynamicEmailConfiguration

    alias = ensure_tenant_connection(tenant)
    token = activate_tenant_alias(alias)
    try:
        return DynamicEmailConfiguration.objects.filter(is_platform_managed=True).exists()
    finally:
        clear_tenant_alias(token)
        if alias in connections:
            connections[alias].close()


def _provisioner_line() -> HealthLine:
    from control.heartbeat import heartbeat_status

    status, _beat = heartbeat_status()
    if status == "ok":
        return _line("provisioner", "healthy", "Provisioner heartbeat is fresh.")
    if status == "stale":
        return _line("provisioner", "degraded", "Provisioner heartbeat is stale.")
    return _line("provisioner", "failed", "Provisioner heartbeat is missing.")
