from io import StringIO

from django.core.management import call_command
from django.test import TestCase

from additional_info.management.commands.seed_indian_id_fields import INDIAN_ID_FIELDS
from additional_info.models import TEXT, AdditionalInfoField


def _run():
    out = StringIO()
    call_command("seed_indian_id_fields", stdout=out)
    return out.getvalue()


class SeedIndianIdFieldsTests(TestCase):
    def test_creates_every_field_as_optional_text_in_order(self):
        _run()
        fields = list(AdditionalInfoField.objects.order_by("sequence"))
        self.assertEqual([f.label for f in fields], [l for l, _ in INDIAN_ID_FIELDS])
        self.assertTrue(all(f.field_type == TEXT for f in fields))
        self.assertFalse(any(f.is_required for f in fields))
        self.assertEqual(len({f.key for f in fields}), len(fields))
        self.assertEqual([f.sequence for f in fields], sorted(f.sequence for f in fields))

    def test_running_again_creates_nothing(self):
        _run()
        self.assertIn("Nothing to create", _run())
        self.assertEqual(AdditionalInfoField.objects.count(), len(INDIAN_ID_FIELDS))

    def test_existing_fields_are_kept_and_new_ones_go_after_them(self):
        AdditionalInfoField.objects.create(label="PAN", field_type=TEXT, sequence=7)
        AdditionalInfoField.objects.create(label="T-Shirt Size", field_type=TEXT, sequence=9)
        _run()
        self.assertEqual(AdditionalInfoField.objects.filter(label="PAN").count(), 1)
        added = AdditionalInfoField.objects.exclude(label__in=["PAN", "T-Shirt Size"])
        self.assertEqual(added.count(), len(INDIAN_ID_FIELDS) - 1)
        self.assertTrue(all(f.sequence > 9 for f in added))
