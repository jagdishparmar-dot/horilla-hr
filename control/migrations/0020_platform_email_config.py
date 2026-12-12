from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ("control", "0019_tenant_usage_day"),
    ]

    operations = [
        migrations.CreateModel(
            name="PlatformEmailConfig",
            fields=[
                (
                    "id",
                    models.BigAutoField(
                        auto_created=True,
                        primary_key=True,
                        serialize=False,
                        verbose_name="ID",
                    ),
                ),
                ("host", models.CharField(blank=True, max_length=256)),
                ("port", models.PositiveIntegerField(blank=True, null=True)),
                ("from_email", models.EmailField(blank=True, max_length=254)),
                ("username", models.CharField(blank=True, max_length=256)),
                ("display_name", models.CharField(blank=True, max_length=256)),
                ("password_encrypted", models.TextField(blank=True)),
                ("use_tls", models.BooleanField(default=True)),
                ("use_ssl", models.BooleanField(default=False)),
                ("timeout", models.PositiveSmallIntegerField(blank=True, null=True)),
                (
                    "enabled",
                    models.BooleanField(
                        default=False,
                        help_text="When on, Seed email may push this template into tenants.",
                    ),
                ),
                ("updated_at", models.DateTimeField(auto_now=True)),
            ],
            options={
                "verbose_name": "platform email config",
            },
        ),
        migrations.AlterField(
            model_name="provisionjob",
            name="kind",
            field=models.CharField(
                choices=[
                    ("create", "Create"),
                    ("migrate", "Migrate"),
                    ("backup", "Backup"),
                    ("restore", "Restore"),
                    ("suspend", "Suspend"),
                    ("resume", "Resume"),
                    ("delete", "Delete"),
                    ("purge", "Remove"),
                    ("seed_email", "Seed email"),
                ],
                max_length=20,
            ),
        ),
        migrations.AlterField(
            model_name="operatoraudit",
            name="action",
            field=models.CharField(
                choices=[
                    ("create", "Create"),
                    ("suspend", "Suspend"),
                    ("resume", "Resume"),
                    ("backup", "Backup"),
                    ("restore", "Restore"),
                    ("migrate", "Migrate"),
                    ("seed_email", "Seed email"),
                    ("delete", "Delete"),
                    ("operator_create", "Operator create"),
                    ("operator_deactivate", "Operator deactivate"),
                    ("operator_reactivate", "Operator reactivate"),
                    ("operator_login", "Operator login"),
                    ("operator_login_failed", "Operator login failed"),
                    ("operator_password_change", "Operator password change"),
                    ("quota_update", "Quota update"),
                    ("module_update", "Module update"),
                    ("trial_convert", "Trial convert"),
                    ("invoice_issue", "Invoice issue"),
                    ("invoice_void", "Invoice void"),
                    ("invoice_paid", "Invoice paid"),
                    ("invoice_past_due", "Invoice past due"),
                    ("catalog_update", "Catalog update"),
                    ("platform_email_update", "Platform email update"),
                    ("setup_password_reset", "Setup password reset"),
                    ("request_update", "Request update"),
                ],
                max_length=32,
            ),
        ),
    ]
