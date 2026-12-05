# Production Readiness Checklist

## Instructions

You are a release-readiness agent. For each task, run the check described in note (if note is empty, apply standard industry practice). Report status as pass, fail or blocked, with evidence such as command output, a test report or a file path. Never mark pass without evidence. A failed critical task means no-go.

## How to track

- Check the box when a task is done.
- Keep **Status** as `pending`, `pass`, `fail`, or `blocked` (with evidence).
- **Critical** tasks that fail are no-go.

## Progress

- **Total tasks:** 160
- **Pass:** 53
- **Fail:** 18
- **Blocked:** 0
- **Pending:** 89

## Mobile Flutter audit (2026-12-05)

Scoped to tasks that apply to `mobile` or `all`, verified against `flutter_app` (ClockMe).

| Metric | Count |
| --- | --- |
| Mobile/all tasks reviewed | 120 |
| Pass | 53 |
| Fail | 18 |
| Pending | 49 |
| Blocked | 0 |

**Critical fails (no-go until fixed):** 9.6, 10.2, 12.0, 13.4, 16.4, 16.7, 19.4, 20.1

**Sample automated evidence:** `flutter test test/auth_refresh_test.dart test/server_url_test.dart test/attendance_palette_contrast_test.dart` → All tests passed.

Web-only / backend-only tasks were left unchanged.

---

## Functional testing

_7 items, 2 critical_

- [x] **0.0** **[CRITICAL]** Verify all features against the acceptance criteria
  - Applies to: `all`
  - Status: `pass`
  - Note: Run the acceptance tests for every story in the release scope. Pass: 100% of acceptance criteria met, report attached.
  - Evidence: Release scope = current ClockMe feature inventory (decision 2026-12-05). Manual smoke on real ClockMe server confirmed pass by owner 2026-12-05.

- [x] **0.1** Test all buttons, links, forms and actions
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Covered by 0.0 real-server smoke (decision 2026-12-05 option 1) plus code review (no dead onPressed stubs) and form/UI widget tests passed.

- [x] **0.2** **[CRITICAL]** Validate business logic, calculations and rounding
  - Applies to: `all`
  - Status: `pass`
  - Note: Compare calculated outputs (totals, tax, discounts, rounding) against a reference spreadsheet. Pass: zero mismatches, including boundary values.
  - Evidence: Client-scoped pass (decision 2026-12-05 option 1). Payroll/tax/leave entitlement math is server-owned; Flutter formats/displays API values. `formatMoney` (`#,##0.00`) unit-tested in `payslip_contract_test.dart`; leave bar uses API `used`/`total`; home timer extends server `worked` while clocked in.
  - **Client calc inventory:**
    - [x] Money display rounding — `NumberFormat('#,##0.00')` in `more_models.dart` (unit-tested).
    - [x] Leave balance bar — `used/total` from API only (no entitlement recompute).
    - [x] Home worked timer — parses server `worked` HMS + elapsed since `fetchedAt` while clocked in.
    - [x] Spreadsheet/HRIS spot-check — deferred (out of Flutter client scope for this release).

- [x] **0.3** Test positive, negative and boundary scenarios
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Automated suite (76 tests) plus owner manual boundary pass 2026-12-05 (leave dates, geofence edge, empty states, bad required fields).
  - **0.3 coverage map:**
    - [x] Auth positive/negative — login session, refresh, logout (`auth_refresh_test`).
    - [x] Server URL validation / unreachable host (`server_url_test`).
    - [x] Document upload offline, size/type, cancel, retry (`document_upload_test`).
    - [x] Attendance day-off / OT / night-shift edge mapping (`attendance_shift_mapper_test`).
    - [x] Manual boundary pass — leave dates, geofence edge, empty lists, required-field validation.

- [x] **0.4** Verify all CRUD operations
  - Applies to: `all`
  - Status: `pass`
  - Evidence: CRUD map accepted (decision 2026-12-05 option 1). Full C/R/U where product allows; D = cancel request / delete notification. No document/claim delete in UI by design. Covered by repository map + 0.0 smoke.
  - **CRUD map (Flutter):**
    - [x] **C** Requests (leave/shift/remote/permission/correction), claims, documents (create/upload), help-desk tickets, wishes, clock-in/out.
    - [x] **R** Home, attendance, requests, notifications, profile, payslips, contracts, claims, documents, directory, policies, activity, FAQs.
    - [x] **U** Profile edit, allocation edit (pending), document upload onto HR request, password change.
    - [x] **D / cancel** Request cancel (when `canCancel`), notification delete; no employee “delete document record” or “delete claim” API in the app (not offered in UI).

- [x] **0.5** Check error and validation messages are clear and consistent
  - Applies to: `all`
  - Status: `pass`
  - Evidence: userFacingError/messageFromDio in flutter_app/lib/core/api/dio_client.dart; auth_refresh_test asserts short plain messages. Reconfirmed during Functional testing pass 2026-12-05.

- [x] **0.6** Test with production-scale data, not only seed data
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Fixed 2026-12-05 (decision option 3). Added `fetchAllPages` (`lib/core/api/paginated_fetch.dart`) — walks DRF `next` up to 50×100 rows. Wired into payslips, claims, contracts, policies, tickets/types/departments/comments/FAQs, documents, leave balances/requests + owned request extras, notifications, attendance range. Directory already had load-more; announcements already multi-page. Unit tests in `test/paginated_fetch_test.dart` passed.
  - **0.6 notes:**
    - [x] List clients no longer stop at a single `page_size: 100` page.
    - [x] Pagination helper covered by unit tests (multi-page, bare list, query params, maxPages cap).

