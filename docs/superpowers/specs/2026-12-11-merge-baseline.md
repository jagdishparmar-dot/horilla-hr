# Pre-merge baseline (tip of `feature/database-per-tenant`, `2e81caa88`)

Date: 2026-12-11
Command: `python manage.py test attendance geofencing horilla_api employee --parallel 6`
Environment: local venv, Postgres on 127.0.0.1:5432, reused test DB.

Result: **563 tests, 5 failures** (about 10 minutes). The same 5 fail when run serially, so they are deterministic
and exist before the merge. Do not count them as merge regressions.

| Test | Failure |
|---|---|
| `geofencing.tests.test_work_site_fence.WorkSiteFenceTests.test_web_punch_outside_the_assigned_site_is_refused` | `AssertionError: unexpectedly None` (line 59) |
| `horilla_api.tests.test_jwt_auth.ForgotPasswordAPITests.test_unconfigured_mail_server_is_400` | `200 != 400` |
| `horilla_api.tests.test_mobile_directory_documents.WorkSiteTests.test_assigned_site_is_reported_even_when_its_fence_is_off` | `None != 'site'` |
| `horilla_api.tests.test_mobile_directory_documents.DirectoryTests.test_archived_employees_are_hidden_and_unknown_ids_404` | `200 != 404` |
| `horilla_api.tests.test_mobile_directory_documents.DirectoryTests.test_lists_colleagues_of_my_company_only` | other-company employee 1212 listed |

Notes:
- Three of the five touch WorkSite or the mobile directory. Expect their expected behavior to change with the
  geofencing port in Phase 1 tier 2/3. Fix or rewrite them there.
- The full smoke suite (`make test-smoke`) was not baselined. It took over 25 minutes serially. Run it with
  `--parallel` as the Phase 3 gate.
- On this machine the background shell runner aborts. Run long tests via `Start-Process` with redirected output.
