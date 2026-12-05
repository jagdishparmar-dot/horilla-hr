# ClockMe login soft-light redesign

**Status:** Approved for implementation  
**App:** `flutter_app` (ClockMe employee)  
**Scope:** Login screen only (forgot password / server URL later)

## Goals

- Stronger branded first impression without changing auth fields or flow.
- Soft light atmosphere: pale blue wash, airy, calm.
- Keep title **Sign in to ClockMe**; give the logo mark more presence and breathing room.

## Non-goals

- New auth features, dark mode, or redesign of post-login shells.
- Changing username/password validation or API behavior.

## Visual design

- **Canvas:** Soft vertical pale-blue wash (near-white → light blue tint), not solid `#2F6BFF`.
- **Brand mark:** Larger logo plate (~88–96) with extra vertical space above the title.
- **Copy:** Keep “Sign in to ClockMe” + tagline “Check in. Check out. Stay on time.”
- **Server pill / form card / fields / forgot / Sign In:** Same structure and behavior; polish spacing, focus, and light elevation only.
- **Motion:** Short fade/slide-in on first open for mark + card (2–3 intentional motions).

## Tokens

Extend `LoginUi` for wash colors; keep `AppColors.navBlue` for CTA and focus accents. Reuse Geist/Inter via `HomeType`.

## Success

- Brand mark reads clearly before the form.
- Existing login branding tests still pass (title + logo still present).
- Hot-reload / run shows soft atmosphere without layout overflow on small phones with keyboard open.
