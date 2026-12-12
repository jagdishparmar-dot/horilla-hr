# Face detection & enrolment (ClockMe) — Design

**Date:** 2026-12-12  
**Status:** Approved for implementation  
**Approach:** Port horilla-hr-mobile (`camera` + ML Kit).

## Decisions

- Full parity: enrolment + punch presence gate
- Entry: More → Face enrolment (when `face_detection` login flag is on)
- Punch: client-only “face in frame” (6 consecutive frames); skip if camera fails
- No identity matching; no punch photo upload; enrolment not required to punch

## Architecture

- `AuthSession.faceDetectionEnabled` (+ optional image URL) from login, persisted
- `features/facedetection/`: repository, enrolment screen, presence gate + pure logic helpers
- Enrolment: `POST {mediaOrigin}/api/facedetection/setup/` multipart `image`
- Home `_onPunch` → gate when flag on → then existing `togglePunch`
