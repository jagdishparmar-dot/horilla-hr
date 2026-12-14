# Blink Liveness Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans or implement inline with TDD.

**Goal:** Strengthen the ClockMe punch face gate with an on-device blink challenge after face presence.

**Architecture:** Add a pure `BlinkLiveness` state machine (open → closed → open) using ML Kit eye-open probabilities; wire it into `FacePresenceGate` after the existing presence counter; keep soft skip on camera failure.

**Tech Stack:** Flutter, `google_mlkit_face_detection` (classification enabled), existing `camera` stream

## Global Constraints

- `flutter_app` only; no server/admin changes
- Soft skip only when camera denied/unavailable
- No identity matching; no punch photo upload

---

### Task 1: BlinkLiveness pure logic + tests

**Files:**
- Modify: `flutter_app/lib/features/facedetection/face_presence_logic.dart`
- Modify: `flutter_app/test/features/facedetection/face_presence_logic_test.dart`

**Interfaces:**
- Produces: `enum BlinkPhase { needFaceOpen, needBlinkClosed, needBlinkOpen, complete }`
- Produces: `class BlinkLiveness` with `BlinkPhase get phase`, `String get prompt`, `bool record({required double? leftEyeOpen, required double? rightEyeOpen})` — returns true when complete; ignores null scores (does not advance)

- [ ] Write failing tests for open→closed→open, reset on lost eyes, null scores ignored
- [ ] Implement `BlinkLiveness` + thresholds
- [ ] Run `dart test test/features/facedetection/face_presence_logic_test.dart`

### Task 2: Wire FacePresenceGate

**Files:**
- Modify: `flutter_app/lib/features/facedetection/face_presence_gate.dart`

- [ ] Enable `enableClassification: true` on `FaceDetectorOptions`
- [ ] After presence confirms, run blink challenge; show `blink.prompt`; pop true when complete
- [ ] Keep soft skip on denied/unavailable

### Task 3: Verify

- [ ] Run face presence logic tests
- [ ] Manual: company face detection on → punch → face → blink → punch proceeds
