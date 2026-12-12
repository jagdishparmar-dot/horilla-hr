from django import forms
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.db.models import Q

from control.catalog import UNASSIGNED, sellable_plans
from control.models import Addon, Operator, Plan, Tenant
from control.pricing import addon_fits, bundled_addon_codes
from control.naming import TenantSlugError, validate_tenant_slug

INPUT_CLASS = "control-input"
CHECKBOX_CLASS = "control-check"


def validate_operator_password(password: str, email: str) -> str:
    """Django's AUTH_PASSWORD_VALIDATORS, including similarity to the email.

    An unsaved Operator supplies the email field the similarity check reads.
    """
    user = Operator(email=email or "")
    try:
        validate_password(password, user=user)
    except ValidationError as exc:
        raise forms.ValidationError(exc.messages) from exc
    return password


class LoginForm(forms.Form):
    email = forms.EmailField(
        label="Email",
        widget=forms.EmailInput(attrs={"class": INPUT_CLASS, "autocomplete": "username"}),
    )
    password = forms.CharField(
        label="Password",
        widget=forms.PasswordInput(
            attrs={"class": INPUT_CLASS, "autocomplete": "current-password"},
        ),
    )


class PlanSelect(forms.Select):
    def create_option(self, name, value, label, selected, index, subindex=None, attrs=None):
        option = super().create_option(
            name, value, label, selected, index, subindex=subindex, attrs=attrs
        )
        plan = getattr(value, "instance", None)
        if plan is not None:
            option["attrs"]["data-seats"] = plan.seat_cap or 25
        return option


