from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ("attendance", "0017_replace_work_site_with_location"),
    ]

    operations = [
        migrations.AddField(
            model_name="attendanceactivity",
            name="clock_in_address",
            field=models.TextField(
                blank=True, null=True, verbose_name="Check-in address"
            ),
        ),
        migrations.AddField(
            model_name="attendanceactivity",
            name="clock_out_address",
            field=models.TextField(
                blank=True, null=True, verbose_name="Check-out address"
            ),
        ),
        migrations.AddField(
            model_name="historicalattendanceactivity",
            name="clock_in_address",
            field=models.TextField(
                blank=True, null=True, verbose_name="Check-in address"
            ),
        ),
        migrations.AddField(
            model_name="historicalattendanceactivity",
            name="clock_out_address",
            field=models.TextField(
                blank=True, null=True, verbose_name="Check-out address"
            ),
        ),
    ]