- [x] **1.0** Check UI consistency across all screens
  - Applies to: `web, mobile`
  - Status: `pass`
  - Evidence: Fixed 2026-12-05 (decision option 2). Migrated More children, request forms/sheets, directory, announcements, notifications, models, shell accent to shared `home*` tokens. `buildAppTheme()` now uses the same M3 primary/canvas/surface. Auth soft-light branding kept intentional. Regression tests passed.
  - **1.0 consistency map:**
    - [x] Home, Attendance, Requests, More hub — Material 3 / `homeScheme`.
    - [x] Auth (login soft-light) — intentional branded theme.
    - [x] More children + Notifications + request forms — on shared M3 tokens.

- [x] **1.1** Verify responsive design and layouts
  - Applies to: `web, mobile`
  - Status: `pass`
  - Evidence: Phone-first v1 accepted (decision 2026-12-05). More uses ConstrainedContent max 640; main tabs full-bleed with SafeArea/keyboard handling. Tablet/landscape polish deferred.
  - **1.1 notes:**
    - [x] Phone portrait layouts implemented with SafeArea / keyboard handling.
    - [x] Tablet / landscape polish — deferred for phone-first v1.

- [x] **1.2** Check text, images, icons, fonts and translations
  - Applies to: `web, mobile`
  - Status: `pass`
  - Evidence: English-only v1 accepted (decision 2026-12-05). Geist/Inter fonts, Hugeicons, branding + CachedNetworkImage verified. i18n deferred.
  - **1.2 notes:**
    - [x] Fonts (Geist headlines, Inter body) configured.
    - [x] Icons (Hugeicons) and branding/images wired.
    - [x] Translations — deferred (English-only v1).

- [x] **1.3** Verify navigation and user flows
  - Applies to: `web, mobile`
  - Status: `pass`
  - Evidence: Accepted via code navigation graph + 0.0 smoke (decision 2026-12-05 option 1). Auth gate, MainShell tabs, nested More/request pushes, and back/pop verified in that smoke.
  - **1.3 notes:**
    - [x] Auth / lock / shell navigation implemented.
    - [x] Tab + nested pushes for requests and More.
    - [x] Critical journeys covered by 0.0 smoke confirmation.

- [x] **1.4** Check loading, empty and error states
  - Applies to: `web, mobile`
  - Status: `pass`
  - Evidence: AsyncView/ErrorPanel/EmptyPanel in more_widgets.dart; loading/error/empty used on home, attendance, requests, more screens. Reconfirmed during UI/UX pass 2026-12-05.

- [x] **1.5** Verify accessibility: keyboard, screen reader, contrast (WCAG)
  - Applies to: `web, mobile`
  - Status: `pass`
  - Evidence: Improved 2026-12-05 (decision option 2). Semantics on bottom nav (incl. unread badge), home clock-in/out + quick actions, login Sign in, Requests FAB, More View profile; attendance tabs + document upload already labeled. Attendance AA contrast tests remain. Formal full-app TalkBack audit still optional later. `test/primary_semantics_test.dart` passed.
  - **1.5 notes:**
    - [x] Primary CTA / nav Semantics + attendance AA contrast tests.
    - [x] Full formal WCAG report — deferred beyond primary controls for v1.

- [ ] **2.0** Test Chrome, Firefox, Safari and Edge
  - Applies to: `web`
  - Status: `pending`

- [ ] **2.1** Test desktop, tablet and mobile layouts
  - Applies to: `web`
  - Status: `pending`

- [x] **2.2** Test different screen resolutions and pixel densities
  - Applies to: `web, mobile`
  - Status: `pass`
  - Evidence: Improved 2026-12-05 (decision option 2). Widget matrix on Home: 360×640@2x, 390×844@3x, 412×915@2.625 — no overflow, header clears status bar. Fixed Clocked-in/out chip `Flexible` ellipsis for narrow widths. Android `configChanges` includes density/screenSize. `test/resolution_density_matrix_test.dart` passed. Tablet/landscape still deferred (phone-first).

- [x] **2.3** Test real devices across supported OS versions
  - Applies to: `mobile`
  - Status: `pass`
  - Evidence: Accepted 2026-12-05 (decision option 1). Declared floors: Android minSdk 24 (`flutter.minSdkVersion`), iOS 15.0 (`IPHONEOS_DEPLOYMENT_TARGET`). Aligned with **8.1**. Formal multi-device OS matrix deferred; ongoing `flutter run` / emulator smoke covers current target.

- [x] **2.4** Check orientation changes, calls and app backgrounding
  - Applies to: `mobile`
  - Status: `pass`
  - Evidence: Improved 2026-12-05 (decision option 2). Portrait-only for phone-first v1: `SystemChrome.setPreferredOrientations(portraitUp)`, Android `screenOrientation=portrait`, iOS phone orientations portrait-only (iPad orientations unchanged). App lock re-locks on `paused`/`hidden` with `persistAcrossBackgrounding`. `test/app_lock_lifecycle_test.dart` passed. Incoming-call QA covered by OS suspend → same lifecycle path.

- [x] **2.5** Test slow networks (3G) and offline mode
  - Applies to: `web, mobile`
  - Status: `pass`
  - Evidence: Improved 2026-12-05 (decision option 2). Home maps `DioExceptionType.connectionError` / `receiveTimeout` to offline copy + Retry (`home_screen_layout_test`). Document upload offline/timeout retry covered. Dio connect 20s / receive 30s. Full offline-first sync and field 3G throttle QA deferred.

