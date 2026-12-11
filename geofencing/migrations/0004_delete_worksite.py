"""
Delete ``WorkSite``, once nothing points at it any more.
"""

from django.db import migrations


class Migration(migrations.Migration):

    dependencies = [
        ("geofencing", "0003_worksite_to_geolocation"),
        ("attendance", "0017_replace_work_site_with_location"),
        ("employee", "0013_remove_employee_work_site"),
    ]

    operations = [
        migrations.DeleteModel(name="WorkSite"),
    ]
