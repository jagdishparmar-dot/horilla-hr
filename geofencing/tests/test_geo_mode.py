"""Off / Record only / Enforce: capture vs radius block."""

from unittest.mock import patch

from django.test import TestCase

from attendance.methods.punch_restrictions import (
    _location_state,
    location_enforced_on_mobile,
    location_sites,
)
from base.models import EmployeePunchTreatment, PunchTreatment
from geofencing.models import GeoFencing, GeoLocation, GeoMode
from horilla.testkit import make_company, make_employee


@patch("geofencing.models.Nominatim")
class GeoModePunchTests(TestCase):
    def setUp(self):
        self.company = make_company("Mode Co")
        self.employee = make_employee(
            company=self.company, email="mode@example.com"
        )
        EmployeePunchTreatment.objects.update_or_create(
            employee_id=self.employee,
            defaults={"mode": PunchTreatment.LOCATION_ONLY},
        )

    def _fence(self, mode):
        GeoFencing.objects.bulk_create(
            [
                GeoFencing(
                    company_id_id=self.company.pk,
                    latitude=12.97,
                    longitude=77.59,
                    radius_in_meters=100,
                    mode=mode,
                    start=mode != GeoMode.OFF,
                )
            ]
        )
        return GeoFencing.objects.get(company_id=self.company)

    def test_record_mode_lists_site_but_does_not_enforce(self, _nominatim):
        self._fence(GeoMode.RECORD)
        sites = location_sites(self.employee, self.company)
        self.assertEqual(len(sites), 1)
        self.assertEqual(sites[0][-1], GeoMode.RECORD)
        self.assertIsNone(
            _location_state(self.employee, self.company, 0.0, 0.0)
        )
        self.assertFalse(
            location_enforced_on_mobile(self.employee, self.company)
        )

    def test_enforce_mode_blocks_outside_radius(self, _nominatim):
        self._fence(GeoMode.ENFORCE)
        passed, reason = _location_state(
            self.employee, self.company, 0.0, 0.0
        )
        self.assertFalse(passed)
        self.assertEqual(reason, "outside")
        self.assertTrue(
            location_enforced_on_mobile(self.employee, self.company)
        )

    def test_named_location_off_is_ignored(self, _nominatim):
        GeoLocation.objects.create(
            company_id=self.company,
            name="Depot",
            latitude=12.97,
            longitude=77.59,
            radius_in_meters=50,
            mode=GeoMode.OFF,
        )
        self.assertEqual(location_sites(self.employee, self.company), [])

    def test_save_syncs_start_from_mode(self, _nominatim):
        _nominatim.return_value.reverse.return_value = object()
        fence = self._fence(GeoMode.RECORD)
        self.assertTrue(fence.start)
        fence.mode = GeoMode.OFF
        fence.save()
        fence.refresh_from_db()
        self.assertFalse(fence.start)