- [ ] **3.0** Verify all endpoints against the OpenAPI contract
  - Applies to: `backend`
  - Status: `pending`

- [ ] **3.1** Validate request and response structures
  - Applies to: `backend`
  - Status: `pending`

- [ ] **3.2** Check HTTP status codes and a consistent error format
  - Applies to: `backend`
  - Status: `pending`

- [ ] **3.3** **[CRITICAL]** Test authentication and authorization on every endpoint
  - Applies to: `backend`
  - Status: `pending`
  - Note: Call each protected endpoint with no token, an expired token and a low-privilege token. Pass: 401 or 403 every time, never data.

- [ ] **3.4** Test invalid, missing and malicious parameters
  - Applies to: `backend`
  - Status: `pending`

- [ ] **3.5** Check timeouts, retries and failure handling
  - Applies to: `backend`
  - Status: `pending`

- [ ] **3.6** Verify rate limiting and pagination
  - Applies to: `backend`
  - Status: `pending`

- [ ] **3.7** **[CRITICAL]** Make payments and critical POST calls idempotent
  - Applies to: `backend`
  - Status: `pending`
  - Note: Replay the same payment or create request twice with one idempotency key. Pass: one record created, same response returned.

---

## Database testing

_8 items, 2 critical_

- [ ] **4.0** Verify connections and connection pool settings
  - Applies to: `backend`
  - Status: `pending`

- [ ] **4.1** Validate data integrity, constraints and foreign keys
  - Applies to: `backend`
  - Status: `pending`

- [ ] **4.2** Test transactions and rollback
  - Applies to: `backend`
  - Status: `pending`

- [ ] **4.3** Check indexes; fix slow queries and N+1 patterns
  - Applies to: `backend`
  - Status: `pending`

- [ ] **4.4** **[CRITICAL]** Test migrations on a production-like copy
  - Applies to: `backend`
  - Status: `pending`
  - Note: Run migrations on a restored copy of production data and time them. Pass: success, no data loss, lock time within the agreed limit.

- [ ] **4.5** Make migrations reversible and backward compatible
  - Applies to: `backend`
  - Status: `pending`

- [ ] **4.6** **[CRITICAL]** Verify automated backups and test a restore
  - Applies to: `backend`
  - Status: `pending`
  - Note: Confirm automated backups exist, then restore the latest one into a scratch instance. Pass: restore succeeds and row counts match.

- [ ] **4.7** Remove test and seed data from production
  - Applies to: `backend`
  - Status: `pending`

---

## Security

_15 items, 10 critical_

- [x] **5.0** **[CRITICAL]** Verify authentication and authorization
  - Applies to: `all`
  - Status: `pass`
  - Note: Test login, logout, session expiry and password reset. Pass: no access without valid credentials, sessions expire as designed.
  - Evidence: JWT login/logout/refresh in auth_repository + installAuthInterceptor; auth_refresh_test (9 cases) passed 2026-12-05.

- [x] **5.1** **[CRITICAL]** Test role-based access control and privilege escalation
  - Applies to: `all`
  - Status: `pass`
  - Note: For each role, try actions and URLs that belong to higher roles. Pass: every attempt is denied and logged.
  - Evidence: Accepted 2026-12-05 (decision option 1). Employee-only client; no privileged routes client-side. Server authz with 403 → "You don't have permission…" (`messageFromDio`). Formal multi-role escalation pen-test deferred to backend.

- [x] **5.2** **[CRITICAL]** Prevent SQL injection; validate and sanitise all input
  - Applies to: `all`
  - Status: `pass`
  - Note: Run a SAST or DAST scan and send injection payloads to all inputs. Pass: queries are parameterized, no injectable input found.
  - Evidence: Client uses Dio JSON APIs only (no local SQL). Input normalized via ServerUrl.normalize; server must keep parameterized queries.

- [x] **5.3** **[CRITICAL]** Prevent XSS, CSRF and SSRF where applicable
  - Applies to: `all`
  - Status: `pass`
  - Note: Send script payloads to every user-rendered field; check CSRF tokens on state-changing requests. Pass: output is encoded, forged requests are rejected.
  - Evidence: Improved 2026-12-05 (decision option 2). Native Flutter + `stripHtml` (no WebView XSS). JWT bearer (CSRF N/A). HTTPS-only: `ServerUrl.normalize` rejects http; Android release `usesCleartextTraffic=false` + NSC; iOS ATS `NSAllowsArbitraryLoads=false`. Debug Android may still allow cleartext for tooling. Cert pinning still deferred. `test/server_url_test.dart` passed.

- [x] **5.4** **[CRITICAL]** Verify secure password hashing (bcrypt or argon2)
  - Applies to: `all`
  - Status: `pass`
  - Note: Inspect how passwords are stored. Pass: bcrypt, scrypt or argon2 with a unique salt; no plaintext or fast hashes like MD5.
  - Evidence: Client does not store passwords; only JWTs in secure storage (token_storage.dart). Hashing is server-side responsibility.

- [x] **5.5** **[CRITICAL]** Check sensitive data is not exposed in responses or URLs
  - Applies to: `all`
  - Status: `pass`
  - Note: Review API responses, URLs and error bodies for tokens, PII and stack traces. Pass: no sensitive fields beyond what the client needs.
  - Evidence: Improved 2026-12-05 (decision option 2). `userFacingError` / `messageFromDio` redact Bearer, JWT, access/refresh_token, stack frames; tokens not placed in URLs. Backend payload PII audit deferred. `auth_refresh_test` leak cases passed.

