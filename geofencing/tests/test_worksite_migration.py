"""
``geofencing.0003_worksite_to_geolocation`` keeps the same people fenced the same way.

The database is rewound to just before the migration, old-style work sites are attached to employees and punches
with the historical models, and it is migrated forward again. Employees and punches are made with the current
models first, so the test does not have to rebuild an employee from historical state.
"""

from datetime import date, time
from unittest.mock import MagicMock, patch

from django.db import connection
from django.db.migrations.executor import MigrationExecutor
from django.test import TestCase

from attendance.methods.punch_restrictions import (
    MOBILE,
    WEB,
    evaluate_punch,
    resolve_treatment,
)
from attendance.models import AttendanceActivity
from base.models import PunchTreatment
from geofencing.models import GeoFencing, GeoLocation
from horilla.testkit import make_company, make_employee

BEFORE = [("geofencing", "0002_worksite")]

# a point at the centre of Mumbai's site, and one in Delhi
MUMBAI = (19.0760, 72.8777)
DELHI = (28.6139, 77.2090)


class WorkSiteMigrationTests(TestCase):
    def setUp(self):
        patcher = patch("geofencing.models.Nominatim")
        nominatim = patcher.start()
        nominatim.return_value.reverse.return_value = MagicMock()
        self.addCleanup(patcher.stop)

        self.company = make_company("Acme")
        self.fenced = make_employee(company=self.company, email="fenced@acme.test")
        self.exempt = make_employee(company=self.company, email="exempt@acme.test")
        self.ignored = make_employee(company=self.company, email="ignored@acme.test")
        self.free = make_employee(company=self.company, email="free@acme.test")
        # the company's own default fence, in Delhi
        GeoFencing.objects.create(
            company_id=self.company,
            latitude=DELHI[0],
            longitude=DELHI[1],
            radius_in_meters=500,
            start=True,
        )
        self.activity = AttendanceActivity.objects.create(
            employee_id=self.fenced,
            attendance_date=date(2026, 1, 5),
            clock_in_date=date(2026, 1, 5),
            clock_in=time(9, 0),
        )

    @staticmethod
    def _settle_constraints():
        """Postgres will not ALTER a table that still has deferred foreign-key checks pending in this transaction."""
        with connection.cursor() as cursor:
            cursor.execute("SET CONSTRAINTS ALL IMMEDIATE")

    def _old_state(self):
        """Rewind and return the apps registry as it was before the migration."""
        self._settle_constraints()
        executor = MigrationExecutor(connection)
        # the state of everything still applied, not only of the target's own dependencies
        return executor.migrate(BEFORE).apps

    def _forward(self):
        self._settle_constraints()
        executor = MigrationExecutor(connection)
        executor.loader.build_graph()
        executor.migrate(executor.loader.graph.leaf_nodes())

    def _site(self, apps, name, *, start, active=True, lat=MUMBAI[0], lon=MUMBAI[1]):
        WorkSite = apps.get_model("geofencing", "WorkSite")
        return WorkSite.objects.create(
            company_id_id=self.company.pk,
            name=name,
            latitude=lat,
            longitude=lon,
            radius_in_meters=300,
            start=start,
            is_active=active,
        )

    def _assign(self, apps, site, *employees):
        WorkInfo = apps.get_model("employee", "EmployeeWorkInformation")
        WorkInfo.objects.filter(employee_id_id__in=[e.pk for e in employees]).update(
            work_site_id=site.pk
        )

    def test_enabled_site_fences_its_employees_to_the_site_only(self):
        apps = self._old_state()
        site = self._site(apps, "Mumbai", start=True)
        self._assign(apps, site, self.fenced)
        apps.get_model("attendance", "AttendanceActivity").objects.filter(
            pk=self.activity.pk
        ).update(work_site_id=site.pk)
        self._forward()

        location = GeoLocation.objects.get(name="Mumbai")
        self.assertTrue(location.is_active)
        self.assertEqual([e.pk for e in location.employees.all()], [self.fenced.pk])
        # the punch recorded against the site now points at the location
        self.assertEqual(
            AttendanceActivity.objects.get(pk=self.activity.pk).work_site_id,
            location.pk,
        )
        kwargs = dict(
            fence_company=self.company, ip_company=self.company, channel=MOBILE
        )
        self.assertTrue(
            evaluate_punch(
                self.fenced, latitude=MUMBAI[0], longitude=MUMBAI[1], **kwargs
            ).allowed
        )
        # the company's Delhi fence no longer lets this employee in
        self.assertFalse(
            evaluate_punch(
                self.fenced, latitude=DELHI[0], longitude=DELHI[1], **kwargs
            ).allowed
        )
        # everyone else keeps the company fence only
        self.assertTrue(
            evaluate_punch(
                self.free, latitude=DELHI[0], longitude=DELHI[1], **kwargs
            ).allowed
        )
        self.assertFalse(
            evaluate_punch(
                self.free, latitude=MUMBAI[0], longitude=MUMBAI[1], **kwargs
            ).allowed
        )

    def test_a_site_with_its_fence_off_exempts_its_employees_from_location(self):
        apps = self._old_state()
        site = self._site(apps, "Open Site", start=False)
        self._assign(apps, site, self.exempt)
        self._forward()

        location = GeoLocation.objects.get(name="Open Site")
        self.assertFalse(location.is_active)
        self.assertEqual(
            resolve_treatment(self.exempt, self.company).mode,
            PunchTreatment.NETWORK_ONLY,
        )
        kwargs = dict(
            fence_company=self.company, ip_company=self.company, channel=MOBILE
        )
        # anywhere is fine, even far from the company fence
        self.assertTrue(
            evaluate_punch(
                self.exempt, latitude=MUMBAI[0], longitude=MUMBAI[1], **kwargs
            ).allowed
        )

    def test_an_inactive_site_leaves_its_employees_on_the_company_fence(self):
        apps = self._old_state()
        site = self._site(apps, "Retired", start=True, active=False)
        self._assign(apps, site, self.ignored)
        self._forward()

        self.assertFalse(GeoLocation.objects.get(name="Retired").is_active)
        self.assertEqual(
            resolve_treatment(self.ignored, self.company).mode,
            PunchTreatment.DEFAULT_MODE,
        )
        kwargs = dict(
            fence_company=self.company, ip_company=self.company, channel=MOBILE
        )
        self.assertTrue(
            evaluate_punch(
                self.ignored, latitude=DELHI[0], longitude=DELHI[1], **kwargs
            ).allowed
        )
        self.assertFalse(
            evaluate_punch(
                self.ignored, latitude=MUMBAI[0], longitude=MUMBAI[1], **kwargs
            ).allowed
        )

    def test_a_site_nobody_is_assigned_to_restricts_nobody(self):
        apps = self._old_state()
        self._site(apps, "Empty", start=True)
        self._forward()

        self.assertFalse(GeoLocation.objects.get(name="Empty").is_active)
        kwargs = dict(
            fence_company=self.company, ip_company=self.company, channel=WEB
        )
        self.assertTrue(
            evaluate_punch(
                self.free, latitude=DELHI[0], longitude=DELHI[1], **kwargs
            ).allowed
        )
