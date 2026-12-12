# Platform-managed email (control → tenants)

## Goal
Operators configure one SMTP template in the control panel and push it into tenant databases after setup. Tenant admins can **view** the mail-server list but cannot create, edit, or delete entries.

## Design
1. **Control DB:** singleton `PlatformEmailConfig` (host, port, from, username, display_name, password Fernet-encrypted, TLS/SSL, timeout, `enabled` flag).
2. **Control UI:** “Platform email” settings page; per-tenant **Seed email** action (ProvisionJob `seed_email`).
3. **Tenant DB:** upsert primary `DynamicEmailConfiguration` with `is_platform_managed=True`. Password stored as today (plaintext CharField on that model).
4. **Tenant UI:** list stays visible; Edit / Create / Delete / Test-mutate controls disabled when any platform-managed row exists (or when multitenant + managed primary). Mutating URLs return 403.
5. **Policy:** seed overwrites the managed primary; does not delete non-managed company-specific rows. Create/update/delete of managed rows blocked for tenant users.

## Non-goals
- Auto-seed on every create (operator push after setup).
- Per-tenant custom SMTP while managed mode is on.
- Changing Django `EMAIL_*` env as the primary path.
