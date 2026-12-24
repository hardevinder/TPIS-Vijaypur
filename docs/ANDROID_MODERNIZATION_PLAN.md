# Android modernization plan

Goal: bring the Flutter app to parity with the Apple app and add what the web portal and backend already support.

| Phase | Scope | State |
|---|---|---|
| 1 | Audit, parity matrix | Done: `ANDROID_FEATURE_PARITY_MATRIX.md` is generated from source |
| 2 | Notification icon, branding, session, permissions, design system | Done |
| 3 | Navigation, sign-in, dashboards, 19 role workspaces | Done |
| 4 | Student, teacher, learning, AI | Done, except lesson plan evaluations |
| 5 | Principal, admin, superadmin, analytics | Done |
| 6 | Examination, coordinator, HOD | Done |
| 7 | Accounts, HR, admissions, front office, transport, driver | Done, except refunds in "fee payments" |
| 8 | Library, inventory, store, lab, health | Done |
| 9 | School Chat, realtime, notification centre, deep links | Done; live socket untested |
| 10 | Search, My Tasks, preferences, scanner, documents, offline | Done |
| 11 | Performance, security, accessibility, tests | Automated and emulator checks done; no phone measurements |
| 12 | Documents and builds | Done |

## Architecture

- `lib/core`: design tokens and theme; one HTTP client (`AppHttpClient`); session, branch and permission stores; offline cache.
- `lib/features/resources`: a record engine. A page that is a list with filters, form and actions is a declaration in `catalog/`, not a new screen.
- `lib/features/custom`: pages with several steps, built on `FlowState`.
- `lib/features/shell`: `AppRouter` is the only place that decides which role opens which page. Menus are filtered through it.
- `lib/screens`: screens that existed before; kept and repaired.

## What is left

See `ANDROID_KNOWN_LIMITATIONS.md`.
