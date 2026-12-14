# On-device blink liveness (ClockMe) — Design

**Date:** 2026-12-14  
**Status:** Approved  
**App:** `flutter_app` only

## Decisions

- Presence + blink challenge (not identity matching)
- Soft skip only when camera denied/unavailable (unchanged)
- No punch selfie / audit upload
- No server, API, or admin settings changes
- Enrolment photo unused at punch time

## Flow

1. Face in frame for consecutive frames (existing presence counter)
2. Prompt “Blink once”
3. ML Kit eye-open scores: open → closed → open
4. Confirm → pop `true` and continue punch; cancel → `false`

## Architecture

- Pure state machine in `face_presence_logic.dart` (`BlinkLiveness`) — unit tested
- `FacePresenceGate` enables ML Kit classification, drives prompts from phase
- Soft skip UI unchanged on denied/unavailable

## Out of scope

- Server-side match, head-turn challenges, admin skip policy, audit photos
