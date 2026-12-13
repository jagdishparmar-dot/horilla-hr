# Attendance Correction Status Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show pending/approved correction status on Attendance days, open details instead of duplicate forms, and harden submit against races.

**Architecture:** Derive `AttendanceCorrectionStatus` from existing my-attendance flags; route taps by status; reuse Requests detail/cancel; preflight fetch before submit.

**Tech Stack:** Flutter, Riverpod, existing attendance/requests feature modules, `flutter_test`.

## Global Constraints

- Flutter-only; no Django status-history model changes.
- No expired / rejected / cancelled chips.
- Pending → details + cancel; approved → details + “Request another correction”.
- Match Attendance / Requests design tokens (`AttendancePalette`, `RequestStatus` colors).
- Do not commit unless the user asks.

---

### Task 1: Correction status on models + mapper

**Files:**
- Modify: `flutter_app/lib/features/attendance/models.dart`
- Modify: `flutter_app/lib/features/attendance/attendance_repository.dart` (`AttendanceRecord`)
- Modify: `flutter_app/lib/features/attendance/attendance_mapper.dart`
- Test: `flutter_app/test/attendance_correction_status_test.dart`

**Interfaces:**
- Produces: `enum AttendanceCorrectionStatus { none, pending, approved }`
- Produces: `AttendanceCorrectionStatus attendanceCorrectionStatus({required bool isValidateRequest, required bool isValidateRequestApproved})`
- Produces: `AttendanceRecord.correctionStatus`, `requestDescription`
- Produces: `AttendanceDay.correctionStatus` (keep `isRequestPending == status == pending`)

- [ ] **Step 1: Write failing unit tests for status derivation and record parsing**

- [ ] **Step 2: Implement enum, helper, record fields, day field, mapper wiring**

- [ ] **Step 3: Run `dart test test/attendance_correction_status_test.dart` — expect PASS**

---

### Task 2: Repository preflight + LeaveRequestItem builder

**Files:**
- Modify: `flutter_app/lib/features/attendance/attendance_repository.dart`
- Create or modify helper near requests: builder from `AttendanceDay`/`AttendanceRecord` → `LeaveRequestItem`
- Test: extend `attendance_correction_status_test.dart` or add `attendance_correction_item_test.dart`

**Interfaces:**
- Produces: `Future<AttendanceCorrectionStatus> correctionStatusForDate(DateTime date)`
- Produces: `LeaveRequestItem attendanceCorrectionItemFrom({required AttendanceDay day, AttendanceRecord? record})`

- [ ] **Step 1: Tests for pending/approved/none preflight mapping and item builder**

- [ ] **Step 2: Implement repository method + item builder**

- [ ] **Step 3: Run tests — expect PASS**

---

### Task 3: Attendance UI chips + status-aware navigation

**Files:**
- Modify: `flutter_app/lib/features/attendance/attendance_screen.dart`
- Modify: `flutter_app/lib/features/requests/request_details_sheet.dart` (optional `onRequestAnother`)
- Test: `flutter_app/test/attendance_correction_navigation_test.dart`

**Interfaces:**
- Consumes: `AttendanceDay.correctionStatus`
- Produces: status chip on activity rows; `_openDayCorrection` router

- [ ] **Step 1: Widget tests for chip + tap routing (none→form, pending→details)**

- [ ] **Step 2: Implement chip, router, calendar CTA, hint copy, details action**

- [ ] **Step 3: Run widget tests — expect PASS**

---

### Task 4: Correction form guards + refresh

**Files:**
- Modify: `flutter_app/lib/features/requests/attendance_correction_screen.dart`
- Test: form guard unit/widget coverage in `attendance_correction_form_test.dart`

**Interfaces:**
- Consumes: `correctionStatusForDate`, invalidate helpers

- [ ] **Step 1: Tests — pending blocks submit; submitting is single-flight**

- [ ] **Step 2: Load status with day; replace form when pending; preflight on submit**

- [ ] **Step 3: Run tests — expect PASS**

---

### Task 5: Summary of changes + verify suite

- [ ] **Step 1: Run focused attendance/request tests**

- [ ] **Step 2: Write modified-files summary for the user**
