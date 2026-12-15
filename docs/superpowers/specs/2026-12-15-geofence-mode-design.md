# Geofence mode: Off / Record only / Enforce

**Date:** 2026-12-15  
**Status:** Approved  
**Goal:** Capture punch lat/lng (and address) without always blocking outside the radius.

## Mode

On `GeoFencing` (company default) and `GeoLocation` (named sites):

| Mode | Capture lat/lng | Block if outside radius |
|------|-----------------|-------------------------|
| `off` | No (for this fence/site) | No |
| `record` | Yes | No |
| `enforce` | Yes | Yes |

## Migration

- `start=True` → `mode=record` (behavior change: stops blocking until admin chooses Enforce)
- `start=False` → `mode=off`
- Keep `start` as a compatibility property: `start == (mode != off)` for readers that still check `start`

## Runtime

- Mobile/API “location required” / capture when any reaching fence or location is `record` or `enforce`
- Server denial only when an applicable **enforce** site/fence fails the radius check
- `record` sites still match for `work_site` labeling when inside radius; punches outside still allowed

## Admin

Replace Enable checkbox with a mode select (Off / Record only / Enforce) on default fence and named location forms.
