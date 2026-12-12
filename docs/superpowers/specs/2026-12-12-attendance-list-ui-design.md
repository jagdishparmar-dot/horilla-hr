# Attendance list UI — Horilla activity-log style

Date: 2026-12-12

## Goal
UI-only restyle of ClockMe Attendance Summary list and Shift tab list to match Horilla mobile activity rows. Keep existing day data, period nav, calendar toggle, and correction taps.

## Layout
- Single white card with hairline dividers between rows
- Row: day number + EEE | primary mono line + muted secondary | trailing worked/status
- Summary: in-out range primary; shift/empty detail secondary; worked trailing
- Shift: shift name (or day-off) primary; timing secondary; worked trailing
- Tip under Summary list: tap a day to request a correction

## Out of scope
Hour-account counters, week chart, calendar pane, providers/data changes