class TenantCreateForm(forms.Form):
    name = forms.CharField(
        label="Company name",
        max_length=200,
        widget=forms.TextInput(
            attrs={"class": INPUT_CLASS, "placeholder": "Northwind Labs", "autocomplete": "organization"},
        ),
    )
    industry = forms.CharField(
        label="Industry",
        max_length=120,
        required=False,
        widget=forms.TextInput(attrs={"class": INPUT_CLASS, "placeholder": "Manufacturing"}),
    )
    admin_name = forms.CharField(
        label="Admin name",
        max_length=200,
        required=False,
        help_text="Customer contact. This does not create a Horilla login.",
        widget=forms.TextInput(attrs={"class": INPUT_CLASS, "autocomplete": "name"}),
    )
    admin_email = forms.EmailField(
        label="Admin email",
        required=False,
        widget=forms.EmailInput(attrs={"class": INPUT_CLASS, "autocomplete": "email"}),
    )
    slug = forms.CharField(
        label="Slug",
        max_length=31,
        help_text="Lowercase, 3–31 characters, starting with a letter. This becomes the host and the database name.",
        widget=forms.TextInput(
            attrs={"class": INPUT_CLASS, "placeholder": "northwind", "spellcheck": "false", "autocapitalize": "off"},
        ),
    )
    plan = forms.ModelChoiceField(
        label="Plan",
        queryset=Plan.objects.none(),
        to_field_name="code",
        empty_label=None,
        widget=PlanSelect(attrs={"class": INPUT_CLASS, "data-plan-select": "true"}),
    )
    seats = forms.IntegerField(
        label="Active employees",
        min_value=1,
        help_text="Stored as the seat limit and billed per active employee each month. A capped plan starts at its cap; an uncapped plan starts at 25.",
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "data-seat-input": "true", "min": "1"}),
    )
    addons = forms.ModelMultipleChoiceField(
        label="Add-ons",
        queryset=Addon.objects.none(),
        to_field_name="code",
        required=False,
        help_text="Add-ons a plan includes, or requires, are added automatically.",
        widget=forms.CheckboxSelectMultiple(attrs={"class": CHECKBOX_CLASS}),
    )
    module_employee_records = forms.BooleanField(
        label="Employee records",
        required=False,
        initial=True,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    module_payroll_engine = forms.BooleanField(
        label="Payroll engine",
        required=False,
        initial=True,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    module_performance_reviews = forms.BooleanField(
        label="Performance reviews",
        required=False,
        initial=True,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    start_as_trial = forms.BooleanField(
        label="Start as trial",
        required=False,
        help_text="The workspace stays routable and is marked trialing for 14 days after activation.",
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        sellable = sellable_plans()
        self.fields["plan"].queryset = sellable
        self.fields["addons"].queryset = Addon.objects.filter(is_active=True).order_by(
            "sort_order", "name"
        )
        if not self.is_bound:
            starter = sellable.filter(code="starter").first() or sellable.first()
            if starter is not None:
                self.fields["plan"].initial = starter.code
                self.fields["seats"].initial = starter.seat_cap or 25
            else:
                self.fields["seats"].initial = 25

    def clean_slug(self):
        try:
            return validate_tenant_slug(self.cleaned_data["slug"])
        except TenantSlugError as exc:
            raise forms.ValidationError(str(exc)) from exc

    def clean_plan(self):
        plan = self.cleaned_data.get("plan")
        if plan is None or plan.code == UNASSIGNED or not plan.is_active:
            raise forms.ValidationError("Choose a sellable plan.")
        return plan

    def clean(self):
        cleaned = super().clean()
        plan = cleaned.get("plan")
        seats = cleaned.get("seats")
        if plan is not None and seats is not None and plan.seat_cap is not None and seats > plan.seat_cap:
            self.add_error("seats", f"{plan.name} allows up to {plan.seat_cap} seats.")
        if plan is not None:
            cleaned["addons"] = _with_bundled_addons(
                self, plan, list(cleaned.get("addons") or [])
            )
        return cleaned


def _with_bundled_addons(form, plan, addons, current=()):
    """Keep the add-ons that fit the plan, then add the ones it bundles or requires.

    ``current`` holds codes a tenant already has, which stay even if the
    catalog has since retired or narrowed them.
    """
    kept = []
    for addon in addons:
        already = addon.code in current
        if not addon.is_active and not already:
            form.add_error("addons", f"{addon.name} is not available.")
            continue
        if not already and not addon_fits(addon, plan):
            form.add_error("addons", f"{addon.name} is not available on {plan.name}.")
            continue
        kept.append(addon)
    have = {addon.code for addon in kept}
    for code in bundled_addon_codes(plan):
        if code not in have:
            extra = Addon.objects.filter(code=code, is_active=True).first()
            if extra is not None:
                kept.append(extra)
    return kept


class QuoteForm(forms.Form):
    plan = forms.ModelChoiceField(
        label="Plan",
        queryset=Plan.objects.none(),
        to_field_name="code",
        empty_label=None,
        widget=forms.Select(attrs={"class": INPUT_CLASS}),
    )
    seats = forms.IntegerField(
        label="Active employees",
        min_value=0,
        initial=10,
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )
    addons = forms.ModelMultipleChoiceField(
        label="Add-ons",
        queryset=Addon.objects.none(),
        to_field_name="code",
        required=False,
        widget=forms.CheckboxSelectMultiple(attrs={"class": CHECKBOX_CLASS}),
    )

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields["plan"].queryset = sellable_plans()
        self.fields["addons"].queryset = Addon.objects.filter(is_active=True).order_by(
            "sort_order", "name"
        )
        if not self.is_bound:
            self.fields["plan"].initial = "growth"

    def clean(self):
        cleaned = super().clean()
        plan = cleaned.get("plan")
        addons = cleaned.get("addons")
        if plan is None or addons is None:
            return cleaned
        cleaned["addons"] = _with_bundled_addons(self, plan, list(addons))
        return cleaned


class SubscriptionForm(forms.Form):
    plan = forms.ModelChoiceField(
        label="Plan",
        queryset=Plan.objects.none(),
        to_field_name="code",
        empty_label=None,
        widget=forms.Select(attrs={"class": INPUT_CLASS}),
    )
    addons = forms.ModelMultipleChoiceField(
        label="Add-ons",
        queryset=Addon.objects.none(),
        to_field_name="code",
        required=False,
        widget=forms.CheckboxSelectMultiple(attrs={"class": CHECKBOX_CLASS}),
    )
    confirmed = forms.BooleanField(
        label="I confirm this plan change",
        required=False,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    issue_invoice = forms.BooleanField(
        label="Issue an open invoice now",
        required=False,
        initial=True,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )

    def __init__(self, *args, tenant, **kwargs):
        self.tenant = tenant
        super().__init__(*args, **kwargs)
        self.fields["plan"].queryset = sellable_plans()
        current_ids = []
        if tenant.pk:
            current_ids = list(tenant.addons.values_list("pk", flat=True))
        self.fields["addons"].queryset = Addon.objects.filter(is_active=True).order_by(
            "sort_order", "name"
        )
        if current_ids:
            self.fields["addons"].queryset = (
                Addon.objects.filter(is_active=True) | Addon.objects.filter(pk__in=current_ids)
            ).distinct().order_by("sort_order", "name")
        if not self.is_bound:
            if tenant.plan_fk_id and tenant.plan_fk.code != UNASSIGNED and tenant.plan_fk.is_active:
                self.fields["plan"].initial = tenant.plan_fk.code
            elif tenant.plan_fk_id and tenant.plan_fk.code != UNASSIGNED:
                self.fields["plan"].queryset = (
                    sellable_plans() | Plan.objects.filter(pk=tenant.plan_fk_id)
                ).distinct().order_by("sort_order", "code")
                self.fields["plan"].initial = tenant.plan_fk.code
            self.fields["addons"].initial = list(
                tenant.addons.values_list("code", flat=True)
            )

    def clean(self):
        cleaned = super().clean()
        plan = cleaned.get("plan")
        if (
            plan is not None
            and plan.seat_cap is not None
            and self.tenant.seat_limit > plan.seat_cap
        ):
            self.add_error("plan", f"{plan.name} allows up to {plan.seat_cap} seats.")
        if plan is None:
            return cleaned
        if not plan.is_active and plan.pk != self.tenant.plan_fk_id:
            self.add_error("plan", "That plan is not available.")
        addons = list(cleaned.get("addons") or [])
        current = set(self.tenant.addons.values_list("code", flat=True))
        cleaned["addons"] = _with_bundled_addons(self, plan, addons, current)
        return cleaned


class DeleteConfirmForm(forms.Form):
    backup_confirmed = forms.BooleanField(
        label="Final backup is confirmed (or none needed)",
        required=True,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    customer_notified = forms.BooleanField(
        label="Customer / workspace admin has been notified",
        required=True,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    suspend_acknowledged = forms.BooleanField(
        label="Workspace will be suspended/deleted; I understand this is irreversible",
        required=True,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    confirm_slug = forms.CharField(
        label="Type the slug to delete",
        widget=forms.TextInput(attrs={"class": INPUT_CLASS, "autocomplete": "off"}),
    )


class TenantNotesForm(forms.Form):
    sales_owner = forms.CharField(
        label="Sales owner",
        required=False,
        max_length=200,
        widget=forms.TextInput(attrs={"class": INPUT_CLASS, "placeholder": "Name or email"}),
    )
    tags = forms.CharField(
        label="Tags",
        required=False,
        max_length=255,
        help_text="Comma-separated (e.g. vip, churn-risk, enterprise).",
        widget=forms.TextInput(attrs={"class": INPUT_CLASS}),
    )
    internal_notes = forms.CharField(
        label="Internal notes",
        required=False,
        widget=forms.Textarea(attrs={"class": INPUT_CLASS, "rows": 4}),
    )


class RestoreForm(forms.Form):
    dump_name = forms.ChoiceField(
        label="Backup",
        widget=forms.Select(attrs={"class": INPUT_CLASS}),
    )

    def __init__(self, dumps=None, *args, **kwargs):
        super().__init__(*args, **kwargs)
        choices = []
        for entry in dumps or []:
            when = entry.get("last_modified")
            stamp = when.strftime("%Y-%m-%d %H:%M") if hasattr(when, "strftime") else ""
            size = int(entry.get("size") or 0)
            label = f"{entry['name']} · {size} bytes"
            if stamp:
                label = f"{label} · {stamp}"
            choices.append((entry["name"], label))
        self.fields["dump_name"].choices = choices


class OperatorCreateForm(forms.Form):
    email = forms.EmailField(
        label="Email",
        widget=forms.EmailInput(attrs={"class": INPUT_CLASS}),
    )
    password = forms.CharField(
        label="Password",
        min_length=8,
        help_text="At least 8 characters, not a common password, and not based on the email. Share it through a private channel.",
        widget=forms.PasswordInput(attrs={"class": INPUT_CLASS, "autocomplete": "new-password"}),
    )
    is_staff = forms.BooleanField(
        label="Staff (super)",
        required=False,
        initial=True,
        help_text="Staff can purge, restore, manage catalog, billing ledger actions, and operators.",
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    is_support = forms.BooleanField(
        label="Support",
        required=False,
        initial=False,
        help_text="Support can view tenants and run soft ops (no purge/restore/catalog).",
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )

    def clean_email(self):
        return self.cleaned_data["email"].strip().lower()

    def clean_password(self):
        email = (self.cleaned_data.get("email") or "").strip().lower()
        return validate_operator_password(self.cleaned_data["password"], email)

    def clean(self):
        cleaned = super().clean()
        if not cleaned.get("is_staff") and not cleaned.get("is_support"):
            self.add_error("is_support", "Choose Staff and/or Support.")
        return cleaned


class PlatformEmailForm(forms.Form):
    """Control-plane SMTP template pushed into tenant databases."""

    enabled = forms.BooleanField(
        label="Enabled",
        required=False,
        help_text="Turn on before seeding tenants.",
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    host = forms.CharField(
        label="Email host",
        max_length=256,
        required=False,
        widget=forms.TextInput(
            attrs={"class": INPUT_CLASS, "placeholder": "smtp.example.com"}
        ),
    )
    port = forms.IntegerField(
        label="Port",
        required=False,
        min_value=1,
        max_value=65535,
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "placeholder": "587"}),
    )
    from_email = forms.EmailField(
        label="Default from email",
        required=False,
        widget=forms.EmailInput(attrs={"class": INPUT_CLASS}),
    )
    username = forms.CharField(
        label="Username",
        max_length=256,
        required=False,
        widget=forms.TextInput(attrs={"class": INPUT_CLASS, "autocomplete": "off"}),
    )
    display_name = forms.CharField(
        label="Display name",
        max_length=256,
        required=False,
        widget=forms.TextInput(attrs={"class": INPUT_CLASS, "placeholder": "ClockMe"}),
    )
    password = forms.CharField(
        label="Password",
        required=False,
        help_text="Leave blank to keep the current password.",
        widget=forms.PasswordInput(
            attrs={"class": INPUT_CLASS, "autocomplete": "new-password"},
            render_value=False,
        ),
    )
    use_tls = forms.BooleanField(
        label="Use TLS",
        required=False,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    use_ssl = forms.BooleanField(
        label="Use SSL",
        required=False,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    timeout = forms.IntegerField(
        label="Timeout (seconds)",
        required=False,
        min_value=1,
        max_value=300,
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS}),
    )

    def clean(self):
        cleaned = super().clean()
        if cleaned.get("use_tls") and cleaned.get("use_ssl"):
            raise forms.ValidationError(
                "Use TLS and Use SSL are mutually exclusive."
            )
        if cleaned.get("enabled"):
            for name in ("host", "port", "from_email", "username"):
                if not cleaned.get(name):
                    self.add_error(name, "Required when enabled.")
        return cleaned


class OperatorPasswordForm(forms.Form):
    """An operator changing their own password. Requires the current one."""

    current_password = forms.CharField(
        label="Current password",
        widget=forms.PasswordInput(
            attrs={"class": INPUT_CLASS, "autocomplete": "current-password"}
        ),
    )
    new_password = forms.CharField(
        label="New password",
        min_length=8,
        help_text="At least 8 characters, not a common password, and not based on your email.",
        widget=forms.PasswordInput(
            attrs={"class": INPUT_CLASS, "autocomplete": "new-password"}
        ),
    )

    def __init__(self, operator, *args, **kwargs):
        self.operator = operator
        super().__init__(*args, **kwargs)

    def clean_current_password(self):
        raw = self.cleaned_data["current_password"]
        if not self.operator.check_password(raw):
            raise forms.ValidationError("Current password is not valid.")
        return raw

    def clean_new_password(self):
        return validate_operator_password(
            self.cleaned_data["new_password"], self.operator.email
        )


class SuspendForm(forms.Form):
    reason = forms.CharField(
        label="Suspension reason",
        min_length=1,
        max_length=200,
        widget=forms.TextInput(
            attrs={"class": INPUT_CLASS, "maxlength": "200", "placeholder": "Why is this workspace paused?"}
        ),
    )

    def clean_reason(self):
        reason = self.cleaned_data["reason"].strip()
        if not reason:
            raise forms.ValidationError("Enter a suspension reason.")
        return reason


class TenantQuotaForm(forms.Form):
    seat_limit = forms.IntegerField(
        label="Seat limit",
        min_value=1,
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "1"}),
    )
    storage_limit_gb = forms.IntegerField(
        label="Storage limit (GB)",
        min_value=0,
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )
    module_employee_records = forms.BooleanField(
        label="Employee records",
        required=False,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    module_payroll_engine = forms.BooleanField(
        label="Payroll engine",
        required=False,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    module_performance_reviews = forms.BooleanField(
        label="Performance reviews",
        required=False,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )

    def __init__(self, *args, tenant, **kwargs):
        self.tenant = tenant
        super().__init__(*args, **kwargs)
        if not self.is_bound:
            self.fields["seat_limit"].initial = tenant.seat_limit
            self.fields["storage_limit_gb"].initial = tenant.storage_limit_gb
            self.fields["module_employee_records"].initial = tenant.module_employee_records
            self.fields["module_payroll_engine"].initial = tenant.module_payroll_engine
            self.fields["module_performance_reviews"].initial = tenant.module_performance_reviews

    def clean_seat_limit(self):
        seats = self.cleaned_data["seat_limit"]
        if seats < self.tenant.active_seats:
            raise forms.ValidationError(
                f"Seat limit cannot be below the snapshot of {self.tenant.active_seats}."
            )
        plan = self.tenant.plan_fk
        if plan is not None and plan.seat_cap is not None and seats > plan.seat_cap:
            raise forms.ValidationError(f"{plan.name} allows up to {plan.seat_cap} seats.")
        return seats

    def clean_storage_limit_gb(self):
        storage = self.cleaned_data["storage_limit_gb"]
        if storage < self.tenant.used_storage_gb:
            raise forms.ValidationError(
                f"Storage limit cannot be below the snapshot of {self.tenant.used_storage_gb} GB."
            )
        return storage


def _optional_cap(value):
    if value in (None, ""):
        return None
    return int(value)


MAX_PLAN_FEATURES = 20
MAX_FEATURE_LENGTH = 160


class PlanCatalogForm(forms.Form):
    code = forms.SlugField(
        label="Code",
        max_length=32,
        widget=forms.TextInput(attrs={"class": INPUT_CLASS}),
    )
    name = forms.CharField(
        label="Name",
        max_length=64,
        widget=forms.TextInput(attrs={"class": INPUT_CLASS}),
    )
    description = forms.CharField(
        label="Description",
        required=False,
        widget=forms.Textarea(attrs={"class": INPUT_CLASS, "rows": 3}),
    )
    status = forms.ChoiceField(
        label="Status",
        choices=Plan.Status.choices,
        widget=forms.Select(attrs={"class": INPUT_CLASS}),
    )
    price_monthly = forms.IntegerField(
        label="Price per active employee / month",
        min_value=0,
        help_text="Whole rupees, exclusive of GST. Billed monthly.",
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )
    contact_sales = forms.BooleanField(
        label="Talk to Sales instead of showing a price",
        required=False,
        help_text="The public site hides the price and offers a sales enquiry form. The price above is still used to quote and invoice.",
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    seat_cap = forms.IntegerField(
        label="Employee cap",
        required=False,
        min_value=0,
        help_text="Leave empty for no cap.",
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )
    features = forms.CharField(
        label="Plan features",
        required=False,
        help_text=f"One feature per line, shown in this order. Up to {MAX_PLAN_FEATURES} lines of {MAX_FEATURE_LENGTH} characters.",
        widget=forms.Textarea(
            attrs={
                "class": INPUT_CLASS,
                "rows": 6,
                "placeholder": "Unlimited leave policies\nPayroll with statutory reports",
            }
        ),
    )
    included_addons = forms.ModelMultipleChoiceField(
        label="Included add-ons",
        queryset=Addon.objects.none(),
        required=False,
        help_text="Bundled with this plan at no extra charge. Other add-ons stay optional and are priced on their own.",
        widget=forms.CheckboxSelectMultiple(attrs={"class": CHECKBOX_CLASS}),
    )
    trial_days = forms.IntegerField(
        label="Trial days",
        min_value=0,
        initial=14,
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )
    setup_fee = forms.IntegerField(
        label="Setup fee (INR)",
        min_value=0,
        initial=0,
        help_text="Added to the first invoice only. Whole rupees, exclusive of GST.",
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )
    sort_order = forms.IntegerField(
        label="Display order",
        min_value=0,
        initial=0,
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )

    def __init__(self, *args, instance=None, **kwargs):
        self.instance = instance
        super().__init__(*args, **kwargs)
        addon_rows = Addon.objects.filter(is_active=True)
        if instance is not None and instance.pk:
            # A bundled add-on that was since retired stays listed so a save does not drop it.
            addon_rows = Addon.objects.filter(
                Q(is_active=True) | Q(included_in_plans=instance)
            ).distinct()
        self.fields["included_addons"].queryset = addon_rows.order_by("sort_order", "name")
        if instance is not None:
            self.fields["code"].disabled = True
            self.fields["code"].initial = instance.code
            self.fields["name"].initial = instance.name
            self.fields["description"].initial = instance.description
            self.fields["status"].initial = instance.status
            self.fields["price_monthly"].initial = instance.monthly_price
            self.fields["contact_sales"].initial = instance.contact_sales
            self.fields["seat_cap"].initial = instance.seat_cap
            self.fields["features"].initial = "\n".join(
                instance.features.values_list("text", flat=True)
            )
            self.fields["included_addons"].initial = list(
                instance.included_addons.values_list("pk", flat=True)
            )
            self.fields["trial_days"].initial = instance.trial_days
            self.fields["setup_fee"].initial = instance.setup_fee_rupees
            self.fields["sort_order"].initial = instance.sort_order

    def clean_code(self):
        code = (self.cleaned_data.get("code") or "").strip().lower()
        if code == UNASSIGNED:
            raise forms.ValidationError("Unassigned is reserved.")
        taken = Plan.objects.filter(code=code)
        if self.instance is not None:
            taken = taken.exclude(pk=self.instance.pk)
        if taken.exists():
            raise forms.ValidationError("A plan with this code already exists.")
        return code

    def clean_features(self):
        lines = []
        for raw in (self.cleaned_data.get("features") or "").splitlines():
            text = " ".join(raw.split())
            if not text:
                continue
            if len(text) > MAX_FEATURE_LENGTH:
                raise forms.ValidationError(
                    f"Keep each feature under {MAX_FEATURE_LENGTH} characters: “{text[:40]}…”"
                )
            if text.lower() in {line.lower() for line in lines}:
                continue
            lines.append(text)
        if len(lines) > MAX_PLAN_FEATURES:
            raise forms.ValidationError(f"A plan can list up to {MAX_PLAN_FEATURES} features.")
        return lines

    def save(self):
        from control.models import PlanFeature, PlanPrice

        data = self.cleaned_data
        plan = self.instance or Plan(code=data["code"])
        plan.name = data["name"].strip()
        plan.description = data["description"]
        plan.status = data["status"]
        plan.is_active = data["status"] == Plan.Status.ACTIVE
        plan.monthly_price = data["price_monthly"]
        plan.seat_cap = _optional_cap(data.get("seat_cap"))
        plan.contact_sales = bool(data.get("contact_sales"))
        plan.trial_days = data["trial_days"]
        plan.setup_fee_rupees = data["setup_fee"]
        plan.sort_order = data["sort_order"]
        plan.save()
        PlanPrice.objects.update_or_create(
            plan=plan,
            cadence="monthly",
            defaults={"unit_rupees": data["price_monthly"]},
        )
        plan.included_addons.set(data["included_addons"])
        plan.features.all().delete()
        PlanFeature.objects.bulk_create(
            [
                PlanFeature(plan=plan, text=text, sort_order=index)
                for index, text in enumerate(data["features"])
            ]
        )
        return plan


class AddonCatalogForm(forms.Form):
    code = forms.SlugField(
        label="Code",
        max_length=32,
        widget=forms.TextInput(attrs={"class": INPUT_CLASS}),
    )
    name = forms.CharField(
        label="Name",
        max_length=120,
        widget=forms.TextInput(attrs={"class": INPUT_CLASS}),
    )
    description = forms.CharField(
        label="Description",
        required=False,
        widget=forms.Textarea(attrs={"class": INPUT_CLASS, "rows": 3}),
    )
    is_active = forms.BooleanField(
        label="Active",
        required=False,
        initial=True,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    per_seat = forms.BooleanField(
        label="Price is per active employee",
        required=False,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    required_on_plan = forms.BooleanField(
        label="Mandatory on compatible plans",
        required=False,
        widget=forms.CheckboxInput(attrs={"class": CHECKBOX_CLASS}),
    )
    price_monthly = forms.IntegerField(
        label="Monthly price",
        min_value=0,
        help_text="Whole rupees per month, exclusive of GST. A plan that includes this add-on does not pay it.",
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )
    sort_order = forms.IntegerField(
        label="Display order",
        min_value=0,
        initial=0,
        widget=forms.NumberInput(attrs={"class": INPUT_CLASS, "min": "0"}),
    )
    compatible_plans = forms.ModelMultipleChoiceField(
        label="Compatible plans",
        queryset=Plan.objects.none(),
        required=False,
        help_text="Leave empty to allow every plan.",
        widget=forms.CheckboxSelectMultiple(attrs={"class": CHECKBOX_CLASS}),
    )

    def __init__(self, *args, instance=None, **kwargs):
        self.instance = instance
        super().__init__(*args, **kwargs)
        self.fields["compatible_plans"].queryset = Plan.objects.exclude(code=UNASSIGNED).order_by(
            "sort_order", "code"
        )
        if instance is not None:
            self.fields["code"].disabled = True
            self.fields["code"].initial = instance.code
            self.fields["name"].initial = instance.name
            self.fields["description"].initial = instance.description
            self.fields["is_active"].initial = instance.is_active
            self.fields["per_seat"].initial = instance.per_seat
            self.fields["required_on_plan"].initial = instance.required
            self.fields["price_monthly"].initial = instance.amount
            self.fields["sort_order"].initial = instance.sort_order
            self.fields["compatible_plans"].initial = list(
                instance.compatible_plans.values_list("pk", flat=True)
            )

    def clean_code(self):
        code = (self.cleaned_data.get("code") or "").strip().lower()
        taken = Addon.objects.filter(code=code)
        if self.instance is not None:
            taken = taken.exclude(pk=self.instance.pk)
        if taken.exists():
            raise forms.ValidationError("An add-on with this code already exists.")
        return code

    def save(self):
        from control.models import AddonPrice

        data = self.cleaned_data
        addon = self.instance or Addon(code=data["code"])
        addon.name = data["name"].strip()
        addon.description = data["description"]
        addon.is_active = bool(data["is_active"])
        addon.per_seat = bool(data["per_seat"])
        addon.required = bool(data["required_on_plan"])
        addon.amount = data["price_monthly"]
        addon.sort_order = data["sort_order"]
        addon.save()
        addon.compatible_plans.set(data["compatible_plans"])
        AddonPrice.objects.update_or_create(
            addon=addon,
            cadence="monthly",
            defaults={"unit_rupees": data["price_monthly"]},
        )
        return addon
