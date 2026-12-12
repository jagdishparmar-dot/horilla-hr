# ClockMe check-in/out card — Horilla layout (ClockMe blue)

Date: 2026-12-12

## Goal
Restyle the home `_AttendanceCard` to match Horilla mobile `PunchCard` layout while keeping ClockMe blue brand and existing punch flow.

## Layout
1. Dark ink hero (#1C1C1C, ~28 radius, soft shadow).
2. Top: uppercase date (mono) + geo pill when geofence enabled.
3. Middle: left = state label + live HH:MM:SS + subline; right = 112pt ring progress button (Check in = blue fill, Check out = white fill). Tap opens PunchScreen.
4. Bottom tiles: First in / Break / Overtime.
5. Keep Today's punches + fence line below the hero when present.

## Out of scope
Horilla cinnabar red, AppText token port, punch confirm screen changes.
