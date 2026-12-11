"""
Create the Additional Info fields an Indian employer usually keeps on every employee: Aadhaar, PAN, Voter ID,
UAN, PF, ESIC, driving licence and passport numbers.

They are plain Text fields: Additional Info cannot check a format, reject a duplicate or mask a value, so the
help text says what is expected. Safe to run again: a field whose label already exists is left alone, so a
label an admin renamed or a field an admin removed is not brought back under a second name.
"""

from django.core.management.base import BaseCommand
from django.db.models import Max

from additional_info.models import TEXT, AdditionalInfoField
from horilla.tenant_command import TenantSlugMixin

INDIAN_ID_FIELDS = [
    ("Aadhaar Number", "12 digits"),
    ("PAN", "10 characters, like ABCDE1234F"),
    ("Voter ID (EPIC)", "3 letters followed by 7 digits"),
    ("UAN", "Universal Account Number, 12 digits"),
    ("PF Number", "Provident fund account number"),
    ("ESIC Number", "10 or 17 digits"),
    ("Driving Licence Number", ""),
    ("Passport Number", ""),
]


def seed_indian_id_fields():
    """Create the missing fields after the existing ones; returns the labels it created."""
    existing = set(AdditionalInfoField.objects.values_list("label", flat=True))
    sequence = (
        AdditionalInfoField.objects.aggregate(last=Max("sequence"))["last"] or 0
    )
    created = []
    for label, help_text in INDIAN_ID_FIELDS:
        if label in existing:
            continue
        sequence += 1
        AdditionalInfoField.objects.create(
            label=label,
            field_type=TEXT,
            help_text=help_text,
            is_required=False,
            sequence=sequence,
        )
        created.append(label)
    return created


class Command(TenantSlugMixin, BaseCommand):
    help = "Create the Indian ID fields (Aadhaar, PAN, Voter ID, UAN, PF, ESIC, licence, passport)."

    def handle(self, *args, **options):
        created = seed_indian_id_fields()
        if created:
            self.stdout.write(f"Created {len(created)} field(s): {', '.join(created)}")
        else:
            self.stdout.write("Nothing to create, every field already exists.")