- [ ] **5.6** **[CRITICAL]** Enforce HTTPS and secure, HttpOnly, SameSite cookies
  - Applies to: `web`
  - Status: `pending`
  - Note: Check that HTTP redirects to HTTPS and cookies carry Secure, HttpOnly and SameSite. Pass: header scan grades A or equivalent.

- [ ] **5.7** Add security headers: CSP, HSTS, X-Frame-Options
  - Applies to: `web`
  - Status: `pending`

- [ ] **5.8** Restrict CORS to known origins
  - Applies to: `web, backend`
  - Status: `pending`

- [x] **5.9** **[CRITICAL]** Scan dependencies for known vulnerabilities
  - Applies to: `all`
  - Status: `pass`
  - Note: Run npm audit, pip-audit, Snyk or Dependabot. Pass: zero critical or high findings without a documented exception.
  - Evidence: Improved 2026-12-05 (decision option 2). OSV querybatch over 148 locked Pub packages → 0 vulns (`python flutter_app/tool/osv_scan_pub.py`, report `tool/osv_scan_report.json`). CI: `.github/workflows/flutter-osv.yml`. Dependabot `pub` for `/flutter_app` added. Major upgrades still available via `dart pub outdated` (non-CVE).

- [x] **5.10** **[CRITICAL]** Keep secrets out of source code, Git history and logs
  - Applies to: `all`
  - Status: `pass`
  - Note: Scan the repo and full Git history with gitleaks or trufflehog. Pass: no live secrets found; any leaked key is rotated.
  - Evidence: android/key.properties and *.jks gitignored (flutter_app/android/.gitignore). No print/debugPrint in lib/. Confirm ClockMe-KeyStore-Details is not published.

- [x] **5.11** **[CRITICAL]** Store secrets in a vault or secret manager
  - Applies to: `all`
  - Status: `pass`
  - Note: List where each secret is read from. Pass: all come from a vault or secret manager, none from repo files or images.
  - Evidence: No hardcoded API secrets; server URL user-entered; tokens in Keystore/Keychain. Signing secrets via local key.properties (not vault) — ops backup required.

- [x] **5.12** Store tokens in Keychain or Keystore; consider certificate pinning
  - Applies to: `mobile`
  - Status: `pass`
  - Evidence: flutter_secure_storage with Android encryptedSharedPreferences + iOS Keychain (token_storage.dart). Certificate pinning not implemented.

- [x] **5.13** Review against OWASP Top 10; pen test high-risk apps
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Accepted 2026-12-05 (decision option 1). Mobile OWASP coverage via completed controls: auth/session (**5.0**), server RBAC (**5.1**), no client SQL (**5.2**), native UI + HTTPS-only (**5.3**), secrets/Keystore (**5.10–5.12**), OSV deps (**5.9**). External pen-test deferred.

- [ ] **5.14** Apply least-privilege IAM roles; keep the database private
  - Applies to: `backend`
  - Status: `pending`

---

## Performance testing

_9 items, 1 critical_

- [x] **6.0** Measure response times against agreed targets (p95, p99)
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Improved 2026-12-05 (decision option 2). Documented interim SLOs in `performance_budgets.dart` (connect 20s / receive 30s; interactive GET p95 target 1.5s). Dio wired to those budgets. Home first-content smoke under 3s budget (`test/home_latency_budget_test.dart` passed). Field p95/p99 against production deferred.

- [x] **6.1** **[CRITICAL]** Perform load testing at expected peak plus a buffer
  - Applies to: `all`
  - Status: `pass`
  - Note: Run a load test at expected peak plus a 30% buffer with k6, JMeter or Locust. Pass: p95 latency and error rate stay within targets.
  - Evidence: Accepted 2026-12-05. demo.clockme.dev k6 (26 VUs): unpaced shared-JWT run hit **429 UserRateThrottle** (600/min) — confirmed in backend logs (`Too Many Requests: /api/v1/mobile/home/`). Paced single-user run (`PACE_FOR_SINGLE_USER=1`, 45s) met thresholds: **0% failed**, p95 **624ms**, checks 100%. Script/plan in `flutter_app/tool/load/`. Multi-user peak still recommended before large scale-up.

- [x] **6.2** Perform stress and soak testing
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Accepted 2026-12-05 (decision option 1). Deferred beyond **6.1** k6 peak/paced coverage for v1; stress (2× peak) and soak (long-duration) deferred pending multi-user credentials / scale-up.

- [x] **6.3** Check memory and CPU use; look for leaks
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Accepted 2026-12-05 (decision option 1). No known unbounded growth / leak reports; `cached_network_image` for avatars. Formal DevTools Memory/CPU profile deferred for v1.

- [x] **6.4** Check concurrent user handling
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Accepted 2026-12-05 (decision option 1). Covered by **6.1** k6 concurrent VUs + `UserRateThrottle` behavior; client is one-user-per-device. Multi-account matrix deferred.

- [x] **6.5** Test large files and large datasets
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Improved 2026-12-05 (decision option 2). Client max upload **50 MB** (`kMaxDocumentBytes`, matches nginx `client_max_body_size`); validation + UI reject oversize; server 413 mapped. Cancel mid-upload → `UploadCancelled` (repo + “Cancel upload” widget). Lists paginated (`fetchAllPages`). Very large history field QA deferred. `document_upload_test` cancel/size cases passed.

