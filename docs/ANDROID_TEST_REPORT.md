# Android test report

Date: 24 December 2026. Flutter 3.35.7, Dart 3.9.2.

| Kind | Done? | Result |
|---|---|---|
| Automated tests with mock answers | Yes | 1,113 passed, 0 failed |
| Emulator against a local mock server | Yes | See below |
| Real phone | Opening only | Installs and shows the sign-in page |
| Live server | **No**, on purpose | — |

## Automated

- **Every page (1,068 cases):** all 267 pages are opened for a role that may see them, with four kinds of answer: empty, filled, server error, not JSON. 360 dp wide, text at 130%, light and dark. A page fails if it throws, overflows, or stays silent when the server fails. Each page is opened with one role, not with every role.
- **Rules (45 tests):** role and link access, all 19 roles, branch choice, permissions, app lock timing, network client (branch header, no resend, session end), offline cache limits, notification routing, attendance, promotion, transport receipts, collection outlook, access changes, admission questions, chat merging, safety cases, clubs, teacher ids.
- `flutter analyze`: 0 errors, 71 warnings, 736 hints (before this work: 924 issues, 5 errors). Most warnings are in older screens.

Run: `flutter test`

## Emulator (Android 14, x86_64, debug build, fictional data)

| Check | Result |
|---|---|
| Sign in, wrong password, choosing between several roles | Passed |
| Home for student, teacher, principal, superadmin, accounts, librarian, examination | Passed |
| Other 12 roles | Not opened on the emulator |
| Role switching; five main tabs | Passed |
| Deep links: allowed, refused, unknown | Passed |
| Chat list and conversation, light and dark | Passed; "Connecting…" shown because the mock has no socket |
| Server error notice; saved data without a connection | Passed |
| Expired session returns to sign-in | Passed |
| Text at 160% on one page | Passed |

Found this way and fixed: unreadable status bar icons on Home and sign-in, small page titles, dark titles on coloured bars, misplaced online dot, and Circulars showing "No circulars found" during a server failure (23 pages did this).
Safety cases, clubs, scholarships, working days and syllabus teachers were opened afterwards and display correctly. Their forms, combined exam schemes and Edit profile were not used on the emulator.

## Builds

| File | Result |
|---|---|
| `build/app/outputs/flutter-apk/app-debug.apk` | Built, 236 MB |
| `build/app/outputs/flutter-apk/app-release.apk` | Built as 1.1.0 (72), 118 MB (three processor types in one file), signed with the existing key |
| `build/app/outputs/bundle/release/app-release.aab` | Built as 1.1.0 (72), 84 MB |

The release APK was started on the emulator with networking off, so that it could not reach the live server. It opens the sign-in page without errors. Nothing beyond sign-in was tested in the release build.

On 24 December 2026 the 1.1.0 release APK was also installed on a real Xiaomi phone with Android 15. It opened to the sign-in page. Nothing beyond sign-in was tested on the phone.
