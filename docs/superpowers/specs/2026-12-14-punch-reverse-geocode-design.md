# Punch reverse geocode → attendance address

**Date:** 2026-12-14  
**Status:** Approved (Approach 1)  
**Goal:** Store and show a human-readable address for check-in/out in attendance.

## Decisions

- Server-side reverse geocode on punch: **Ola Maps** when `OLA_MAPS_API_KEY` is set, else **Nominatim** (`geopy`); Ola soft-fails → Nominatim
- Geocode **on punch only** (no deploy backfill; optional local script only)
- Display: **prefer address, fall back to coords**, else `"—"`
- Soft-fail: if providers fail, still save lat/lng; address stays empty
- Never commit API keys; use env `OLA_MAPS_API_KEY`

## Data

On `AttendanceActivity` (and historical twin if present):

- `clock_in_address` — `TextField`, null/blank
- `clock_out_address` — `TextField`, null/blank

## Flow

1. Punch provides lat/lng (existing).
2. `reverse_geocode_address(lat, lng)` → address string or `None`.
3. Clock-in/out persist address with coordinates.
4. `clock_in_coordinates()` / `clock_out_coordinates()` return address if set, else formatted coords.

## Out of scope

- Mobile UI address label
- Backfill of historical punches
- Google / on-device geocoding
