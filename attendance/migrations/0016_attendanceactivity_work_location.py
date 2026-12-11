"""
Merge the two ``attendance`` branches (upstream's 0014 and ours) and add the new punch location link.

``work_location`` points at ``geofencing.GeoLocation``. The data migration in
``geofencing.0003_worksite_to_geolocation`` fills it from the old ``work_site`` link, and
``0017_replace_work_site_with_location`` then swaps it in under the old name.
"""

import django.db.models.deletion
from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ("attendance", "0014_alter_attendancegeneralsetting_company_id"),
        ("attendance", "0015_historicalattendanceactivity_punch_location"),
        ("geofencing", "0002_geofencingscope_geolocation"),
    ]

    operations = [
        migrations.AddField(
            model_name="attendanceactivity",
            name="work_location",
            field=models.ForeignKey(
                blank=True,
                null=True,
                on_delete=django.db.models.deletion.SET_NULL,
                related_name="attendance_activities",
                to="geofencing.geolocation",
                verbose_name="Work Site",
            ),
        ),
        migrations.AddField(
            model_name="historicalattendanceactivity",
            name="work_location",
            field=models.ForeignKey(
                blank=True,
                db_constraint=False,
                null=True,
                on_delete=django.db.models.deletion.DO_NOTHING,
                related_name="+",
                to="geofencing.geolocation",
                verbose_name="Work Site",
            ),
        ),
    ]
