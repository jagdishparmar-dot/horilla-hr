from unittest import mock

from django.test import TestCase, override_settings

from additional_info.management.commands.seed_indian_id_fields import (
    INDIAN_ID_FIELDS,
    seed_indian_id_fields,
)
from additional_info.models import AdditionalInfoField
from control.context import get_tenant_alias
from control.models import Tenant
from control.provisioning import (
    CREATE_STEPS,
    migrate_tenant,
    seed_reference_data,
    seed_tenant,
)


class ProvisioningSeedsIndianIdFieldsTests(TestCase):
    """The HR app requires the Indian ID fields on every workspace, so provisioning creates them."""

    def _tenant(self):
        return Tenant.objects.create(
            name="Acme", slug="acme", status=Tenant.Status.PROVISIONING
        )

    def test_seed_runs_after_migrate_and_before_activation(self):
        self.assertLess(CREATE_STEPS.index("migrate"), CREATE_STEPS.index("seed"))
        self.assertLess(CREATE_STEPS.index("seed"), CREATE_STEPS.index("activate"))

    @override_settings(HORILLA_MULTITENANT=True)
    def test_the_fields_are_created_inside_the_tenants_own_database(self):
        tenant = self._tenant()
        seen = []

        def fake_seed():
            seen.append(get_tenant_alias())
            return []

        with mock.patch(
            "control.provisioning.ensure_tenant_connection",
            return_value="tenant_acme",
        ) as connect, mock.patch(
            "additional_info.management.commands.seed_indian_id_fields."
            "seed_indian_id_fields",
            side_effect=fake_seed,
        ):
            self.assertIsNone(seed_tenant(tenant, {}))
        connect.assert_called_once_with(tenant)
        self.assertEqual(seen, ["tenant_acme"])  # seeded under that tenant's alias
        self.assertIsNone(get_tenant_alias())  # and the alias is released again

    @override_settings(HORILLA_MULTITENANT=True)
    def test_a_migrate_job_also_seeds_so_existing_tenants_are_covered(self):
        tenant = self._tenant()
        order = []
        with mock.patch(
            "control.provisioning.ensure_tenant_connection",
            return_value="tenant_acme",
        ), mock.patch(
            "django.core.management.call_command",
            side_effect=lambda *a, **k: order.append(("migrate", get_tenant_alias())),
        ), mock.patch(
            "control.provisioning.seed_reference_data",
            side_effect=lambda: order.append(("seed", get_tenant_alias())),
        ):
            migrate_tenant(tenant)
        self.assertEqual(
            order, [("migrate", "tenant_acme"), ("seed", "tenant_acme")]
        )
        self.assertIsNone(get_tenant_alias())

    def test_the_reference_data_is_the_indian_id_fields(self):
        seed_reference_data()
        self.assertEqual(
            AdditionalInfoField.objects.count(), len(INDIAN_ID_FIELDS)
        )

    def test_seeding_is_idempotent_so_a_retried_job_adds_nothing(self):
        # What the provisioning step runs, against the test database.
        seed_indian_id_fields()
        self.assertEqual(seed_indian_id_fields(), [])
        labels = list(
            AdditionalInfoField.objects.order_by("sequence").values_list(
                "label", flat=True
            )
        )
        self.assertEqual(labels, [label for label, _ in INDIAN_ID_FIELDS])

    @override_settings(HORILLA_MULTITENANT=False)
    def test_without_multitenant_mode_it_touches_no_database(self):
        with mock.patch(
            "control.provisioning.ensure_tenant_connection"
        ) as connect:
            self.assertIsNone(seed_tenant(self._tenant(), {}))
        connect.assert_not_called()
        self.assertFalse(AdditionalInfoField.objects.exists())
