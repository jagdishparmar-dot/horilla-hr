"""Control-plane schedules. Provisioning itself stays in run_provisioner.

The usage snapshot is one control-plane job. It walks active and trialing
tenants itself and keeps going when one of them fails.
"""

from horilla.scheduling import register_job


def snapshot_tenant_usage():
    from control.usage import snapshot_usage

    snapshot_usage()


register_job(
    snapshot_tenant_usage,
    "cron",
    job_id="control.snapshot_usage",
    per_tenant=False,
    hour=1,
    minute=15,
)


def operator_alert_sweep():
    from control.notify import run_scheduled_operator_alerts

    run_scheduled_operator_alerts()


register_job(
    operator_alert_sweep,
    "interval",
    job_id="control.operator_alerts",
    per_tenant=False,
    hours=6,
)
