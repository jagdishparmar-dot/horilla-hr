from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):

    dependencies = [
        ("control", "0020_platform_email_config"),
    ]

    operations = [
        migrations.AddField(
            model_name="operator",
            name="is_support",
            field=models.BooleanField(default=False),
        ),
        migrations.AddField(
            model_name="tenant",
            name="internal_notes",
            field=models.TextField(blank=True),
        ),
        migrations.AddField(
            model_name="tenant",
            name="sales_owner",
            field=models.CharField(blank=True, max_length=200),
        ),
        migrations.AddField(
            model_name="tenant",
            name="tags",
            field=models.CharField(blank=True, max_length=255),
        ),
        migrations.CreateModel(
            name="OperatorNotice",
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
                ("event", models.CharField(max_length=64)),
                ("day", models.DateField()),
                ("created_at", models.DateTimeField(auto_now_add=True)),
                (
                    "tenant",
                    models.ForeignKey(
                        blank=True,
                        null=True,
                        on_delete=django.db.models.deletion.CASCADE,
                        related_name="notices",
                        to="control.tenant",
                    ),
                ),
            ],
            options={
                "verbose_name": "operator notice",
            },
        ),
        migrations.AddConstraint(
            model_name="operatornotice",
            constraint=models.UniqueConstraint(
                fields=("event", "tenant", "day"),
                name="control_operator_notice_day",
                nulls_distinct=False,
            ),
        ),
    ]
