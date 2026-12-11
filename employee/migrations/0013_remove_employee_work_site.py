"""
Merge the two ``employee`` branches (upstream's 0012 and ours) and remove the per-employee work site.

Where an employee punches from is now decided by upstream's locations and punch treatments;
``geofencing.0003_worksite_to_geolocation`` has already carried the assignments over.
"""

from django.db import migrations


class Migration(migrations.Migration):

    dependencies = [
        ("employee", "0011_historicalemployeeworkinformation_work_site"),
        ("employee", "0012_employee_email_optional"),
        ("geofencing", "0003_worksite_to_geolocation"),
    ]

    operations = [
        migrations.RemoveField(model_name="employeeworkinformation", name="work_site"),
        migrations.RemoveField(
            model_name="historicalemployeeworkinformation", name="work_site"
        ),
    ]
