# Attendance MoneyTrack polish (Summary)

Date: 2026-12-12  
Status: Approved for implementation

## Goal

Polish Attendance **Summary** (calendar + list) toward MoneyTrack visuals
without restructuring shell, providers, or Shift.

## Decisions

- Approach 1: polish in place (not a full reshape).
- Keep calendar view; list toggle remains; calendar stays default.
- List day rows move closer to MoneyTrack transaction items.
- Shift tab deferred to a follow-up.

## In scope

- Period nav chrome
- Shorter hero / metric tiles
- Calendar grid, legend, selected-day card polish
- `_AttendanceDayCard` → transaction-style row (icon, title/subtitle, trailing)

## Out of scope

Shift tab, API/providers, new views, header/shell restructure, removing list mode.
