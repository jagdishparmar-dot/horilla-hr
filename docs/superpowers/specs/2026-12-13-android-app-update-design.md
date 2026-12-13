# Android app update reminder (soft + force)

Date: 2026-12-13

## Goal

Remind Android users to update from Play Store when outdated: soft optional updates via Play In-App Updates, force block when below a server `min_version`.

## Decisions

| Topic | Choice |
|-------|--------|
| Soft + force | Both |
| Source | Hybrid: Play IAU (soft) + Horilla `min_version` (force) |
| Platforms v1 | Android only |
| Config | `GET /mobile/app-config/` backed by env vars |
| Architecture | Startup gate + Play flexible update |

## API

`GET /mobile/app-config/` — AllowAny (works after server URL is set).

```json
{
  "android": {
    "min_version": "1.0.5",
    "latest_version": "1.0.6",
    "store_url": "https://play.google.com/store/apps/details?id=com.codefest.clockme"
  }
}
```

Env:

- `CLOCKME_ANDROID_MIN_VERSION` — empty disables force
- `CLOCKME_ANDROID_LATEST_VERSION` — optional
- `CLOCKME_ANDROID_STORE_URL` — optional; default Play URL for `com.codefest.clockme`

## App flow

1. After server base URL known → fetch config (fail open on network error).
2. Compare `PackageInfo.version` with semver to `min_version`.
3. If below min → blocking dialog → Update opens store; not dismissible.
4. Else if Play flexible update available → soft prompt; Later snoozes (session or 24h).
5. Non-Android: no-op.

## Out of scope

iOS prompts, admin UI for versions, immediate (blocking) Play IAU path.
