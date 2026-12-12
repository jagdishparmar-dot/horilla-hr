# Flutter startup performance

Date: 2026-12-12  
Status: Approved for implementation

## Problems

1. Splash loader, then Home full-screen loader for the same session hand-off.
2. `MainShell` `IndexedStack` mounted all five tabs → More/Requests/Notifications
   fired many APIs on cold start.
3. `mobileHomeProvider` was `autoDispose` with no warm start after auth.

## Target flow

Splash (essential only) → auth/session → shell ASAP → home skeleton or cache →
background `/mobile/home/` → section updates. Non-home tabs load when first opened.

## Changes

- Lazy tab bodies in `MainShell`
- Keep-alive + warm `mobileHomeProvider` when authenticated
- Home loading skeleton (no full-screen spinner)
- Lightweight splash (no progress indicator)
- App-lock loading reuses splash chrome
