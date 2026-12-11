"""
Move every ``WorkSite`` onto upstream's ``GeoLocation`` and keep the same people fenced the same way.

Old rules (``enforceable_fence``), and what replaces them:

* A site that is active **and** has its fence on, with employees assigned: the employees must punch inside it
  and the company's default fence no longer applies to them. -> an active ``GeoLocation`` naming those
  employees, and the employees are excluded from the company default fence's scope.
* A site that is active with its fence **off**: its employees are not location-fenced at all (the company fence
  is not a fallback). The IP list still applied to them. -> an inactive ``GeoLocation`` (kept for reference) and
  a "Check The Network Only" punch treatment for each employee.
* An inactive site: ignored, so its employees fall back to the company fence. -> an inactive ``GeoLocation``,
  and nothing else.
* A site nobody is assigned to restricted nobody. A ``GeoLocation`` with no assignment reaches the whole
  company, so these are created inactive.

Every punch recorded against a site is re-linked to the matching location, in the live and the history tables.

Limit: the exclusion above needs a default fence that belongs to the company. A global default fence (no
company) cannot exclude one company's employees, so they may also punch inside it. The migration says so in its
output when that happens.
"""

from django.db import migrations

NETWORK_ONLY = "network"


def worksites_to_locations(apps, schema_editor):
    db = schema_editor.connection.alias
    WorkSite = apps.get_model("geofencing", "WorkSite")
    GeoLocation = apps.get_model("geofencing", "GeoLocation")
    GeoFencing = apps.get_model("geofencing", "GeoFencing")
    GeoFencingScope = apps.get_model("geofencing", "GeoFencingScope")
    WorkInfo = apps.get_model("employee", "EmployeeWorkInformation")
    EmployeePunchTreatment = apps.get_model("base", "EmployeePunchTreatment")
    AttendanceActivity = apps.get_model("attendance", "AttendanceActivity")
    HistoricalActivity = apps.get_model("attendance", "HistoricalAttendanceActivity")

    for site in WorkSite.objects.using(db).order_by("pk"):
        employee_ids = list(
            WorkInfo.objects.using(db)
            .filter(work_site_id=site.pk)
            .values_list("employee_id_id", flat=True)
        )
        fenced = bool(site.is_active and site.start and employee_ids)
        location = GeoLocation.objects.using(db).create(
            company_id_id=site.company_id_id,
            name=site.name,
            latitude=site.latitude,
            longitude=site.longitude,
            radius_in_meters=site.radius_in_meters,
            is_active=fenced,
        )
        if employee_ids:
            # named even when the location is inactive, so switching it on later does not widen it
            location.employees.add(*employee_ids)

        if fenced:
            default = GeoFencing.objects.using(db).filter(
                company_id_id=site.company_id_id
            ).first()
            if default is not None:
                scope, _created = GeoFencingScope.objects.using(db).get_or_create(
                    fence=default, defaults={"company_id_id": site.company_id_id}
                )
                scope.excluded_employees.add(*employee_ids)
            elif GeoFencing.objects.using(db).filter(company_id__isnull=True).exists():
                print(
                    f"\n  geofencing: the global default fence cannot exclude the employees of site "
                    f"'{site.name}'; they may punch inside it as well as inside their site."
                )
        elif site.is_active and not site.start:
            for employee_id in employee_ids:
                EmployeePunchTreatment.objects.using(db).get_or_create(
                    employee_id_id=employee_id, defaults={"mode": NETWORK_ONLY}
                )

        AttendanceActivity.objects.using(db).filter(work_site_id=site.pk).update(
            work_location_id=location.pk
        )
        HistoricalActivity.objects.using(db).filter(work_site_id=site.pk).update(
            work_location_id=location.pk
        )


class Migration(migrations.Migration):

    dependencies = [
        ("geofencing", "0002_worksite"),
        ("geofencing", "0002_geofencingscope_geolocation"),
        ("attendance", "0016_attendanceactivity_work_location"),
        ("employee", "0011_historicalemployeeworkinformation_work_site"),
        ("base", "0024_horillatelemetrysettings_allowednetwork_and_more"),
    ]

    operations = [
        # The data is not restored on the way back: the old sites stay where they were.
        migrations.RunPython(worksites_to_locations, migrations.RunPython.noop),
    ]