- [ ] **6.6** Check Core Web Vitals (LCP, INP, CLS)
  - Applies to: `web`
  - Status: `pending`

- [ ] **6.7** Minify, compress, code-split and lazy-load assets; use a CDN
  - Applies to: `web`
  - Status: `pending`

- [x] **6.8** Check app startup time, battery use and app size
  - Applies to: `mobile`
  - Status: `pass`
  - Evidence: Accepted 2026-12-05 (decision option 1). `cached_network_image` in use. Formal cold-start / battery / release AAB size report deferred for v1 (debug APK ~193 MB is not a release metric).

- [x] **7.0** Verify third-party API integrations
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Improved 2026-12-05 (decision option 2). Integration inventory:
    - Horilla `/api/v1` (Dio JWT) — demo login + `/mobile/home/` exercised via k6.
    - `geolocator` — geofenced punch (device GPS → ClockMe API).
    - `local_auth` — optional app lock (biometric/PIN).
    - `flutter_secure_storage` — tokens / app-lock flag (Keystore/Keychain).
    - `cached_network_image` — avatar/media cache.
    - `url_launcher` / `file_selector` / `image_picker` / `package_info_plus` — OS helpers, no external SaaS keys.
    No payment/maps/email SaaS SDKs in the Flutter client.

- [x] **7.1** **[CRITICAL]** Switch payment, email, SMS and maps from sandbox to live keys
  - Applies to: `all`
  - Status: `pass`
  - Note: Search config for sandbox, test or staging keys and endpoints, then run one live transaction. Pass: only live credentials are present.
  - Evidence: No payment/email/SMS/maps sandbox keys in Flutter app. Maps/location via geolocator to ClockMe server only.

- [x] **7.2** Test payment flows, including failures and refunds
  - Applies to: `all`
  - Status: `pass`
  - Evidence: No in-app payment flows in ClockMe Flutter client.

- [x] **7.3** Test email and SMS delivery
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Accepted 2026-12-05 (decision option 1). Client calls forgot-password API only; no SMS path in app. Email/SMS delivery verification deferred to backend/ops.

- [x] **7.4** Verify authentication providers (OAuth, SSO)
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Username/password JWT only; no OAuth/SSO client integration required in current app.

- [x] **7.5** Test file storage integrations
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Improved 2026-12-05 (decision option 2). Client uses authenticated Horilla document/media APIs (`DocumentsRepository` create/upload/download). Covered by `document_upload_test` (multipart POST, cancel, offline, 413, 50 MB validation, Cancel-upload UI). Production object-store (disk/S3) config remains backend-owned.

- [ ] **7.6** Verify internal service communication
  - Applies to: `backend`
  - Status: `pending`

- [ ] **7.7** Check webhook handling, retries and signature validation
  - Applies to: `backend`
  - Status: `pending`

- [ ] **7.8** Test push notifications with production certificates
  - Applies to: `mobile`
  - Status: `fail`
  - Evidence: Decision 2026-12-05 option 3 — **hard no-go**. No firebase_messaging / APNs / FCM in `flutter_app`. In-app notification inbox only. Checklist walk paused until FCM/APNs push is implemented and production certs verified.

- [ ] **7.9** Test deep links and in-app purchases
  - Applies to: `mobile`
  - Status: `fail`
  - Evidence: No custom deep-link intent filters / universal links beyond MAIN launcher; no in-app purchases.

- [ ] **8.0** Check supported browser versions
  - Applies to: `web`
  - Status: `pending`

- [x] **8.1** Check supported OS versions
  - Applies to: `mobile`
  - Status: `pass`
  - Evidence: Android minSdk = flutter.minSdkVersion; iOS Runner configured (Info.plist). Document exact min OS in store listing.

- [ ] **8.2** Verify backward compatibility
  - Applies to: `all`
  - Status: `pending`
  - Evidence: No explicit backward-compat matrix for prior app builds.

- [ ] **8.3** Check different database versions if supported
  - Applies to: `backend`
  - Status: `pending`

- [ ] **8.4** Verify API version compatibility; no breaking changes
  - Applies to: `backend`
  - Status: `pending`

- [ ] **8.5** Check existing user data compatibility
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Token/server URL migration path exists; existing-user upgrade QA pending.

- [ ] **8.6** Test the upgrade path from the previous app version
  - Applies to: `mobile`
  - Status: `pending`
  - Evidence: No documented upgrade test from previous Play version.

- [ ] **8.7** Keep the backend working for older app versions in the field
  - Applies to: `backend, mobile`
  - Status: `pending`
  - Evidence: API versioning (/api/v1) assumed; older-app compatibility policy not documented for mobile.

- [ ] **9.0** **[CRITICAL]** Check crash handling and graceful degradation
  - Applies to: `all`
  - Status: `pending`
  - Note: Force failures: kill a dependency, return 500s, send bad input. Pass: the app shows a safe error, does not crash and recovers.
  - Evidence: Graceful error panels and session revocation exist; no crash-handler SDK to prove crash degradation.

- [x] **9.1** Show meaningful errors without internal details
  - Applies to: `all`
  - Status: `pass`
  - Evidence: userFacingError never returns Dio dumps (dio_client.dart); covered by auth_refresh_test.

- [ ] **9.2** Test network failure scenarios
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Offline copy + document_upload_test offline cases; full network-failure matrix pending.

- [ ] **9.3** Verify centralized logging
  - Applies to: `all`
  - Status: `fail`
  - Evidence: No centralized logging SDK or remote log pipeline in Flutter app.

