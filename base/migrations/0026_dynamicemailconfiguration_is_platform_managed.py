from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ("base", "0025_forcepasswordchangesetting"),
    ]

    operations = [
        migrations.AddField(
            model_name="dynamicemailconfiguration",
            name="is_platform_managed",
            field=models.BooleanField(
                default=False,
                help_text="Pushed from the control panel. Tenant admins can view but not edit.",
                verbose_name="Platform managed",
            ),
        ),
    ]
