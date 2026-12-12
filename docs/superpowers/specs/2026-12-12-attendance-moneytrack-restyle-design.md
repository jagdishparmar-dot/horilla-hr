# Attendance MoneyTrack restyle

Date: 2026-12-12  
Status: Approved for implementation

## Goal

Restyle the ClockMe Attendance screen (Summary + Shift tabs) to match the
MoneyTrack UI template visual language, without changing data, tabs, or flows.

## Decisions

- **Styling:** Full MoneyTrack look on Attendance only (blues, soft canvas, white
  cards, pill toggles). Home and other tabs stay on the current ClockMe palette.
- **Structure:** Restyle only. Same Summary (calendar/list, week strip, day
  detail, month stats) and Shift (roster list) content.
- **Typography:** Inter (already bundled) in the Plus Jakarta role from MoneyTrack.
- **Status colors:** Keep present/late/absent semantics; retune fills for the
  blue-gray canvas.

## Theme tokens (Attendance island)

| Token | Value |
|---|---|
| Canvas | `#F0F2FA` |
| Card / surface | `#FFFFFF` |
| Primary | `#1B4FD8` |
| Primary container | `#DDE5FF` |
| Text primary | `#0F172A` |
| Text muted | `#64748B` |
| Card radius | ~20 |
| Pill track radius | 100 (fully rounded) |

## Out of scope

- Home / punch redesign, API changes, new charts or metric grids, app-wide rebrand.