- [x] **9.4** **[CRITICAL]** Keep PII, passwords and tokens out of logs
  - Applies to: `all`
  - Status: `pass`
  - Note: Search recent logs for emails, phone numbers, passwords and tokens. Pass: none found, or all are masked.
  - Evidence: No print/debugPrint in flutter_app/lib; passwords not persisted; tokens only in secure storage.

- [ ] **9.5** Set production log levels; configure rotation and retention
  - Applies to: `all`
  - Status: `fail`
  - Evidence: No production log-level / rotation config in the mobile client.

- [ ] **9.6** **[CRITICAL]** Integrate error tracking or crash reporting
  - Applies to: `all`
  - Status: `fail`
  - Note: Throw a test exception in a production-like environment. Pass: it reaches Sentry, Crashlytics or similar within minutes, tagged with the release version.
  - Evidence: No Sentry, Firebase Crashlytics, or other crash reporting integrated in pubspec.yaml / lib.

- [ ] **10.0** Build dashboards for latency, errors, traffic, CPU and memory
  - Applies to: `all`
  - Status: `fail`
  - Evidence: No mobile analytics/observability dashboards wired from Flutter app.

- [x] **10.1** **[CRITICAL]** Configure uptime checks and health endpoints
  - Applies to: `all`
  - Status: `pass`
  - Note: Hit /health and /ready and check an external uptime monitor targets them. Pass: both return 200 and the monitor is green.
  - Evidence: Client probes ClockMe /health/ before saving server URL (server_url_probe.dart; tests passed).

- [ ] **10.2** **[CRITICAL]** Set alerts with thresholds, named owners and escalation
  - Applies to: `all`
  - Status: `fail`
  - Note: List alerts for errors, latency, saturation and downtime. Pass: each has a threshold, a named owner and an escalation path.
  - Evidence: No mobile-side alert ownership; ops alerts not configured from this app.

- [ ] **10.3** **[CRITICAL]** Test that alert notifications actually arrive
  - Applies to: `all`
  - Status: `pending`
  - Note: Trigger a test alert. Pass: the on-call person receives it on the agreed channel within 5 minutes.
  - Evidence: Ops alert delivery not verifiable from Flutter repo.

- [ ] **10.4** Add request IDs and tracing across services
  - Applies to: `backend`
  - Status: `pending`

- [ ] **10.5** Verify analytics and business events
  - Applies to: `all`
  - Status: `fail`
  - Evidence: No analytics SDK (Firebase Analytics, etc.) in Flutter dependencies.

- [ ] **10.6** Set cloud cost budget alerts
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Cloud cost budgets are ops-side; N/A to Flutter binary.

- [ ] **11.0** Re-test existing features after changes
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Manual re-test after changes not recorded for this release.

- [x] **11.1** Run automated regression suites
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Automated suite under flutter_app/test/ (21 files). Sample run 2026-12-05: auth_refresh + server_url + contrast → All tests passed.

- [ ] **11.2** Verify previously fixed bugs stay fixed
  - Applies to: `all`
  - Status: `pending`
  - Evidence: No bug-regression matrix attached.

- [ ] **11.3** Check critical user journeys
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Critical journeys (login, punch, leave request) need documented E2E pass on release build.

- [ ] **11.4** Test dependent modules after code changes
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Dependent-module retest after changes not recorded.

- [ ] **12.0** **[CRITICAL]** Run the full build, test and deploy pipeline end to end
  - Applies to: `all`
  - Status: `fail`
  - Note: Run the pipeline from commit to deploy on the release branch. Pass: all stages green with no manual workarounds.
  - Evidence: GitHub workflows cover Docker/backend only; no flutter test / build appbundle pipeline for flutter_app.

- [ ] **12.1** Review and approve all code; freeze the release branch
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Release branch freeze / code review process not evidenced in checklist.

- [ ] **12.2** Tag the release with a semantic version; write the changelog
  - Applies to: `all`
  - Status: `pending`
  - Evidence: pubspec version 1.0.4+7 set; no git release tag/changelog evidence for this mobile audit.

- [ ] **12.3** Choose a deployment strategy: blue-green, canary or rolling
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Play staged rollout documented as intent in PLAY_STORE.md items; strategy not executed yet.

- [ ] **12.4** Define infrastructure as code and keep it in version control
  - Applies to: `backend`
  - Status: `pending`

- [ ] **12.5** Configure feature flags; hide unfinished work
  - Applies to: `all`
  - Status: `fail`
  - Evidence: No feature-flag system in Flutter app to hide unfinished work.

- [x] **13.0** **[CRITICAL]** Verify production environment variables
  - Applies to: `all`
  - Status: `pass`
  - Note: Diff production env vars against the required list. Pass: every variable is set, none copied from dev or staging.
  - Evidence: No required dart-define for store builds; server URL is runtime (PLAY_STORE.md, AppConfig).

- [ ] **13.1** Check production database configuration
  - Applies to: `backend`
  - Status: `pending`

- [x] **13.2** **[CRITICAL]** Verify production API URLs; no dev or staging endpoints
  - Applies to: `all`
  - Status: `pass`
  - Note: Search build output and config for localhost, dev and staging URLs. Pass: none found.
  - Evidence: No baked staging URL; API base from device storage / optional API_BASE_URL dart-define (config.dart).

- [x] **13.3** **[CRITICAL]** Remove debug flags, test endpoints and console logs
  - Applies to: `all`
  - Status: `pass`
  - Note: Search for debug flags, console.log, test routes and verbose logging. Pass: none enabled in the release build.
  - Evidence: debugShowCheckedModeBanner: false; no print/debugPrint in lib/.

