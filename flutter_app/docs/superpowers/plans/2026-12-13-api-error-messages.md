# User-Friendly API Error Messages Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Users always see concise, polite, human-readable API errors via a centralized parser — no technical keys, raw JSON, status codes, or stacks.

**Architecture:** Extract parsing into `lib/core/api/api_error_parser.dart`; re-export from `dio_client.dart`; audit call sites; add focused unit tests.

**Tech Stack:** Flutter, Dio, package:test / flutter_test

## Global Constraints

- Strip technical keys only; do not rewrite backend sentence wording.
- Field errors: humanized label + message; `non_field_errors`: message only.
- Preserve existing snackbar / ErrorPanel / banner UI styling.
- Never leak tokens, stacks, status codes, or raw JSON.

---

## File map

| File | Role |
|---|---|
| `lib/core/api/api_error_parser.dart` | Parser + `messageFromDio` / `userFacingError` / `throwApi` |
| `lib/core/api/dio_client.dart` | Remove inlined parsers; re-export public helpers |
| `lib/core/api/api_exception.dart` | Unchanged |
| `test/core/api/api_error_parser_test.dart` | New coverage |
| `test/auth_refresh_test.dart` | Adjust expectations if 404/fallback copy changes |
| Feature screens/repos | Spot-fix only if they bypass helpers |

---

### Task 1: Failing tests for parser

**Files:**
- Create: `test/core/api/api_error_parser_test.dart`

- [x] Write tests for `non_field_errors`, `detail`, field errors, nested errors, 400/401/403/404/500, offline, sensitivity
- [x] Run tests — confirm RED (module missing or old behavior with key prefixes)
- [x] Commit (only if user asked)

### Task 2: Implement `api_error_parser.dart`

**Files:**
- Create: `lib/core/api/api_error_parser.dart`
- Modify: `lib/core/api/dio_client.dart` (delete old helpers; export new ones)

- [x] Implement body parser + Dio/userFacing/throwApi
- [x] Re-export from `dio_client.dart`
- [x] Run parser + auth_refresh tests — GREEN

### Task 3: Call-site audit

**Files:** screens/repos that catch errors without `userFacingError` / `messageFromDio` / `cleanError` / `throwApi`

- [x] Grep for raw `e.toString()`, unparsed `response.data`, SnackBars with exception text
- [x] Route remaining paths through helpers
- [x] Run relevant tests — GREEN

### Task 4: Verify

- [x] `flutter test test/core/api/api_error_parser_test.dart test/auth_refresh_test.dart`
- [x] Confirm leave/non_field example no longer shows `non_field_errors:`
