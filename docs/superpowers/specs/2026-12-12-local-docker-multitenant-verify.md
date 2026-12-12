# Local Docker multitenant verification

Date: 2026-12-12  
Branch: `merge/2.0-into-tenant`

## Stack

`docker-compose.yml` + `docker-compose.override.yml` (multitenant):

- `HORILLA_MULTITENANT=1`
- `DATABASE_URL` → `horilla_control`
- Services: `db`, `redis`, `web`, `scheduler`, `provisioner`

Fresh volume notes:

1. Postgres image still creates `horilla_db` via `POSTGRES_DB`.
2. Create `horilla_control` before web starts (see commands below).

## Boot sequence used

```powershell
# Docker Desktop must be running
docker compose down -v
docker compose up -d db redis
# wait until healthy, then:
docker compose exec -T db psql -U horilla_user -d postgres -c "CREATE DATABASE horilla_control OWNER horilla_user;"
docker compose exec -T db psql -U horilla_user -d horilla_control -c "REVOKE CONNECT ON DATABASE horilla_control FROM PUBLIC; GRANT CONNECT ON DATABASE horilla_control TO horilla_user; ALTER ROLE horilla_user WITH CREATEDB CREATEROLE;"
docker compose up --build -d web
# wait until web health = healthy (control migrate + collectstatic; ~10 min cold)
docker compose up -d scheduler provisioner
```

## Seeded for this verify

| Item | Value |
|------|--------|
| Control operator | `ops@localhost` / `ops-dev-password` |
| Tenant | slug `demo`, plan starter, status **trialing** |
| Tenant DB | `tenant_demo` / role `tenant_demo` |
| Domain | `demo.localhost` (verified, primary) |
| Provision job | **succeeded** |

Bootstrap script: `docker/_bootstrap_control_demo.py` (piped into `manage.py shell`).

## URLs (hosts file / browser)

Browsers resolve `*.localhost` to loopback. Use the **Host** name, not only `127.0.0.1`:

| Purpose | URL |
|---------|-----|
| Health | http://127.0.0.1:8000/health/ |
| Control login | http://manage.localhost:8000/control/login/ |
| Tenant login / init | http://demo.localhost:8000/login/ |

Reveal tenant setup password:

```powershell
@'
from control.models import Tenant
print(Tenant.objects.get(slug="demo").setup_password())
'@ | docker compose exec -T web python manage.py shell
```

Then open the tenant login page → **Initialize Database** with that password → create the first admin.

## Checks completed

- [x] Control DB migrated (`horilla_control`)
- [x] `/health/` → 200
- [x] Provisioner created `tenant_demo` and finished CREATE job
- [x] Tenant status `trialing`, domain `demo.localhost`
- [x] `demo.localhost` → `/login/` 200
- [x] Control login page reachable on `manage.localhost`

## Manual follow-ups

- [x] Sign in to control + tenant in browser (operator confirmed)
- [x] Flutter API smoke: login → home → work-site → punch toggle  
  (`test/mobile_startup_api_smoke_test.dart` against `demo` with  
  `API_BASE_URL=http://127.0.0.1:8000/api/v1` + `TENANT_HOST=demo.localhost`)
- [ ] Optional: `docker compose exec web python manage.py migrate_tenants`

### Flutter smoke command

```powershell
flutter test test/mobile_startup_api_smoke_test.dart `
  --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 `
  --dart-define=TENANT_HOST=demo.localhost `
  --dart-define=TEST_USERNAME=demo@employee.com `
  --dart-define=TEST_PASSWORD=Demo@12345
```

Note: Dart on Windows may not resolve `*.localhost`; use loopback + `TENANT_HOST`.
