# Android App Update Implementation Plan

> **For agentic workers:** Implement task-by-task. Checkboxes track progress.

**Goal:** Force-block outdated Android installs via Horilla `min_version`; soft-prompt optional updates via Play In-App Updates.

**Architecture:** `GET /mobile/app-config/` from env vars; Flutter gate after server URL is ready; fail open on network errors.

**Tech Stack:** Django REST, Flutter Riverpod, `in_app_update`, `package_info_plus`, `url_launcher`.

## Tasks

1. Backend settings + `MobileAppConfigAPIView` + URL + test  
2. Flutter version compare + models/repo/providers  
3. Force dialog + soft Play flexible update gate  
4. Wire into `ClockMeApp`, env example, tests, commit  