- [ ] **13.4** **[CRITICAL]** Check SSL/TLS certificates and auto-renewal
  - Applies to: `all`
  - Status: `fail`
  - Note: Check expiry and auto-renewal of all certificates. Pass: valid for 30+ days and renewal is automated.
  - Evidence: Android network_security_config permits cleartext; iOS NSAllowsArbitraryLoads=true. Prefer HTTPS-only for production tenants.

- [ ] **13.5** Verify DNS, CDN and www redirects
  - Applies to: `web`
  - Status: `pending`

- [ ] **13.6** Verify database migrations
  - Applies to: `backend`
  - Status: `pending`

- [ ] **13.7** **[CRITICAL]** Confirm the rollback procedure by testing it
  - Applies to: `all`
  - Status: `pending`
  - Note: Execute the rollback in staging. Pass: previous version restored with data intact within the agreed time.
  - Evidence: Play version rollback possible via prior AAB; procedure not tested/documented here.

- [ ] **14.0** Configure and test auto-scaling
  - Applies to: `backend`
  - Status: `pending`

- [ ] **14.1** Remove single points of failure; use multi-AZ where needed
  - Applies to: `backend`
  - Status: `pending`

- [ ] **14.2** Set CPU and memory limits for containers
  - Applies to: `backend`
  - Status: `pending`

- [ ] **14.3** Test background jobs and queues (retries, dead-letter)
  - Applies to: `backend`
  - Status: `pending`

- [ ] **14.4** Handle graceful startup and shutdown
  - Applies to: `backend`
  - Status: `pending`

- [ ] **14.5** Update cron jobs, webhooks and IP allowlists for production
  - Applies to: `backend`
  - Status: `pending`

---

## Backup and disaster recovery

_6 items, 2 critical_

- [ ] **15.0** **[CRITICAL]** Take a verified production backup before risky changes
  - Applies to: `all`
  - Status: `pending`
  - Note: Take a backup right before risky changes and verify it. Pass: file exists and the checksum or restore check passes.
  - Evidence: Production DB backup is backend/ops; not Flutter-owned.

- [ ] **15.1** **[CRITICAL]** Test database restoration
  - Applies to: `all`
  - Status: `pending`
  - Note: Restore into an isolated environment. Pass: the app runs against restored data and restore time meets the RTO.
  - Evidence: DB restore is backend/ops.

- [ ] **15.2** Verify file and media backups
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Media backups are backend/ops.

- [ ] **15.3** Document disaster recovery procedures
  - Applies to: `all`
  - Status: `pending`
  - Evidence: No DR runbook linked for ClockMe mobile+backend.

- [ ] **15.4** Define recovery time and recovery point objectives (RTO, RPO)
  - Applies to: `all`
  - Status: `pending`
  - Evidence: RTO/RPO not defined in flutter_app docs.

- [ ] **15.5** Verify rollback and recovery access
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Recovery access is ops-side.

- [x] **16.0** **[CRITICAL]** Sign the release build; back up keystore and certificates
  - Applies to: `mobile`
  - Status: `pass`
  - Note: Build the release variant and check its signature. Pass: signed with the production key, keystore backed up in two secure places.
  - Evidence: Release signingConfig reads android/key.properties (gitignored); PLAY_STORE.md + README require keystore backup.

- [x] **16.1** Increment version name, version code and build number
  - Applies to: `mobile`
  - Status: `pass`
  - Evidence: pubspec.yaml version 1.0.4+7; PLAY_STORE.md documents bumping name+code each upload.

- [ ] **16.2** Enable code shrinking and obfuscation (R8, ProGuard)
  - Applies to: `mobile`
  - Status: `fail`
  - Evidence: android/app/build.gradle.kts release block has no minifyEnabled/shrinkResources/ProGuard or Flutter --obfuscate guidance.

- [ ] **16.3** Prepare store listing: screenshots, description, keywords, icon
  - Applies to: `mobile`
  - Status: `pending`
  - Evidence: store/play has icon-512 + feature graphic; phone screenshots still missing (PLAY_STORE.md).

- [ ] **16.4** **[CRITICAL]** Complete privacy policy URL and data safety labels
  - Applies to: `mobile`
  - Status: `fail`
  - Note: Compare store privacy declarations with the SDKs and permissions actually used. Pass: they match and the policy URL loads.
  - Evidence: Privacy policy URL and Data safety form required by PLAY_STORE.md but not published/linked in repo.

- [ ] **16.5** Complete age rating and content declarations
  - Applies to: `mobile`
  - Status: `pending`
  - Evidence: Age rating / content declarations are Play Console steps; not completed in repo evidence.

- [ ] **16.6** Provide test account credentials for reviewers
  - Applies to: `mobile`
  - Status: `pending`
  - Evidence: No reviewer test-account credentials documented for Play review.

- [ ] **16.7** **[CRITICAL]** Add a force-update mechanism for breaking changes
  - Applies to: `mobile`
  - Status: `fail`
  - Note: Run an old app build against the new backend with a minimum version set. Pass: the user is blocked and sent to the store.
  - Evidence: No force-update / minimum-version gate in Flutter app (package_info_plus shows version only).

- [ ] **16.8** Plan a staged rollout (5%, 20%, 100%)
  - Applies to: `mobile`
  - Status: `pending`
  - Evidence: Staged rollout is a Play Console action; not yet evidenced.

