"""
Drop the link to ``WorkSite`` and give ``work_location`` the old name, ``work_site``.

Runs after ``geofencing.0003_worksite_to_geolocation`` has copied every punch's site onto its location.
"""

from django.db import migrations


class Migration(migrations.Migration):

    dependencies = [
        ("attendance", "0016_attendanceactivity_work_location"),
        ("geofencing", "0003_worksite_to_geolocation"),
    ]

    operations = [
        migrations.RemoveField(model_name="attendanceactivity", name="work_site"),
        migrations.RemoveField(
            model_name="historicalattendanceactivity", name="work_site"
        ),
        migrations.RenameField(
            model_name="attendanceactivity",
            old_name="work_location",
            new_name="work_site",
        ),
        migrations.RenameField(
            model_name="historicalattendanceactivity",
            old_name="work_location",
            new_name="work_site",
        ),
    ]
