# User-Friendly API Error Messages — Design

**Date:** 2026-12-13  
**Status:** Approved for implementation  
**Approach:** Centralized `ApiErrorParser` module; strip technical keys; keep server wording; humanize field labels.

## Decisions

- **Message rewriting:** Strip technical keys only. Do not rewrite backend sentence wording.
- **Field errors:** Show `Humanized field: message` (e.g. `start_date` → `Start date: This field is required.`).
- **`non_field_errors`:** Show the message text only (no key prefix).
- **UI:** Keep existing snackbar / `ErrorPanel` / banner styling; continue using `userFacingError` / `messageFromDio` / `cleanError` / `throwApi`.

## Architecture

New module: `lib/core/api/api_error_parser.dart`

- `parseApiErrorBody(Object? data)` — DRF/Django body walker
- `messageFromDio(DioException)` — body + HTTP/network fallbacks
- `userFacingError(Object)` — Dio / ApiException / generic sanitization
- `throwApi(DioException)` — wraps as `ApiException`

`dio_client.dart` re-exports these so existing imports keep working.

## Parsing priority

1. Top-level `detail` / `error` / `message` (string or list)
2. `non_field_errors` → messages only
3. Other map keys → humanized label + message
4. Nested maps/lists → flatten the same way
5. Else HTTP/network fallbacks

## HTTP / network fallbacks

| Condition | Message |
|---|---|
| Offline / timeout | Cannot reach the server. Check your connection and try again. |
| 401 on login | Those credentials were not accepted. |
| 401 otherwise | Your session expired. Please sign in again. |
| 403 | You don't have permission to do that. |
| 404 | We couldn't find what you requested. |
| 429 | Too many attempts. Wait a moment and try again. |
| 5xx / unknown | Something went wrong. Please try again. |

Never show: technical keys, raw JSON, status codes, stack traces, tokens/JWTs.

## Call-site audit

Spot-fix any path that bypasses the helpers and still surfaces raw Dio/`toString()`. No UI redesign.

## Testing

Dedicated `test/core/api/api_error_parser_test.dart` covering common body shapes and HTTP 400/401/403/404/500; keep existing auth-refresh sanitization tests green.

## Out of scope

Rewriting backend copy into second-person phrases; new toast system; per-feature mappers.