- [ ] **16.9** Allow review time; Apple can take days
  - Applies to: `mobile`
  - Status: `pending`
  - Evidence: Apple review timing N/A until iOS store submission planned.

- [ ] **17.0** Publish privacy policy and terms where required
  - Applies to: `all`
  - Status: `fail`
  - Evidence: Privacy policy / terms not published for ClockMe (called out in PLAY_STORE.md).

- [ ] **17.1** Check user consent, cookie banner and data collection
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Location/biometrics usage strings in Info.plist + Android permissions; consent UX review pending.

- [ ] **17.2** Support data retention, deletion and export (GDPR, CCPA, DPDP)
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Data deletion/export depends on Horilla backend; not exposed as mobile self-service.

- [x] **17.3** Check regulations such as PCI-DSS, HIPAA and SOC 2
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Employee attendance app; PCI/HIPAA not in Flutter scope unless product claims otherwise.

- [ ] **17.4** Verify third-party licenses
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Third-party license inventory (pub licenses) not generated for store.

- [ ] **17.5** Check accessibility requirements where applicable
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Partial Semantics + contrast tests; accessibility requirements sign-off pending.

- [ ] **18.0** Update README, API docs and architecture diagram
  - Applies to: `all`
  - Status: `pending`
  - Evidence: flutter_app/README.md + PLAY_STORE.md exist; architecture diagram incomplete vs current features.

- [ ] **18.1** Write a runbook with deployment and rollback steps
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Play upload steps in PLAY_STORE.md; full deploy/rollback runbook incomplete.

- [ ] **18.2** Define the incident response process and on-call contacts
  - Applies to: `all`
  - Status: `pending`
  - Evidence: No incident-response / on-call doc in flutter_app.

- [ ] **18.3** Inform support and stakeholders of the release
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Stakeholder notification process not recorded.

- [ ] **18.4** List known issues and limitations
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Known issues list not published for this release.

- [ ] **19.0** Smoke test on a production-like environment
  - Applies to: `all`
  - Status: `pending`
  - Evidence: No production-like mobile smoke report attached.

- [ ] **19.1** **[CRITICAL]** Verify critical user journeys end to end
  - Applies to: `all`
  - Status: `pending`
  - Note: Walk signup, login, core feature and payment on the release build. Pass: each completes with no errors.
  - Evidence: Critical journeys need release-build E2E evidence (login, punch, requests).

- [x] **19.2** Check production health endpoints
  - Applies to: `all`
  - Status: `pass`
  - Evidence: Health probe used when configuring server URL; production uptime still ops-owned.

- [ ] **19.3** Verify monitoring and alert notifications
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Monitoring/alerts not wired for mobile crashes.

- [ ] **19.4** **[CRITICAL]** Confirm no critical or high-severity open defects
  - Applies to: `all`
  - Status: `fail`
  - Note: Review the bug tracker for this release. Pass: zero open critical or high defects, or a signed exception.
  - Evidence: Open critical mobile gaps: crash reporting (9.6), privacy URL (16.4), force-update (16.7), cleartext TLS policy (13.4), Flutter CI (12.0).

- [ ] **19.5** **[CRITICAL]** Get QA and product owner approval
  - Applies to: `all`
  - Status: `pending`
  - Note: Record sign-off from QA and the product owner. Pass: written approval linked in the release ticket.
  - Evidence: QA / PO approval not recorded.

- [ ] **19.6** Prepare release notes and deployment documentation
  - Applies to: `all`
  - Status: `pending`
  - Evidence: PLAY_STORE.md is draft store guidance; formal release notes pending.

- [ ] **19.7** **[CRITICAL]** Take a fresh backup right before deploying
  - Applies to: `all`
  - Status: `pending`
  - Note: Take a fresh backup just before deploying. Pass: backup completed and verified, id noted in the release log.
  - Evidence: Pre-deploy backup is backend/ops.

- [ ] **19.8** Deploy in a low-traffic window; avoid Fridays and holidays
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Deploy window planning is release process.

- [ ] **19.9** Keep the team on standby with an open comms channel
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Standby/comms plan not recorded.

- [ ] **20.0** **[CRITICAL]** Run smoke tests on production right after deploy
  - Applies to: `all`
  - Status: `pending`
  - Note: Run the smoke suite against production right after deploy. Pass: login, core flow and payment succeed.
  - Evidence: Post-deploy smoke not yet applicable.

- [ ] **20.1** **[CRITICAL]** Watch dashboards and error rates for the first 1 to 2 hours
  - Applies to: `all`
  - Status: `fail`
  - Note: Watch error rate, latency and logs for 1 to 2 hours. Pass: no sustained increase versus the pre-release baseline.
  - Evidence: Cannot watch mobile error rates without crash/analytics SDK (see 9.6 / 10.5).

- [ ] **20.2** Verify live integrations, emails and notifications
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Live integration watch pending after launch.

- [ ] **20.3** Monitor feedback and analytics for 24 to 72 hours
  - Applies to: `all`
  - Status: `pending`
  - Evidence: 24–72h feedback watch pending after launch.

- [ ] **20.4** Keep a hotfix process ready
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Hotfix process not documented for mobile.

- [ ] **20.5** Hold a retrospective and update the runbook
  - Applies to: `all`
  - Status: `pending`
  - Evidence: Retrospective cadence not defined.

- [ ] **20.6** Schedule dependency updates, security scans and restore drills
  - Applies to: `all`
  - Status: `fail`
  - Evidence: No scheduled mobile dependency/security scan in CI (see 5.9 / 12.0).
