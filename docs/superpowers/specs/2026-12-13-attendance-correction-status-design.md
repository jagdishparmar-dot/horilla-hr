# Attendance correction status & duplicate prevention

Date: 2026-12-13

## Goal

Show clear correction-request status on the Attendance screen, open existing request details when a request already exists, and prevent duplicate pending submissions — Flutter-only against today’s Horilla attendance flags.

## Decisions

| Topic | Choice |
|-------|--------|
| Status source | Existing `is_validate_request` / `is_validate_request_approved` on `/attendance/my-attendance/` |
| Backend status history | Out of scope (no new model fields) |
| Rejected / cancelled | Flags cleared → treat as no request; user may submit again |
| Expired | Out of scope (API has no expired concept) |
| Pending actions | View details + cancel/withdraw |
| Approved actions | Soft block: view details + explicit “Request another correction” |
| Architecture | Enrich day models + route by status; reuse Requests detail/cancel |

## Status model

```dart
enum AttendanceCorrectionStatus { none, pending, approved }
```

Derivation:

- `pending` when `is_validate_request && !is_validate_request_approved`
- `approved` when `is_validate_request_approved && !is_validate_request`
- otherwise `none`

Unknown / contradictory flag combinations map to the safer UI: if `is_validate_request` is true, treat as `pending`.

## UX flow

### List / calendar

- Non–day-off rows show an accessible chip for `pending` (amber) or `approved` (green), using existing `RequestStatus` colors.
- Chip has a semantic label (e.g. “Correction pending”).
- Hint under the activity log mentions opening an existing request.

### Tap routing

| Day state | Navigation |
|-----------|------------|
| day-off | No-op |
| `none` | `AttendanceCorrectionScreen(initialDate: day.date)` |
| `pending` | Request details sheet built from day + record extras; cancel available |
| `approved` | Request details sheet; primary extra action “Request another correction” → form |

### Correction form

- Single-flight submit (`_submitting`); ignore re-entrancy.
- Before submit: re-fetch that date; if pending, abort, show message, open details instead of creating a duplicate.
- If navigated while pending (deep path): show read-only notice + link to details instead of the editable form footer.
- On success: `invalidateAttendance`, `invalidateRequests`, `invalidate(mobileHomeProvider)`, pop `true`.
- Offline / API errors: existing `userFacingError` + SnackBar; keep form state.

### Detail content (attendance-sourced)

Show when available from my-attendance / request payload:

- Status, attendance date, requested (or current) clock in/out window
- Reason (`request_description`) when still pending
- Note that reviewer comments are not available for attendance corrections on this API (reject clears description); do not invent fields

Timestamps: use attendance date; do not invent created/updated if API does not return them on the day payload.

## Data / repository

### `AttendanceRecord`

Expose:

- `isValidateRequest`
- `isValidateRequestApproved`
- `requestDescription`
- Derived `correctionStatus`

Keep `isRequestPending` as `correctionStatus == pending` for compatibility.

### `AttendanceDay`

Add `correctionStatus` (and optionally keep `isRequestPending` in sync). Pass through mapper from record. Placeholders stay `none`.

### Submit path

`submitAttendanceCorrection` stays on `AttendanceRepository`. Add a small preflight helper (repository or screen):

`Future<AttendanceCorrectionStatus> correctionStatusForDate(DateTime date)`

used before submit and when opening the form with a locked date.

Duplicate prevention layers:

1. UI: do not open form for pending; chip + details instead  
2. Form: block submit while `_submitting` or status pending  
3. Preflight fetch before POST/PUT  
4. Server already updates the same attendance row on PUT; POST when a row exists returns 400 — surface that error clearly

## State management

- No new global store required; derive status on mapped days from existing `attendanceRangeProvider`.
- After cancel from details opened via Attendance: invalidate attendance + requests + home so chips refresh.
- After submit: same invalidation (already partially done).

## UI components

- Small `_CorrectionStatusChip` (or shared pill) in activity rows and calendar day detail CTA area.
- `_openCorrection` becomes status-aware router.
- Prefer extending `showRequestDetailsSheet` with an optional `onRequestAnother` / attendance-friendly actions rather than a brand-new screen.
- Build `LeaveRequestItem` for attendance from day + record (`source: attendance`, mapped status, durationOverride from times, reason from description).

## Edge cases

| Case | Behavior |
|------|----------|
| Stale pending after manager approve | Refresh / next fetch shows approved; submit preflight catches pending→gone |
| Multi-device duplicate submit | Preflight + server PUT updates same row; second device refresh shows pending |
| Missing attendance row | Form create path (POST); status `none` |
| Day-off | No correction entry |
| Rapid taps | `_submitting` / navigation debounce |
| Offline | Error state via existing parser |

## Testing

- Unit: status derivation; mapper copies status onto `AttendanceDay`
- Unit: submit preflight / duplicate guard logic
- Widget: list chip visibility; tap opens form vs details by status
- Widget/integration: form refuses submit when pending; cancel invalidates

## Out of scope

- Django model / serializer changes for status history  
- Expired correction windows  
- Persisted rejected/cancelled chips  
- Reviewer comment threads for attendance  
