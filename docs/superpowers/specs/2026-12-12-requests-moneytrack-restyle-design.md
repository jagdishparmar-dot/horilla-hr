# Requests MoneyTrack restyle

Date: 2026-12-12  
Status: Approved for implementation

## Goal

Reshape and restyle all of `features/requests/` to MoneyTrack visual language,
matching Home and Attendance.

## Decisions

- Full MoneyTrack styling (Home tokens: blues, Inter, `#F0F2FA` canvas).
- Layout reshape on the main list (History-style title, chips, transaction rows).
- Scope C: list, sheets, and all form screens via shared `request_form_widgets`.

## Out of scope

API changes, new request kinds, shell bottom nav.
