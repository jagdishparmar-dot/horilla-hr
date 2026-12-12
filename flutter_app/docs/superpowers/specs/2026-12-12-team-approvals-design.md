# Team & Approvals (ClockMe) — Design

**Date:** 2026-12-12  
**Status:** Approved for implementation  
**Approach:** Rebuild in flutter_app patterns; reuse horilla-hr-mobile screen structure + API maps.

## Decisions

- Entry: **More → My Team** (managers only). No new bottom tab.
- Scope: full parity — Team today (stats, members, leave clash) + Approvals inbox (approve/reject + undo) + Directory shortcut.
- Style: ClockMe (`MorePage`, home/more tokens). Layout/copy from mobile Team/Approvals.
- No Horilla-1 compat layer in v1. No Home approvals band in v1.

## Architecture

- `AuthSession` + persisted snapshot includes `Capabilities` from login `capabilities`.
- Cold start restores session from secure storage (tokens alone are not enough for `isManager` / `employeeId`).
- `features/team/` — models, repository, providers, `TeamScreen`.
- `features/approvals/` — models, repository, controller (undo window), `ApprovalsScreen`.
- Gate: `capabilities.isManager` (`role` is `manager` or `hrexec`).

## APIs

**Team:** work-information (direct reports) + employee list names + attendance today + leave week (approved).

**Approvals inbox:** leave requested / cancel_requested, allocation, attendance-request, shift, work-type, reimbursement (exclude self).

**Decide:** same PUT/POST paths and slash quirks as mobile; body `error` / `status: failed` treated as failure; 401 on decide → permission message (not forced “session expired” UX when possible).

## Out of scope (v1)

Home deep links, compat mode, HR desk UI, `mobile/team/` aggregate, permission-flag button hiding.
