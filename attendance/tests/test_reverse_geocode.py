from datetime import date, time
from unittest.mock import MagicMock, patch

from django.test import SimpleTestCase, TestCase

from attendance.methods.reverse_geocode import (
    _ola_address_from_payload,
    reverse_geocode_address,
)
from attendance.models import AttendanceActivity
from base.models import EmployeeShiftDay
from horilla.testkit import make_company, make_employee


class ReverseGeocodeAddressTests(SimpleTestCase):
    def test_missing_coords_return_none(self):
        self.assertIsNone(reverse_geocode_address(None, 77.0))
        self.assertIsNone(reverse_geocode_address(12.0, None))

    def test_invalid_coords_return_none(self):
        self.assertIsNone(reverse_geocode_address("x", "y"))

    def test_ola_payload_prefers_formatted_address(self):
        self.assertEqual(
            _ola_address_from_payload(
                {
                    "results": [
                        {
                            "name": "Short",
                            "formatted_address": "  12 MG Road, Bengaluru  ",
                        }
                    ]
                }
            ),
            "12 MG Road, Bengaluru",
        )

    @patch.dict("os.environ", {"OLA_MAPS_API_KEY": ""}, clear=False)
    @patch("attendance.methods.reverse_geocode.Nominatim")
    def test_nominatim_when_ola_key_missing(self, nominatim_cls):
        location = MagicMock()
        location.address = "  MG Road, Bengaluru, India  "
        nominatim_cls.return_value.reverse.return_value = location

        self.assertEqual(
            reverse_geocode_address(12.97, 77.59),
            "MG Road, Bengaluru, India",
        )
        nominatim_cls.return_value.reverse.assert_called_once()

    @patch.dict("os.environ", {"OLA_MAPS_API_KEY": "test-key"}, clear=False)
    @patch("attendance.methods.reverse_geocode._nominatim_reverse_geocode")
    @patch("attendance.methods.reverse_geocode._ola_reverse_geocode")
    def test_ola_used_when_key_set(self, ola, nominatim):
        ola.return_value = "Koramangala, Bengaluru"
        self.assertEqual(reverse_geocode_address(12.93, 77.61), "Koramangala, Bengaluru")
        ola.assert_called_once()
        nominatim.assert_not_called()

    @patch.dict("os.environ", {"OLA_MAPS_API_KEY": "test-key"}, clear=False)
    @patch("attendance.methods.reverse_geocode._nominatim_reverse_geocode")
    @patch("attendance.methods.reverse_geocode._ola_reverse_geocode")
    def test_falls_back_to_nominatim_when_ola_fails(self, ola, nominatim):
        ola.return_value = None
        nominatim.return_value = "MG Road, Bengaluru, India"
        self.assertEqual(
            reverse_geocode_address(12.97, 77.59),
            "MG Road, Bengaluru, India",
        )
        nominatim.assert_called_once()

    @patch.dict("os.environ", {"OLA_MAPS_API_KEY": ""}, clear=False)
    @patch("attendance.methods.reverse_geocode.Nominatim")
    def test_soft_fails_when_nominatim_errors(self, nominatim_cls):
        nominatim_cls.return_value.reverse.side_effect = RuntimeError("network")
        self.assertIsNone(reverse_geocode_address(12.97, 77.59))


class AttendanceActivityAddressDisplayTests(TestCase):
    def setUp(self):
        company = make_company("Geo Co")
        self.employee = make_employee(company=company, email="geo@example.com")
        self.day, _ = EmployeeShiftDay.objects.get_or_create(day="monday")

    def test_prefers_address_over_coordinates(self):
        activity = AttendanceActivity.objects.create(
            employee_id=self.employee,
            attendance_date=date(2026, 12, 14),
            clock_in_date=date(2026, 12, 14),
            shift_day=self.day,
            clock_in=time(9, 0),
            clock_in_latitude=12.9716,
            clock_in_longitude=77.5946,
            clock_in_address="MG Road, Bengaluru, India",
            clock_out_latitude=12.98,
            clock_out_longitude=77.60,
        )
        self.assertEqual(activity.clock_in_coordinates(), "MG Road, Bengaluru, India")
        self.assertEqual(activity.clock_out_coordinates(), "12.980000, 77.600000")

    def test_falls_back_to_coordinates_without_address(self):
        activity = AttendanceActivity.objects.create(
            employee_id=self.employee,
            attendance_date=date(2026, 12, 14),
            clock_in_date=date(2026, 12, 14),
            shift_day=self.day,
            clock_in=time(9, 0),
            clock_in_latitude=12.9716,
            clock_in_longitude=77.5946,
        )
        self.assertEqual(activity.clock_in_coordinates(), "12.971600, 77.594600")
        self.assertEqual(activity.clock_out_coordinates(), "—")
