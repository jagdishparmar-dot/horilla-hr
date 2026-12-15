from django.db import migrations, models


def forwards_modes(apps, schema_editor):
    GeoFencing = apps.get_model("geofencing", "GeoFencing")
    GeoLocation = apps.get_model("geofencing", "GeoLocation")
    # Existing active fences become Record only (capture without radius block).
    GeoFencing.objects.filter(start=True).update(mode="record")
    GeoFencing.objects.filter(start=False).update(mode="off")
    # Named locations were always on; migrate to Record only.
    GeoLocation.objects.all().update(mode="record")


def backwards_modes(apps, schema_editor):
    GeoFencing = apps.get_model("geofencing", "GeoFencing")
    GeoFencing.objects.filter(mode__in=("record", "enforce")).update(start=True)
    GeoFencing.objects.filter(mode="off").update(start=False)


class Migration(migrations.Migration):

    dependencies = [
        ("geofencing", "0004_delete_worksite"),
    ]

    operations = [
        migrations.AddField(
            model_name="geofencing",
            name="mode",
            field=models.CharField(
                choices=[
                    ("off", "Off"),
                    ("record", "Record only"),
                    ("enforce", "Enforce"),
                ],
                default="off",
                max_length=16,
                verbose_name="Mode",
            ),
        ),
        migrations.AddField(
            model_name="geolocation",
            name="mode",
            field=models.CharField(
                choices=[
                    ("off", "Off"),
                    ("record", "Record only"),
                    ("enforce", "Enforce"),
                ],
                default="record",
                max_length=16,
                verbose_name="Mode",
            ),
        ),
        migrations.RunPython(forwards_modes, backwards_modes),
    ]
